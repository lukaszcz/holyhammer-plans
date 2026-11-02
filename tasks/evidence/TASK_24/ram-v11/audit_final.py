#!/usr/bin/env python3
"""Prospective, independent, read-only final-cohort acceptance audit.

ONLY AFTER THE COORDINATOR IS TERMINAL:
  python3 -B .agent-files/tasks/evidence/TASK_24/ram-v8/audit_final.py
  python3 -B .../audit_final.py --root RETAINED_ROOT
The explicit root must match the original embedded launch root, not a relocated
copy. Serialize this audit and its synthetic tests with all other bulk work.

Writes HERE/final-audit.json exclusively. Exit 0 means the audit agrees with
all 1040 candidate and 76 reference decisions, NOT necessarily TASK24 PASS.
Exit 2 means missing/malformed/inconsistent evidence, including partial stops.
No controller/checker/validator imports, subprocesses, normalization launches,
repairs, retry, filtering, or live resource probes. Holds existing coordinator
and epoch locks; requires run.exit and complete.json before bulk reads.
Acceptance additionally requires full PASS and matching coordinator, delivery,
admission and all three reference-guard receipts, with no failure markers.

APIs: schedule(), summarize(), comparisons(), derive_report(manifest, rows),
stream_events(path, process), reconstruct(root, frozen, slot, raw), audit(root),
reference_guards(rows), verify_terminal(root, report, rows, files).
Arithmetic agreement alone never repairs a failed workflow; nonacceptance is
explained by task24_not_accepted_reasons, even when cold arithmetic passes.
Statistics and clocks use Decimal50/half-even, never float or epsilon in a
latency decision. The printer tolerance checks only diagnostic component sums.
Row/output/asset hashes cover original, decompressed bytes, streamed in 64 KiB
chunks. Completion's physical .gz pins additionally cover compressed bytes.
Huge JSON snapshot strings are parsed
and compared by decoded UTF-8 SHA256/length, not retained in RAM. All other
JSON strings and tokens have explicit size limits; duplicate keys are errors.

Scope: independently reconstructs every normalized clock/call/order/ranking,
checks sealed receipt chains and frozen asset bytes, and recomputes full and
cold-only arithmetic. It binds/rechecks the archived independent validator's
receipt; it does NOT rerun or independently prove its HOL semantic oracle,
consumed-work sharing proof, filesystem qualification, or historical resource
observer honesty. Historical hashes/seals are consistency evidence, not an
external signature. Audit code itself was intentionally outside frozen runtime.
"""

import argparse
from contextlib import contextmanager
from decimal import Decimal, ROUND_HALF_EVEN, localcontext
import fcntl
from fractions import Fraction
import gzip
import hashlib
import io
import itertools
import json
import os
from pathlib import Path
import re
import stat
import sys
import zlib

HERE = Path(__file__).resolve().parent
DEFAULT_ROOT = Path('/dev/shm/.agent-files/task24-certification-ram-v11')
SCHEMA = 'task23-final-certification-v1'
REFERENCE = 'cccaa27d7099cbadc886983020cbe745db7793f3'
METHODS = ('kNN', 'MePo', 'NB', 'MaSh', 'MeSh')
STATES = ('E', 'R', 'G', 'M')
PREFIX = dict(zip(STATES, (0, 1024, 4096, 8192)))
NATIVE_METHOD = dict(zip(METHODS, ('knn', 'mepo', 'nb', 'mash', 'mesh')))
DESCRIPTORS = ('role', 'method', 'state', 'rotation', 'block')
IDENTITIES = frozenset(('source', 'runtime', 'kernel', 'inputs', 'checkpoint',
                        'controls', 'outputs', 'semantics', 'resources',
                        'instrumentation'))
BINDINGS = ('source', 'runtime', 'kernel', 'inputs', 'checkpoint', 'controls')
TOOLS = ('controller.py', 'checker.py', 'candidate.sml.in', 'reference.sml.in',
         'screen.py', 'validator.py', 'semantics.py', 'screen.sh.in',
         'resources.py', 'retained.py')
HASH = re.compile(r'[0-9a-f]{64}\Z')
STRING_SPECIAL = re.compile(r'["\\\x00-\x1f]')
NUMBER = re.compile(r'-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?\Z')
CHUNK = 65536


class AuditError(ValueError):
    pass


class SnapshotDigest(dict):
    """A parsed STRING, never confusable with an attacker-supplied JSON object."""


def need(condition, message):
    if not condition:
        raise AuditError(message)


@contextmanager
def arithmetic():
    with localcontext() as context:
        context.prec = 50
        context.rounding = ROUND_HALF_EVEN
        yield


def integer(x):
    need(type(x) is int, 'integer required')
    return x


def decimal(x, zero=False):
    need(type(x) in (str, int, Decimal), 'decimal clock type required')
    value = Decimal(x)
    need(value.is_finite() and (value >= 0 if zero else value > 0),
         'nonfinite/nonpositive clock')
    return value


def canonical(value):
    return (json.dumps(value, sort_keys=True, separators=(',', ':'),
                       ensure_ascii=True) + '\n').encode()


def equal(left, right, label):
    # Unlike Python ==, distinguish booleans from integers everywhere.
    need(type(left) is type(right), label + ': type mismatch')
    if isinstance(left, dict):
        need(left.keys() == right.keys(), label + ': field mismatch')
        for key in left:
            equal(left[key], right[key], label + '.' + key)
    elif isinstance(left, list):
        need(len(left) == len(right), label + ': count mismatch')
        for index, (a, b) in enumerate(zip(left, right)):
            equal(a, b, label + '[%d]' % index)
    else:
        need(left == right, label + ': value mismatch')


def inside(root, name):
    need(isinstance(name, str) and name, 'missing path')
    path = Path(name)
    need(not path.is_absolute() and '..' not in path.parts and
         str(path) == name, 'unsafe retained path: ' + name)
    result = root / path
    need(result.resolve().is_relative_to(root.resolve()), 'path escaped root')
    return result


@contextmanager
def original(path):
    """Transparent lossless storage, with ambiguity rejected, never inflated."""
    path = Path(path)
    compressed = Path(str(path) + '.gz')
    need(not (path.exists() and compressed.exists()),
         'ambiguous raw/gzip twins: ' + str(path))
    chosen = path if path.exists() else compressed
    need(chosen.is_file() and not chosen.is_symlink(),
         'missing/nonregular retained file: ' + str(path))
    with chosen.open('rb') as source:
        if chosen == path:
            yield source
        else:
            need(source.read(2) == b'\x1f\x8b', 'missing gzip header')
            source.seek(0)
            with gzip.GzipFile(fileobj=source, mode='rb') as stream:
                yield stream


class Reader:
    """Bounded streaming JSON reader; large *snapshot* strings become digests.

    Used for both oracle JSON and native single-line JSON. Escaped Unicode and
    surrogate pairs are decoded before hashing, so printer choices don't affect
    snapshot comparison. Position is in original UTF-8 bytes, not characters.
    """
    def __init__(self, stream):
        self.stream = io.TextIOWrapper(stream, encoding='utf-8', errors='strict',
                                       newline='')
        self.buffer = ''
        self.pos = 0
        self.offset = 0

    def more(self):
        if self.pos == len(self.buffer):
            self.buffer = self.stream.read(CHUNK)
            self.pos = 0
        return bool(self.buffer)

    def peek(self):
        return self.buffer[self.pos] if self.more() else ''

    def take(self, count=1):
        need(self.more(), 'truncated JSON/log')
        text = self.buffer[self.pos:self.pos + count]
        self.pos += len(text)
        self.offset += len(text.encode('utf-8'))
        return text

    def whitespace(self):
        while self.peek() and self.peek() in ' \t\r\n':
            self.take()

    def expect(self, text):
        for char in text:
            need(self.take() == char, 'malformed JSON/log token')

    def string(self, hashed=False):
        self.expect('"')
        parts, size, digest = [], 0, hashlib.sha256()

        def add(text):
            nonlocal size
            data = text.encode('utf-8', errors='strict')
            size += len(data)
            if hashed:
                digest.update(data)
            else:
                need(size <= 4 * 1024 * 1024, 'oversize non-snapshot string')
                parts.append(text)

        while True:
            need(self.more(), 'unterminated JSON string')
            match = STRING_SPECIAL.search(self.buffer, self.pos)
            end = match.start() if match else len(self.buffer)
            if end > self.pos:
                add(self.take(end - self.pos))
            if not match:
                continue
            char = self.take()
            if char == '"':
                return (SnapshotDigest({'$utf8_sha256': digest.hexdigest(),
                                        '$bytes': size})
                        if hashed else ''.join(parts))
            need(char == '\\', 'unescaped control in JSON string')
            escape = self.take()
            if escape == 'u':
                digits = ''.join(self.take() for _ in range(4))
                need(re.fullmatch(r'[0-9a-fA-F]{4}', digits), 'bad Unicode escape')
                code = int(digits, 16)
                if 0xD800 <= code <= 0xDBFF:
                    self.expect('\\u')
                    low = ''.join(self.take() for _ in range(4))
                    need(re.fullmatch(r'[0-9a-fA-F]{4}', low), 'bad surrogate')
                    low = int(low, 16)
                    need(0xDC00 <= low <= 0xDFFF, 'unpaired surrogate')
                    code = 0x10000 + ((code - 0xD800) << 10) + low - 0xDC00
                need(not 0xDC00 <= code <= 0xDFFF, 'unpaired surrogate')
                add(chr(code))
            else:
                escapes = {'"': '"', '\\': '\\', '/': '/', 'b': '\b',
                           'f': '\f', 'n': '\n', 'r': '\r', 't': '\t'}
                need(escape in escapes, 'bad JSON escape')
                add(escapes[escape])

    def value(self, key=None, depth=0):
        need(depth < 100, 'excess JSON nesting')
        self.whitespace()
        char = self.peek()
        if char == '"':
            return self.string(key in ('snapshot', 'learned_snapshot'))
        if char == '{':
            self.take()
            result = {}
            self.whitespace()
            if self.peek() == '}':
                self.take()
                return result
            while True:
                self.whitespace()
                name = self.string()
                need(name not in result, 'duplicate JSON key: ' + name)
                self.whitespace()
                self.expect(':')
                result[name] = self.value(name, depth + 1)
                self.whitespace()
                delimiter = self.take()
                if delimiter == '}':
                    return result
                need(delimiter == ',', 'bad JSON object delimiter')
        if char == '[':
            self.take()
            result = []
            self.whitespace()
            if self.peek() == ']':
                self.take()
                return result
            while True:
                result.append(self.value(depth=depth + 1))
                self.whitespace()
                delimiter = self.take()
                if delimiter == ']':
                    return result
                need(delimiter == ',', 'bad JSON array delimiter')
        token = ''
        while self.peek() and self.peek() not in ' \t\r\n,]}':
            token += self.take()
            need(len(token) <= 1024, 'oversize JSON token')
        if token in ('true', 'false', 'null'):
            return {'true': True, 'false': False, 'null': None}[token]
        need(NUMBER.fullmatch(token), 'malformed/nonfinite JSON value')
        return Decimal(token) if any(c in token for c in '.eE') else int(token)

    def skip_line(self):
        while self.more():
            end = self.buffer.find('\n', self.pos)
            if end >= 0:
                self.take(end + 1 - self.pos)
                return
            self.take(len(self.buffer) - self.pos)
        raise AuditError('truncated final log line')


def load(path):
    with original(path) as stream:
        reader = Reader(stream)
        result = reader.value()
        reader.whitespace()
        need(not reader.peek(), 'trailing JSON data: ' + str(path))
        return result


class Files:
    """Cache only verified byte identities, never file contents.

    Distinct paths are checked; shared hardlinks can reuse a hash only with the
    same unchanged device/inode/size/mtime/ctime identity. No live-root scanning.
    """
    def __init__(self):
        self.cache = {}
        self.bytes = 0
        self.paths = set()

    def identity(self, path):
        path = Path(path)
        compressed = Path(str(path) + '.gz')
        need(not (path.exists() and compressed.exists()), 'ambiguous gzip twins')
        chosen = path if path.exists() else compressed
        info = chosen.stat()
        need(stat.S_ISREG(info.st_mode) and not chosen.is_symlink(),
             'nonregular hashed file: ' + str(path))
        signature = (info.st_dev, info.st_ino, info.st_size,
                     info.st_mtime_ns, info.st_ctime_ns, chosen != path)
        self.paths.add(str(path))
        if signature not in self.cache:
            digest, length = hashlib.sha256(), 0
            with original(path) as stream:
                while True:
                    chunk = stream.read(CHUNK)
                    if not chunk:
                        break
                    digest.update(chunk)
                    length += len(chunk)
            after = chosen.stat()
            need((after.st_dev, after.st_ino, after.st_size,
                  after.st_mtime_ns, after.st_ctime_ns, chosen != path) ==
                 signature, 'file changed during audit')
            self.cache[signature] = digest.hexdigest(), length
            self.bytes += length
        return self.cache[signature]

    def check(self, path, expected):
        need(isinstance(expected, str) and HASH.fullmatch(expected),
             'invalid SHA256 pin')
        actual, length = self.identity(path)
        need(actual == expected, 'hash mismatch: ' + str(path))
        return length


def schedule():
    """360 physical rows, 14 arms; E kNN/MePo reused in exactly 20 logical arms."""
    arms = [(m, s) for s in STATES for m in METHODS
            if s == 'E' or m not in ('kNN', 'MePo')]
    result = []
    for phase in range(3):
        result.extend(dict(role='reference', method='kNN', state='E',
                           rotation=r, block=phase) for r in range(8))
        if phase == 2:
            break
        for trial in range(phase * 12, (phase + 1) * 12):
            for method, state in (arms if phase == 0 else arms[::-1]):
                result.append(dict(role='candidate', method=method, state=state,
                                   rotation=trial % 8, block=None))
    return result


def summarize(values):
    ordered = sorted(decimal(x) for x in values)
    need(ordered, 'empty sample')
    count = len(ordered)
    with arithmetic():
        return dict(n=count,
                    median=(ordered[(count - 1) // 2] + ordered[count // 2]) / 2,
                    p95=ordered[(95 * count + 99) // 100 - 1])


def comparisons(reference, candidate, ceiling='1.10'):
    r, c = summarize(reference), summarize(candidate)
    ceiling = decimal(ceiling)
    with arithmetic():
        return {name: dict(reference_n=r['n'], candidate_n=c['n'],
                           reference=str(r[name]), candidate=str(c[name]),
                           ratio=str(c[name] / r[name]), ceiling=str(ceiling),
                           **{'pass': c[name] <= ceiling * r[name]})
                for name in ('median', 'p95')}


def validate_matrix(manifest, rows):
    need(manifest['schema_version'] == SCHEMA, 'wrong arithmetic schema')
    need(isinstance(manifest['epoch'], str) and manifest['epoch'].strip(),
         'missing epoch')
    need(manifest['reference_revision'] == REFERENCE, 'wrong reference')
    need(re.fullmatch(r'[0-9a-f]{40}', manifest['candidate_revision']),
         'invalid candidate revision')
    goals = manifest['goals']
    need(isinstance(goals, list) and len(goals) == len(set(goals)) == 8 and
         all(isinstance(g, str) and g.strip() for g in goals), 'wrong goals')
    equal(manifest['workload'], dict(theories=279, n=128, admitted_rows=27587,
          raw_bindings=29376, reference_context=[], state_prefixes=PREFIX),
          'fixed workload')
    resources = manifest['resources']
    need(set(resources) == {'minheap_mib', 'maxheap_mib', 'gcthreads',
                            'trial_timeout_seconds'}, 'resource fields')
    for value in resources.values():
        integer(value)
    need(0 < resources['minheap_mib'] <= 4096 and
         resources['maxheap_mib'] == 4096 and resources['gcthreads'] == 1 and
         resources['trial_timeout_seconds'] == 600, 'resource limits')
    slots = manifest['slots']
    need(isinstance(rows, list) and len(rows) == len(slots) == 360,
         'full audit requires all 360 rows (no success filtering)')
    names, previous = set(), None
    for slot, row, expected in zip(slots, rows, schedule()):
        need(set(slot) == set(DESCRIPTORS) | {'slot_id', 'identities'},
             'slot fields')
        name = slot['slot_id']
        need(isinstance(name, str) and name.strip() and name not in names,
             'duplicate/missing slot')
        names.add(name)
        equal({k: slot[k] for k in DESCRIPTORS}, expected, 'fixed schedule')
        integer(slot['rotation'])
        if slot['block'] is not None:
            integer(slot['block'])
        ids = slot['identities']
        need(set(ids) == IDENTITIES and all(isinstance(v, str) and
             HASH.fullmatch(v) for v in ids.values()), 'invalid identities')
        for key in slot:
            equal(row[key], slot[key], 'normalized slot.' + key)
        need(row['epoch'] == manifest['epoch'], 'mixed epochs')
        need(row['status'] == 'complete' and integer(row['returncode']) == 0,
             'incomplete/failed normalized row')
        for key in ('started', 'semantic_checks', 'resource_checks'):
            need(row[key] is True, 'unverified ' + key)
        for key in ('interrupted', 'timed_out', 'oom'):
            need(row[key] is False, 'failed ' + key)
        learned = slot['role'] == 'candidate' and slot['method'] in (
            'NB', 'MaSh', 'MeSh')
        need(row['restore'] == ('file' if learned else 'none' if
             slot['role'] == 'reference' else 'skipped'), 'restore mismatch')
        need(integer(row['active_prefix']) == (PREFIX[slot['state']] if
             slot['role'] == 'candidate' else 0), 'prefix mismatch')
        order = goals[slot['rotation']:] + goals[:slot['rotation']]
        equal(row['warm_goal_order'], order, 'warm goal rotation')
        need(row['first_goal'] == order[0], 'first goal mismatch')
        start, end = integer(row['started_ns']), integer(row['finished_ns'])
        need(0 <= start < end and (previous is None or previous <= start),
             'nonserial/invalid process clocks')
        previous = end
        with arithmetic():
            elapsed = Decimal(end - start) / 10**9
            parent, post = decimal(row['parent_seconds']), decimal(
                row['postload_seconds'])
            need(post <= parent <= elapsed <= 600, 'cold boundary interval')
            warm = row['warm_seconds']
            need(isinstance(warm, dict) and set(warm) == set(goals),
                 'missing/extra warm goal')
            total = parent
            for goal in goals:
                need(isinstance(warm[goal], list) and len(warm[goal]) == 20,
                     '20 individual calls required')
                total += sum((decimal(x) for x in warm[goal]), Decimal(0))
            need(total <= elapsed, 'call costs exceed process interval')
    for key in ('kernel', 'inputs', 'resources', 'instrumentation'):
        need(len({s['identities'][key] for s in slots}) == 1,
             'unmatched ' + key)
    for role in ('reference', 'candidate'):
        for key in (IDENTITIES if role == 'reference' else ('source', 'runtime')):
            need(len({s['identities'][key] for s in slots if
                      s['role'] == role}) == 1, 'role identity drift: ' + key)
    for state in STATES:
        need(len({s['identities']['checkpoint'] for s in slots if
                  s['role'] == 'candidate' and s['state'] == state}) == 1,
             'state checkpoint drift')
        for method in METHODS:
            group = [s for s in slots if s['role'] == 'candidate' and
                     s['method'] == method and s['state'] ==
                     ('E' if method in ('kNN', 'MePo') else state)]
            need(len(group) == 24, 'physical/logical mapping mismatch')
            for key in IDENTITIES:
                need(len({s['identities'][key] for s in group}) == 1,
                     'arm identity drift: ' + key)
    need(len({s['identities']['checkpoint'] for s in slots if
              s['role'] == 'candidate'}) == 4, 'four checkpoints required')
    need(len({s['identities']['outputs'] for s in slots if
              s['method'] == 'kNN'}) == 1, 'reference/kNN parity pin')


def values(rows, boundary, goal=None):
    if boundary == 'warm':
        return [x for row in rows for x in row['warm_seconds'][goal]]
    return [row[boundary + '_seconds'] for row in rows]


def derive_report(manifest, rows):
    """Pure full arithmetic; no I/O. Invalid input raises, never filters rows."""
    validate_matrix(manifest, rows)
    goals = manifest['goals']
    refs = [r for r in rows if r['role'] == 'reference']
    latency, controls = [], []
    for state, method in itertools.product(STATES, METHODS):
        arm = [r for r in rows if r['role'] == 'candidate' and
               r['method'] == method and r['state'] ==
               ('E' if method in ('kNN', 'MePo') else state)]
        groups = [('pooled', b, None, refs, arm) for b in ('parent', 'postload')]
        groups += [('pooled', 'warm', g, refs, arm) for g in goals]
        for rotation, goal in enumerate(goals):
            r = [x for x in refs if x['rotation'] == rotation]
            c = [x for x in arm if x['rotation'] == rotation]
            groups += [('first_goal', b, goal, r, c)
                       for b in ('parent', 'postload')]
        for scope, boundary, goal, r, c in groups:
            warm_goal = goal if boundary == 'warm' else None
            for statistic, decision in comparisons(
                    values(r, boundary, warm_goal),
                    values(c, boundary, warm_goal)).items():
                latency.append(dict(method=method, state=state, scope=scope,
                                    boundary=boundary, goal=goal,
                                    statistic=statistic, **decision))
    boundaries = [('parent', None), ('postload', None)] + [
        ('warm', g) for g in goals]
    for left, right in itertools.combinations(range(3), 2):
        for boundary, goal in boundaries:
            pair = [summarize(values([r for r in refs if r['block'] == block],
                                     boundary, goal)) for block in (left, right)]
            for statistic in ('median', 'p95'):
                low, high = sorted(p[statistic] for p in pair)
                ceiling = '1.05' if statistic == 'median' else '1.10'
                decision = comparisons([low], [high], ceiling)[statistic]
                controls.append(dict(scope='block_pair', blocks=[left, right],
                                     boundary=boundary, goal=goal,
                                     statistic=statistic, **decision))
    for rotation, goal in enumerate(goals):
        for boundary in ('parent', 'postload'):
            xs = [decimal(x) for x in values(
                [r for r in refs if r['rotation'] == rotation], boundary)]
            decision = comparisons([min(xs)], [max(xs)])['p95']
            controls.append(dict(scope='first_goal', boundary=boundary,
                                 goal=goal, statistic='max/min', **decision))
    need(len(latency) == 1040 and len(controls) == 76, 'decision cardinality')
    cold = [x for x in latency if x['boundary'] != 'warm']
    need(len(cold) == 720, 'cold cardinality')
    candidate_pass = all(x['pass'] for x in latency)
    reference_valid = all(x['pass'] for x in controls)
    return dict(schema_version=SCHEMA,
                status=('PASS' if candidate_pass else 'FAIL') if
                reference_valid else 'INVALID', valid=reference_valid,
                errors=[] if reference_valid else ['unstable reference cohort'],
                latency=latency, reference_stability=controls,
                candidate_pass=candidate_pass, reference_valid=reference_valid,
                epoch=manifest['epoch'])


def stream_events(path, process):
    """Pair every raw newline with its original receipt; bounded JSON parsing."""
    stamps = process['events']
    need(isinstance(stamps, list), 'missing line receipts')
    previous, index = integer(process['started_ns']), 0
    with original(path) as stream:
        reader = Reader(stream)
        while reader.peek():
            prefix = ''
            while reader.peek() and reader.peek() not in ' \n' and len(prefix) < 9:
                prefix += reader.take()
            event = None
            if prefix in ('HHREF', 'REFRESH') and reader.peek() == ' ':
                reader.take()
                event = reader.value()
                need(isinstance(event, dict), 'native event is not an object')
                while reader.peek() and reader.peek() in ' \t\r':
                    reader.take()
                reader.expect('\n')
            else:
                reader.skip_line()
            need(index < len(stamps), 'more lines than newline receipts')
            stamp = stamps[index]
            need(integer(stamp['end']) == reader.offset and
                 previous <= integer(stamp['ns']) <= process['finished_ns'],
                 'newline byte offset/clock mismatch')
            previous = stamp['ns']
            index += 1
            if event is not None:
                yield prefix, event, stamp['ns']
        need(index == len(stamps), 'missing log lines')


def printer_close(left, right):
    need(abs(left - right) <= Decimal('0.000001') +
         max(abs(left), abs(right)) * Decimal('0.000000001'),
         'printed component sum mismatch')


def reconstruct(root, frozen, slot, raw):
    """Independent raw reference AND candidate boundary reconstruction."""
    manifest = frozen['manifest']
    name, goals = slot['slot_id'], manifest['goals']
    need(raw['slot_id'] == name and raw['epoch'] == manifest['epoch'] and
         raw['status'] == 'complete', 'raw slot/epoch/status mismatch')
    p = raw['process']
    for key in ('started_ns', 'finished_ns', 'returncode', 'max_rss_kib'):
        integer(p[key])
    need(p['returncode'] == 0 and all(p[k] is False for k in
         ('timed_out', 'interrupted', 'oom')), 'native process failed')
    need(0 <= p['started_ns'] < p['finished_ns'] and
         p['finished_ns'] - p['started_ns'] <= 600 * 10**9 and
         0 < p['max_rss_kib'] <= frozen['policy']['max_rss_kib'],
         'native resource envelope')
    oracle = load(inside(root, frozen['launch'][name]['oracle']))
    need(set(oracle) == {'rankings', 'learned_snapshot', 'nb_captures',
                         'independent_evidence'}, 'oracle fields')
    need(oracle['learned_snapshot'] is None or
         isinstance(oracle['learned_snapshot'], SnapshotDigest),
         'oracle snapshot must be a string or null')
    need(set(oracle['rankings']) == set(goals), 'oracle goals')
    need(hashlib.sha256(canonical(oracle['rankings'])).hexdigest() ==
         slot['identities']['outputs'], 'oracle ranking identity')
    need(oracle['independent_evidence'] and all(
         frozen['files'].get(k) == v for k, v in
         oracle['independent_evidence'].items()), 'unfrozen oracle evidence')
    for ranking in oracle['rankings'].values():
        need(isinstance(ranking, list) and len(ranking) == len(set(ranking)) and
             all(isinstance(x, str) and x for x in ranking), 'oracle ranking')
    learned = slot['role'] == 'candidate' and slot['method'] in (
        'NB', 'MaSh', 'MeSh')
    order = goals[slot['rotation']:] + goals[:slot['rotation']]
    common = dict(epoch=manifest['epoch'], row=name,
                  method=NATIVE_METHOD[slot['method']], state=slot['state'],
                  rotation=slot['rotation'], n=128)
    events = iter(stream_events(root / 'rows' / (name + '.log'), p))

    def next_event():
        try:
            prefix, event, ns = next(events)
        except StopIteration as error:
            raise AuditError('missing native protocol event') from error
        for key, value in common.items():
            equal(event[key], value, 'raw control.' + key)
        need(prefix == ('HHREF' if slot['role'] == 'candidate' else 'REFRESH'),
             'native protocol prefix')
        return event, ns

    try:
        prefix, entry, entered = next(events)
    except StopIteration as error:
        raise AuditError('missing native entry') from error
    equal(entry, {'event': slot['role'] + '-entered'}, 'raw entry')
    need(prefix == 'HHREF', 'entry prefix')
    first, received = next_event()
    need(first['event'] == 'public-first' and first['goal'] == order[0],
         'raw first call')
    equal(first['ranking'], oracle['rankings'][order[0]], 'cold ranking')
    restore = 'loaded' if learned else 'none' if slot['role'] == 'reference' \
        else 'skipped'
    need(first['load_result'] == restore, 'public restore outcome')
    if slot['role'] == 'candidate':
        need(integer(first['active_expected']) == PREFIX[slot['state']],
             'raw active prefix')
    with arithmetic():
        setup, imports, bootstrap, hook, post, rank, subtotal = [
            decimal(first[k + '_seconds'], zero=k not in ('post', 'rank',
                                                         'driver_charged'))
            for k in ('setup', 'imports', 'bootstrap', 'hook', 'post', 'rank',
                      'driver_charged')]
        need(setup > 0 and imports > 0 and rank <= post and hook <= imports,
             'clock nesting')
        calls = integer(first['hook_calls'])
        if slot['role'] == 'reference':
            need(bootstrap == hook == calls == 0, 'reference bootstrap/hook')
        else:
            need(bootstrap > 0 and hook > 0 and calls > 0,
                 'missing candidate bootstrap/hook')
            need(decimal(first['restore_seconds'], zero=True) + rank <=
                 post + Decimal('0.000001'), 'restore nesting')
        printer_close(subtotal, setup + bootstrap + hook + post)
        parent_observed = Decimal(received - p['started_ns']) / 10**9
        need(setup + imports + post <= parent_observed + Decimal('0.000001'),
             'native timers exceed parent receipt interval')
        # Preserve the outer parent interval, including namespace/all setup.
        # Saved bootstrap is charged per the ORIGINAL normalization spec.
        parent = parent_observed + bootstrap
        postload = (Decimal(entered - p['started_ns']) / 10**9 +
                    setup + bootstrap + hook + post)
        elapsed = Decimal(p['finished_ns'] - p['started_ns']) / 10**9
        need(0 < postload <= parent <= elapsed, 'raw charged interval')
        warm = {goal: [] for goal in goals}
        for index in range(160):
            event, _ = next_event()
            goal = order[index % 8]
            need(event['event'] == 'warm' and event['goal'] == goal and
                 integer(event['round']) == index // 8, 'raw warm order')
            equal(event['ranking'], oracle['rankings'][goal], 'warm ranking')
            warm[goal].append(str(decimal(event['seconds'])))
        if learned:
            event, _ = next_event()
            need(event['event'] == 'learned-state' and
                 oracle['learned_snapshot'] is not None,
                 'missing learned snapshot')
            equal(event['snapshot'], oracle['learned_snapshot'],
                  'streamed learned snapshot')
        else:
            need(oracle['learned_snapshot'] is None, 'unexpected learned state')
        complete, _ = next_event()
        need(complete['event'] == 'complete' and
             integer(complete['warm_calls']) == 160 and
             integer(complete['cold_calls']) == 1 and
             integer(complete['nb_captures']) == integer(oracle['nb_captures'])
             and oracle['nb_captures'] >= 0 and
             (learned or complete['nb_captures'] == 0), 'raw completion')
        need(next(events, None) is None, 'extra native protocol events')
        need(parent + sum((decimal(x) for calls in warm.values() for x in calls),
                          Decimal(0)) <= elapsed, 'raw call interval')
        return dict(slot, epoch=manifest['epoch'], status='complete',
                    returncode=0, started=True, interrupted=False,
                    timed_out=False, oom=False, semantic_checks=True,
                    resource_checks=True, restore='file' if learned else restore,
                    active_prefix=PREFIX[slot['state']] if
                    slot['role'] == 'candidate' else 0,
                    first_goal=order[0], warm_goal_order=order,
                    started_ns=p['started_ns'], finished_ns=p['finished_ns'],
                    parent_seconds=str(parent), postload_seconds=str(postload),
                    warm_seconds=warm)


def resource_identity(observation):
    limits = observation['limits']
    memories = [int(v) for k, v in limits.items() if
                k.endswith('/memory.max') and v != 'max']
    quotas = [Fraction(*(int(x) for x in v.split())) for k, v in limits.items()
              if k.endswith('/cpu.max') and v.split()[0] != 'max']
    return dict(memory_max=min(memories) if memories else
                'unlimited-or-unexposed', cpu_quota=str(min(quotas)) if quotas
                else 'unlimited-or-unexposed', affinity=observation['affinity'],
                cpusets=sorted({v for k, v in limits.items() if
                                k.endswith('/cpuset.cpus.effective')}))


def verify_resources(observation, expected, policy):
    equal(resource_identity(observation), expected, 'historical resources')
    need(any(k.endswith('/memory.max') for k in observation['limits']),
         'missing historical memory limit')
    for path, value in observation['limits'].items():
        if path.endswith('/memory.max') and value != 'max':
            maximum = int(value)
            current = int(observation['usage'][path[:-3] + 'current'])
            need(maximum >= 8 * 1024**3 and maximum - current >= 4 * 1024**3,
                 'historical memory headroom')
    need(integer(observation['available_memory_bytes']) >= max(
         8 * 1024**3, policy['min_available_memory_bytes']) and
         integer(observation['free_disk_bytes']) >= policy['min_free_disk_bytes'],
         'historical preflight headroom')


def verify_transcript(root, name, suffix, process, spec, started, files):
    path = root / 'rows' / (name + suffix + '.resources')
    first, launch, last, total, count = None, None, None, 0, 0
    previous_byte_ns, offset, stamp_index = process['started_ns'], 0, 0
    stamps = process['events']
    previous_end = 0
    with original(path) as stream:
        for line in iter(lambda: stream.readline(16 * 1024 * 1024 + 1), b''):
            need(len(line) <= 16 * 1024 * 1024 and line.endswith(b'\n'),
                 'oversize/truncated resource record')
            reader = Reader(io.BytesIO(line))
            item = reader.value()
            reader.whitespace()
            need(not reader.peek(), 'trailing resource JSON')
            if count == 0:
                first = item
            if count == 1:
                launch = item
            if item['event'] == 'bytes':
                need(integer(item['offset']) == offset and
                     integer(item['length']) > 0 and previous_byte_ns <=
                     integer(item['ns']) <= process['finished_ns'],
                     'resource byte receipt order')
                offset += item['length']
                while (stamp_index < len(stamps) and
                       stamps[stamp_index]['end'] <= offset):
                    stamp = stamps[stamp_index]
                    need(previous_end < integer(stamp['end']) <= offset and
                         integer(stamp['ns']) == item['ns'],
                         'newline stamp not derived from original byte receipt')
                    previous_end = stamp['end']
                    stamp_index += 1
                total += item['length']
                previous_byte_ns = item['ns']
            need(item['event'] != 'interrupted-bytes', 'interrupted transcript')
            last = item
            count += 1
    need(count >= 3 and first['event'] == 'before-launch', 'resource transcript')
    equal(first['argv'], spec['argv'], 'resource argv')
    equal(first['cwd'], spec['cwd'], 'resource cwd')
    equal(first['env'], spec['env'], 'resource entire environment')
    need(stamp_index == len(stamps), 'unbound newline receipt')
    equal(launch, dict(event='launch', ns=process['started_ns']), 'launch clock')
    equal(last, dict(event='exit', **process), 'exit process receipt')
    need(integer(started['monotonic_ns']) <= process['started_ns'],
         'started receipt after launch')
    need(total == files.identity(root / 'rows' / (name + suffix + '.log'))[1],
         'resource log byte count')


def verify_raw(root, frozen, slot, raw, files, resource_pin, previous_end):
    name = slot['slot_id']
    base = root / 'rows'
    files.check(base / (name + '.json'), load(base / (name + '.done'))['sha256'])
    equal(load(base / (name + '.json')), raw, 'analysis raw row')
    required = {name + s for s in ('.started', '.log', '.resources',
                                   '.validation.log', '.validation.resources')}
    need(set(raw['hashes']) == required, 'raw receipt inventory')
    for filename, expected in raw['hashes'].items():
        files.check(inside(base, filename), expected)
    launch = frozen['launch'][name]
    started = load(base / (name + '.started'))
    need(set(started) == {'slot', 'epoch', 'launch', 'monotonic_ns'},
         'started fields')
    equal(started['slot'], slot, 'started slot')
    equal(started['epoch'], frozen['manifest']['epoch'], 'started epoch')
    equal(started['launch'], launch, 'started launch')
    p, v = raw['process'], raw['validator_process']
    for proc in (p, v):
        for key in ('started_ns', 'finished_ns', 'max_rss_kib', 'returncode'):
            integer(proc[key])
        need(proc['returncode'] == 0 and all(proc[k] is False for k in
             ('timed_out', 'interrupted', 'oom')) and
             0 <= proc['started_ns'] < proc['finished_ns'] and
             proc['finished_ns'] - proc['started_ns'] <= 600 * 10**9 and
             0 < proc['max_rss_kib'] <= frozen['policy']['max_rss_kib'],
             'native/validator process resource failure')
    need(previous_end is None or previous_end <= started['monotonic_ns'],
         'previous validator overlaps next started row')
    need(p['finished_ns'] <= v['started_ns'], 'validator overlaps native')
    validator_spec = dict(launch['validator'])
    validator_spec['env'] = dict(validator_spec['env'],
        HHREF_LOG=str(base / (name + '.log')),
        HHREF_ORACLE=str(inside(root, launch['oracle'])),
        HHREF_OUTPUTS=canonical(raw['outputs']).decode().strip(),
        HHREF_IDENTITIES=canonical(slot['identities']).decode().strip(),
        HHREF_LOG_SHA256=raw['hashes'][name + '.log'],
        HHREF_ORACLE_SHA256=frozen['files'][launch['oracle']])
    verify_transcript(root, name, '', p, launch['command'], started, files)
    verify_transcript(root, name, '.validation', v, validator_spec, started,
                      files)
    need(next(iter(stream_events(base / (name + '.validation.log'), v)),
              None) is None, 'native protocol in validator stdout')
    need(set(raw['outputs']) == set(launch['outputs']), 'output inventory')
    equal(raw['observed_outputs'], raw['outputs'], 'observed outputs')
    for filename, expected in raw['outputs'].items():
        files.check(inside(root, filename), expected)
    validation = dict(valid=True, epoch=frozen['manifest']['epoch'],
        slot_id=name, log_sha256=raw['hashes'][name + '.log'],
        oracle_sha256=frozen['files'][launch['oracle']],
        identities=slot['identities'], outputs=raw['outputs'])
    equal(raw['validation'], validation, 'validator assertion')
    equal(load(base / (name + '.validation.log')), validation,
          'archived validator receipt')
    for key in ('preflight', 'resources_after'):
        verify_resources(raw[key], resource_pin, frozen['policy'])
    return v['finished_ns']


def verify_native_layout(root, layout, files):
    """Rehash actual retained native bytes/modes, without importing runtime code."""
    expected = {}
    for kind in ('dirs', 'links', 'files'):
        for key in layout[kind]:
            need(key not in expected and (key == 'native-root' or
                 key.startswith('native-root/')), 'native layout collision')
            expected[key] = kind
    seen, todo = set(), [root / 'native-root']
    device = root.stat().st_dev
    while todo:
        path = todo.pop()
        key = str(path.relative_to(root))
        need(key in expected, 'unexpected native entry: ' + key)
        info = path.lstat()
        need(info.st_dev == device, 'native device drift')
        kind = expected[key]
        mode = stat.S_IMODE(info.st_mode)
        seen.add(key)
        if kind == 'dirs':
            need(stat.S_ISDIR(info.st_mode) and mode == layout[kind][key],
                 'native directory type/mode')
            todo.extend(path.iterdir())
        elif kind == 'links':
            item = layout[kind][key]
            need(stat.S_ISLNK(info.st_mode) and mode == item['mode'] and
                 os.readlink(path) == item['target'], 'native symlink drift')
        else:
            item = layout[kind][key]
            need(stat.S_ISREG(info.st_mode) and mode == item['mode'] and
                 info.st_size == item['size'], 'native file type/mode/size')
            files.check(path, item['sha256'])
    need(seen == set(expected), 'missing native entries')


def verify_frozen(root, frozen, files):
    need(frozen['version'] == 'task24-lossless-controller-v2' and
         frozen['root'] == str(root), 'frozen root/version')
    files.check(root / 'manifest.json', load(root / 'frozen.json')['sha256'])
    for name, expected in frozen['files'].items():
        files.check(inside(root, name), expected)
    equal(load(root / 'checker-manifest.json'), frozen['manifest'],
          'direct arithmetic manifest')
    config = load(root / 'config.json')
    equal(config['manifest'], {k: v for k, v in frozen['manifest'].items()
                              if k != 'slots'}, 'config manifest')
    equal(config['policy'], frozen['policy'], 'config policy')
    for name, item in config['files'].items():
        equal(item['sha256'], frozen['files'][name], 'config file pin')
    need(set(frozen['launch']) == {s['slot_id'] for s in
                                   frozen['manifest']['slots']}, 'launch slots')
    outputs = set()
    for slot in frozen['manifest']['slots']:
        launch = frozen['launch'][slot['slot_id']]
        need(set(launch['identity_files']) == set(BINDINGS), 'identity closures')
        for key in BINDINGS:
            paths = launch['identity_files'][key]
            need(isinstance(paths, list) and paths and
                 len(paths) == len(set(paths)), 'identity closure inventory')
            pin = hashlib.sha256(canonical(
                {p: frozen['files'][p] for p in paths})).hexdigest()
            equal(slot['identities'][key], pin, 'closure ' + key)
        for key in ('command', 'validator'):
            spec = launch[key]
            need(Path(spec['argv'][0]).is_absolute(), 'nonabsolute executable')
            # Host executable aliases may legitimately be symlinks. Pin the
            # actual target bytes, as the original sha(executable) did.
            files.check(Path(spec['argv'][0]).resolve(strict=True),
                        spec['executable_sha256'])
        for output in launch['outputs']:
            inside(root, output)
            need(output.startswith('work/') and output not in outputs and
                 output not in frozen['files'], 'output ownership collision')
            outputs.add(output)
        ids = slot['identities']
        equal(ids['semantics'], frozen['files'][launch['oracle']], 'oracle pin')
        equal(ids['resources'], hashlib.sha256(canonical(
            frozen['manifest']['resources'])).hexdigest(), 'resources pin')
        equal(ids['instrumentation'], hashlib.sha256(canonical(
            {t: frozen['files']['tools/' + t] for t in TOOLS})).hexdigest(),
            'instrumentation pin')
    external = load(root / 'controls/external.json')
    for name, expected in external.items():
        need(Path(name).is_absolute(), 'external path is not absolute')
        files.check(Path(name).resolve(strict=True), expected)
    verify_native_layout(root, load(root / 'controls/native-root-layout.json'),
                         files)
    # Actual coordinator bytes as well as the retained implementation copies.
    workflow = load(HERE / 'workflow-seal.json')
    need(isinstance(workflow, dict) and workflow, 'missing workflow code pins')
    for name, expected in workflow.items():
        files.check(inside(HERE, name), expected)
    files.check(HERE / 'freeze.json', load(HERE / 'freeze-seal.json')['sha256'])
    freeze = load(HERE / 'freeze.json')
    files.check(root / 'manifest.json', freeze['manifest_sha256'])
    equal(freeze['source'], frozen['manifest']['candidate_revision'],
          'prospective candidate revision')
    equal(freeze['reference'], frozen['manifest']['reference_revision'],
          'prospective reference revision')
    for name in ('admission.py', 'run.py', 'resume.py', 'native_root.py'):
        files.check(HERE / name, frozen['files']['controls/retest-' + name])
    for name in TOOLS:
        files.check(HERE.parent / 'storage-v2' / 'driver' / name,
                    frozen['files']['tools/' + name])


def reference_guards(rows):
    """Reproduce admission.py's exact early-guard receipt shape independently."""
    blocks = sorted({row['block'] for row in rows})
    need(blocks and all(sum(r['block'] == b for r in rows) == 8
                        for b in blocks), 'guard requires whole blocks')
    decisions = []
    if blocks == [0]:
        for boundary in ('parent', 'postload'):
            xs = [decimal(x) for x in values(rows, boundary)]
            result = comparisons([min(xs)], [max(xs)])['p95']
            decisions.append(dict(scope='initial_block_range',
                                  boundary=boundary, **result))
    # Admission uses freshly normalized dictionaries in manifest goal order.
    # Archived canonical JSON sorts object keys; recover the original order
    # from the rotated list instead of trusting that deserialized key order.
    order, rotation = rows[0]['warm_goal_order'], rows[0]['rotation']
    goals = order[-rotation:] + order[:-rotation] if rotation else order
    for left, right in itertools.combinations(blocks, 2):
        boundaries = [('parent', None), ('postload', None)] + [
            ('warm', goal) for goal in goals]
        for boundary, goal in boundaries:
            summaries = [summarize(values(
                [r for r in rows if r['block'] == b], boundary, goal))
                for b in (left, right)]
            for statistic in ('median', 'p95'):
                low, high = sorted(s[statistic] for s in summaries)
                ceiling = '1.05' if statistic == 'median' else '1.10'
                result = comparisons([low], [high], ceiling)[statistic]
                decisions.append(dict(scope='block_pair', blocks=[left, right],
                    boundary=boundary, goal=goal, statistic=statistic,
                    **result))
        for rotation in range(8):
            for boundary in ('parent', 'postload'):
                xs = [decimal(x) for x in values([r for r in rows if
                    r['rotation'] == rotation and r['block'] in (left, right)],
                    boundary)]
                result = comparisons([min(xs)], [max(xs)])['p95']
                decisions.append(dict(scope='first_goal_pair',
                    blocks=[left, right], rotation=rotation,
                    boundary=boundary, **result))
    return dict(blocks=blocks, pass_all=all(d['pass'] for d in decisions),
                decisions=decisions)


def exit_code(path):
    need(path.is_file() and not path.is_symlink(),
         'missing/nonregular terminal receipt: ' + str(path))
    code = path.read_text().strip()
    need(code in ('0', '1', '2'), 'nonterminal exit receipt: ' + str(path))
    return int(code)


def verify_terminal(root, report, rows, files):
    """Bind the full checker status, not cold status, to the outer workflow.

    run.py seals admission AFTER c.run publishes complete.json. A complete
    PASS therefore cannot substitute for successful coordinator delivery.
    Inconsistent/missing bindings reject; consistent non-PASS may still agree
    arithmetically, but can never accept TASK24.
    """
    expected = {'PASS': 0, 'FAIL': 1, 'INVALID': 2}[report['status']]
    code = exit_code(HERE / 'run.exit')
    need(code == expected, 'run.exit disagrees with full checker status')
    workflow = load(HERE / 'workflow-seal.json')
    need(isinstance(workflow, dict) and
         {'admission.py', 'run.py', 'resume.py', 'native_root.py'} <=
         workflow.keys(), 'missing coordinator workflow pins')
    for name, pin in workflow.items():
        files.check(inside(HERE, name), pin)
    delivered = ('launch_final.py' in workflow or
                 'delivery-seal.json' in workflow)
    supervisor = HERE / 'supervisor.exit'
    supervisor_code = None
    if delivered or supervisor.exists() or supervisor.is_symlink():
        supervisor_code = exit_code(supervisor)
        need(supervisor_code == expected,
             'supervisor.exit disagrees with full checker status')
    blockers = []
    if report['status'] != 'PASS':
        blockers.append('full checker status is ' + report['status'])
    for directory, names in ((HERE, ('supervisor-error.json',
            'manager-error.json', 'resume-expired.json')),
            (root, ('coordinator-stop.json', 'reference-stop.json'))):
        for name in names:
            path = directory / name
            if path.exists() or path.is_symlink():
                blockers.append('workflow failure marker: ' + str(path))
    seal = load(root / 'admission-seal.json')
    need(isinstance(seal, dict) and set(seal) == {'sha256'},
         'admission seal fields')
    files.check(root / 'admission.jsonl', seal['sha256'])
    guards = {}
    references = [row for row in rows if row['role'] == 'reference']
    for block in range(3):
        path = root / ('reference-guard-%d.json' % block)
        expected_guard = reference_guards(
            [r for r in references if r['block'] <= block])
        need(expected_guard['blocks'] == list(range(block + 1)),
             'missing reference guard prefix')
        equal(load(path), expected_guard, 'reference guard %d' % block)
        guards[path.name] = files.identity(path)[0]
        if not expected_guard['pass_all']:
            blockers.append('reference guard %d failed' % block)
    return dict(run_exit=code, supervisor_exit=supervisor_code,
        delivery_workflow=delivered, admission_sha256=seal['sha256'],
        admission_seal_sha256=files.identity(root / 'admission-seal.json')[0],
        workflow_sha256=files.identity(HERE / 'workflow-seal.json')[0],
        guards=guards, acceptance_blockers=blockers)


def audit(root):
    """Read-only full audit; caller MUST hold locks and establish terminality."""
    root = Path(root).resolve()
    # All these checks precede any payload/native/log hashing.
    need((root / 'complete.json').is_file(),
         'no terminal complete.json; partial/reference stop is NOT a full audit')
    need((root / 'analysis.json').is_file() or
         Path(str(root / 'analysis.json') + '.gz').is_file(),
         'no analysis.json; use the separate terminal-rejection audit')
    complete = load(root / 'complete.json')
    analysis = load(root / 'analysis.json')
    need(len(analysis['rows']) == len(analysis['raw_rows']) == 360,
         'partial collection: full audit requires 360 normalized AND raw rows')
    manifest, rows = analysis['manifest'], analysis['rows']
    report = derive_report(manifest, rows)
    finishing = load(root / 'finishing.json')
    execution = load(root / 'execution.json')
    finish = integer(finishing['finished_ns'])
    deadline = integer(execution['deadline_ns'])
    if finish > deadline:
        report.update(status='INVALID', valid=False)
        report['errors'].append('hard serial deadline exceeded')
    equal(report, analysis['report'], 'full arithmetic report')
    files = Files()
    terminal = verify_terminal(root, report, rows, files)
    frozen = load(root / 'manifest.json')
    equal(frozen['manifest'], manifest, 'analysis manifest')
    verify_frozen(root, frozen, files)
    actual = {str(p.relative_to(root)) for p in (root / 'rows').iterdir()
              if p.is_file()} | {'analysis.json', 'execution.json',
                                 'finishing.json'}
    need(set(complete['hashes']) == actual, 'completion inventory drift')
    for name, pin in complete['hashes'].items():
        files.check(inside(root, name), pin)
    equal(complete['status'], report['status'], 'completion status')
    need(integer(complete['finished_ns']) == finish, 'finish journal mismatch')
    files.check(root / 'analysis.json', finishing['analysis_sha256'])
    allowed = set()
    for slot in manifest['slots']:
        for suffix in ('.json', '.done', '.started', '.log', '.resources',
                       '.validation.log', '.validation.resources'):
            name = slot['slot_id'] + suffix
            allowed.add(name)
            allowed.add(name + '.gz')
    need(all(p.is_file() and p.name in allowed for p in (root / 'rows').iterdir()),
         'unexpected/unsealed raw inventory')
    resource_pin = load(root / 'controls/resource-identity.json')
    previous = None
    for slot, raw, row in zip(manifest['slots'], analysis['raw_rows'], rows):
        previous = verify_raw(root, frozen, slot, raw, files, resource_pin,
                              previous)
        equal(reconstruct(root, frozen, slot, raw), row,
              'independent raw normalization ' + slot['slot_id'])
    need(previous <= complete['finished_ns'], 'finish before last validator')
    # Re-read terminal anchors after all streaming work, detecting drift.
    equal(load(root / 'complete.json'), complete, 'terminal seal changed')
    files.check(root / 'manifest.json', load(root / 'frozen.json')['sha256'])
    equal(verify_terminal(root, report, rows, files), terminal,
          'terminal workflow changed')
    cold = [x for x in report['latency'] if x['boundary'] != 'warm']
    cold_status = ('PASS' if all(x['pass'] for x in cold) else 'FAIL') if \
        report['valid'] else 'INVALID'
    reasons = list(terminal['acceptance_blockers'])
    if cold_status != 'PASS':
        reasons.append('cold arithmetic status is ' + cold_status)
    return dict(audit_status='AGREES', audit_agrees=True, root=str(root),
        epoch=manifest['epoch'], full_status=report['status'],
        task24_cold_status=cold_status, task24_cold_accepted=not reasons,
        task24_not_accepted_reasons=reasons, terminal_workflow=terminal,
        full_report_is_not_task24_cold_only=True,
        physical_rows=360, reference_rows=24, candidate_rows=336,
        physical_candidate_arms=14, logical_candidate_arms=20,
        raw_reconstructed_rows=360, candidate_inequalities=1040,
        cold_inequalities=720, warm_inequalities=320, reference_controls=76,
        cold_passed=sum(x['pass'] for x in cold),
        warm_passed=sum(x['pass'] for x in report['latency'] if
                        x['boundary'] == 'warm'),
        reference_passed=sum(x['pass'] for x in report['reference_stability']),
        hashed_paths=len(files.paths), streamed_original_bytes=files.bytes,
        native_or_validator_launched=False,
        limitations=[
            'Semantic oracle and consumed-work sharing proof are not re-proved.',
            'Historical observer/validator truth is bound, not re-observed.',
            'No external signature, off-host custody or host-isolation claim.',
            'Full FAIL/INVALID can agree; neither accepts TASK24.'],
        report=report)


@contextmanager
def terminal_locks(root):
    """Never create runtime files, wait for active work, or authorize a launch."""
    marker = HERE / 'run.exit'
    need(marker.is_file(), 'coordinator is not terminal (run.exit absent)')
    code = exit_code(marker)
    # The supervisor and original controller use these persistent lock inodes.
    with (HERE / 'supervisor.lock').open('rb') as supervisor:
        fcntl.flock(supervisor, fcntl.LOCK_SH | fcntl.LOCK_NB)
        with (root / '.lock').open('rb') as epoch:
            fcntl.flock(epoch, fcntl.LOCK_SH | fcntl.LOCK_NB)
            need(exit_code(marker) == code, 'terminal marker changed')
            yield
            need(exit_code(marker) == code, 'terminal marker changed')


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=DEFAULT_ROOT)
    args = parser.parse_args(argv)
    destination = HERE / 'final-audit.json'
    if destination.exists():
        print('Refusing to overwrite ' + str(destination), file=sys.stderr)
        return 2
    result = dict(audit_status='REJECTED', audit_agrees=False,
                  task24_cold_accepted=False, native_or_validator_launched=False)
    try:
        root = args.root.resolve()
        with terminal_locks(root):
            result = audit(root)
    except (OSError, EOFError, ValueError, KeyError, TypeError, ArithmeticError,
            IndexError, AttributeError, RecursionError, UnicodeError,
            zlib.error) as error:
        message = type(error).__name__ + ': ' + str(error)
        result = dict(audit_status='REJECTED', audit_agrees=False,
            task24_cold_accepted=False, task24_not_accepted_reasons=[message],
            native_or_validator_launched=False, error=message)
    try:
        with destination.open('x') as stream:
            json.dump(result, stream, sort_keys=True, indent=2)
            stream.write('\n')
            stream.flush()
            os.fsync(stream.fileno())
    except OSError as error:
        print('Cannot publish exclusive audit: ' + str(error), file=sys.stderr)
        return 2
    summary = {k: v for k, v in result.items() if k not in ('report', 'limitations')}
    print(json.dumps(summary, sort_keys=True))
    return 0 if result['audit_agrees'] else 2


if __name__ == '__main__':
    sys.exit(main())
