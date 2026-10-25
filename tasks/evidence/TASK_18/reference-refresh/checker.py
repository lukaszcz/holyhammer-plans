#!/usr/bin/env python3
"""NEW refreshed-reference engineering arithmetic/normalized-receipt checker.

API: schedule() -> 57 ordered descriptors; check(manifest, rows) -> JSON-safe
report. CLI: python3 -B checker.py MANIFEST.json ROWS.json [--output REPORT].
Exit codes: 0 PASS, 1 valid candidate FAIL, 2 INVALID (including noise).
No launching, native imports, evidence rewriting or success filtering.

Manifest schema (see test_checker.fixture() for an executable example):
  schema_version: SCHEMA; epoch: nonempty string; goals: eight ordered names;
  reference_revision: REFERENCE_REVISION; candidate_revision: 40-hex commit;
  workload: WORKLOAD; resources: {minheap_mib: int, maxheap_mib: 4096,
      gcthreads: 1, trial_timeout_seconds: 600}; slots: ordered list.
Each slot: slot_id (unique string), role/method/state/rotation/block from
schedule(), identities: exact mapping of IDENTITY_KEYS to SHA256 strings.
Sources/runtimes may differ by role; kernel, inputs, resources, instrumentation
must agree across roles. Checkpoints agree within each candidate state.
Outputs are canonical all-goal ranking hashes, independent of call rotation;
kNN (all states) must match reference, other methods their independent oracle.

Each normalized row repeats its slot exactly and adds:
  epoch, status='complete', returncode=0, started=True, interrupted=False,
  timed_out=False, oom=False, semantic_checks=True, resource_checks=True,
  restore='file' (NB/MeSh), 'skipped' (kNN/MePo), 'none' (reference),
  active_prefix=0/1024/4096/8192 (reference=0), first_goal, warm_goal_order,
  started_ns/finished_ns (common monotonic clock, serial process interval),
  parent_seconds, postload_seconds (already fully charged cold boundaries),
  warm_seconds: {goal: [20 positive finite call seconds in round order]}.
Cold/postload must include all earlier bootstrap/import/compatibility work;
parent ends at flushed COMPLETE first result, not process exit. Warm rounds
follow the cyclic goal order, with no batching, cache or divided batch times.
Numeric seconds may be strings or JSON numbers; JSON is parsed as Decimal.

The normalizer MUST verify raw logs, output/state/semantic/resource receipts,
all identities, clock additions and individual-call order before emitting these
fields. A hash/boolean here is a checked normalized assertion, not a substitute
for the underlying evidence. This checker does not discover source closures,
verify archives, qualify the reference implementation, or prove restore/clock
instrumentation honest. A PASS is only this engineering comparison gate, NOT
TASK18 completion or final certification. The enclosing preflight owns those
provenance/retention/semantic audits and freezes the checker before launch.
Sharing is deliberately unsupported in v1: do not duplicate a physical receipt
into logical rows; sharing requires its own frozen proof/schema.
"""

import argparse
from decimal import Decimal, InvalidOperation, ROUND_HALF_EVEN, localcontext
import itertools
import json
from pathlib import Path
import re
import sys

SCHEMA = 'task18-reference-refresh-v1'
REFERENCE_REVISION = 'cccaa27d7099cbadc886983020cbe745db7793f3'
METHODS = ('kNN', 'MePo', 'NB', 'MeSh')
STATES = ('E', 'R', 'G', 'M')
PREFIXES = dict(zip(STATES, (0, 1024, 4096, 8192)))
WORKLOAD = {'theories': 279, 'n': 128, 'admitted_rows': 27587,
            'raw_bindings': 29376, 'reference_context': [],
            'state_prefixes': PREFIXES}
IDENTITY_KEYS = frozenset(('source', 'runtime', 'kernel', 'inputs',
                           'checkpoint', 'controls', 'outputs', 'semantics',
                           'resources', 'instrumentation'))
DESCRIPTORS = ('role', 'method', 'state', 'rotation', 'block')
CEILING = Decimal('1.10')
SHA256 = re.compile(r'[0-9a-f]{64}\Z')


class InvalidEvidence(ValueError):
    """Evidence cannot support a latency decision."""


def require(condition, message):
    if not condition:
        raise InvalidEvidence(message)


def schedule():
    """Unshared order: 3 refs, 24 candidates, 3 refs, 24 candidates, 3 refs."""
    arms = [(method, state) for state in STATES for method in METHODS]
    candidates = []
    for rotation in range(3):
        order = list(reversed(arms)) if rotation == 1 else arms
        candidates.extend(dict(role='candidate', method=m, state=s,
                               rotation=rotation, block=None)
                          for m, s in order)

    def reference(block):
        return [dict(role='reference', method='kNN', state='E',
                     rotation=r, block=block) for r in range(3)]

    return (reference(0) + candidates[:24] + reference(1) + candidates[24:] +
            reference(2))


def seconds(value):
    require(not isinstance(value, bool) and
            isinstance(value, (str, int, float, Decimal)),
            'invalid clock type')
    try:
        result = Decimal(str(value))
    except InvalidOperation as error:
        raise InvalidEvidence('invalid clock') from error
    require(result.is_finite() and result > 0, 'nonpositive/nonfinite clock')
    return result


def summarize(values):
    """Frozen TASK04 Decimal50 median and integer nearest-rank p95."""
    xs = sorted(seconds(x) for x in values)
    require(bool(xs), 'empty latency sample')
    n = len(xs)
    with localcontext() as context:
        context.prec = 50
        context.rounding = ROUND_HALF_EVEN
        return {'n': n, 'median': (xs[(n-1)//2] + xs[n//2]) / 2,
                'p95': xs[(95*n + 99)//100 - 1]}


def compare(reference, candidate, ceiling=CEILING):
    r, c = summarize(reference), summarize(candidate)
    with localcontext() as context:
        context.prec = 50
        context.rounding = ROUND_HALF_EVEN
        return {stat: {'reference_n': r['n'], 'candidate_n': c['n'],
                       'reference': str(r[stat]), 'candidate': str(c[stat]),
                       'ratio': str(c[stat] / r[stat]),
                       'ceiling': str(ceiling),
                       'pass': c[stat] <= ceiling * r[stat]}
                for stat in ('median', 'p95')}


def _integer(value, label):
    require(type(value) is int, label + ' must be an integer')
    return value


def _manifest(manifest):
    require(isinstance(manifest, dict), 'manifest must be an object')
    require(manifest['schema_version'] == SCHEMA, 'wrong schema version')
    require(isinstance(manifest['epoch'], str) and manifest['epoch'].strip(),
            'missing epoch')
    require(manifest['reference_revision'] == REFERENCE_REVISION,
            'wrong natural reference revision')
    candidate_revision = manifest['candidate_revision']
    require(isinstance(candidate_revision, str) and
            re.fullmatch(r'[0-9a-f]{40}', candidate_revision),
            'invalid candidate revision')
    goals = manifest['goals']
    require(isinstance(goals, list) and len(goals) == 8 and
            all(isinstance(g, str) and g.strip() for g in goals) and
            len(set(goals)) == 8, 'eight unique ordered goals required')
    # Compare canonical JSON as well: Python equality alone equates True and 1.
    require(json.dumps(manifest['workload'], sort_keys=True) ==
            json.dumps(WORKLOAD, sort_keys=True), 'wrong fixed workload')
    resources = manifest['resources']
    require(isinstance(resources, dict) and set(resources) ==
            {'minheap_mib', 'maxheap_mib', 'gcthreads',
             'trial_timeout_seconds'}, 'wrong resource fields')
    for key, value in resources.items():
        _integer(value, key)
    require(resources['maxheap_mib'] == 4096 and
            0 < resources['minheap_mib'] <= 4096 and
            resources['gcthreads'] == 1 and
            resources['trial_timeout_seconds'] == 600, 'wrong resource limits')
    slots = manifest['slots']
    require(isinstance(slots, list) and len(slots) == 57,
            '57 unshared slots required')
    seen = set()
    for slot, expected in zip(slots, schedule()):
        require(isinstance(slot, dict), 'slot must be an object')
        require(set(slot) == set(DESCRIPTORS) | {'slot_id', 'identities'},
                'wrong slot fields')
        require(isinstance(slot['slot_id'], str) and
                slot['slot_id'].strip() and slot['slot_id'] not in seen,
                'invalid/duplicate slot identity')
        seen.add(slot['slot_id'])
        _integer(slot['rotation'], 'rotation')
        if slot['block'] is not None:
            _integer(slot['block'], 'block')
        require(all(slot[k] == expected[k] for k in DESCRIPTORS),
                'schedule mismatch at ' + slot['slot_id'])
        ids = slot['identities']
        require(isinstance(ids, dict) and set(ids) == IDENTITY_KEYS and
                all(isinstance(v, str) and SHA256.fullmatch(v)
                    for v in ids.values()), 'invalid pinned identities')
    for key in ('kernel', 'inputs', 'resources', 'instrumentation'):
        require(len({s['identities'][key] for s in slots}) == 1,
                'unmatched reference/candidate ' + key)
    for role in ('reference', 'candidate'):
        same_role = [s for s in slots if s['role'] == role]
        for key in ('source', 'runtime'):
            require(len({s['identities'][key] for s in same_role}) == 1,
                    'role identity drift: ' + key)
    reference = [s for s in slots if s['role'] == 'reference']
    for key in IDENTITY_KEYS:
        require(len({s['identities'][key] for s in reference}) == 1,
                'reference identity drift: ' + key)
    for state in STATES:
        group = [s for s in slots if s['role'] == 'candidate' and
                 s['state'] == state]
        require(len({s['identities']['checkpoint'] for s in group}) == 1,
                'checkpoint drift within state ' + state)
        for method in METHODS:
            arm = [s for s in group if s['method'] == method]
            for key in IDENTITY_KEYS:
                require(len({s['identities'][key] for s in arm}) == 1,
                        'arm identity drift: ' + key)
    require(len({s['identities']['checkpoint'] for s in slots
                 if s['role'] == 'candidate'}) == 4,
            'four distinct E/R/G/M checkpoints required')
    knn_outputs = {s['identities']['outputs'] for s in slots
                   if s['method'] == 'kNN'}
    require(len(knn_outputs) == 1, 'kNN/reference output mismatch')
    return goals, slots


def _rows(manifest, rows, goals, slots):
    require(isinstance(rows, list) and len(rows) == len(slots),
            'missing/extra process rows (never filter failed rows)')
    previous_end = None
    for row, slot in zip(rows, slots):
        require(isinstance(row, dict), 'row must be an object')
        label = slot['slot_id']
        for key in ('slot_id',) + DESCRIPTORS + ('identities',):
            require(row[key] == slot[key],
                    'row identity/order drift: ' + label)
        _integer(row['rotation'], 'rotation')
        if row['block'] is not None:
            _integer(row['block'], 'block')
        require(row['epoch'] == manifest['epoch'], 'row epoch drift: ' + label)
        require(row['status'] == 'complete' and
                _integer(row['returncode'], 'returncode') == 0,
                'failed/incomplete process: ' + label)
        for key in ('started', 'semantic_checks', 'resource_checks'):
            require(row[key] is True, key + ' not verified: ' + label)
        for key in ('interrupted', 'timed_out', 'oom'):
            require(row[key] is False, key + ': ' + label)
        restore = ('none' if row['role'] == 'reference' else
                   'file' if row['method'] in ('NB', 'MeSh') else 'skipped')
        require(row['restore'] == restore, 'wrong public restore: ' + label)
        active = 0 if row['role'] == 'reference' else PREFIXES[row['state']]
        require(_integer(row['active_prefix'], 'active_prefix') == active,
                'wrong state prefix: ' + label)
        rotation = row['rotation']
        order = goals[rotation:] + goals[:rotation]
        require(row['first_goal'] == goals[rotation] and
                row['warm_goal_order'] == order, 'wrong goal order: ' + label)
        start = _integer(row['started_ns'], 'started_ns')
        end = _integer(row['finished_ns'], 'finished_ns')
        require(0 <= start < end and
                (previous_end is None or previous_end <= start),
                'invalid/nonserial process clocks: ' + label)
        previous_end = end
        with localcontext() as context:
            context.prec = 50
            context.rounding = ROUND_HALF_EVEN
            elapsed = Decimal(end - start) / Decimal(1000000000)
            parent = seconds(row['parent_seconds'])
            postload = seconds(row['postload_seconds'])
            require(postload <= parent <= elapsed <= Decimal(600),
                    'cold clocks/timeout inconsistent: ' + label)
            warm = row['warm_seconds']
            require(isinstance(warm, dict) and set(warm) == set(goals),
                    'missing/extra warm goals: ' + label)
            total = parent
            for goal in goals:
                require(isinstance(warm[goal], list) and len(warm[goal]) == 20,
                        '20 individual warm calls/goal required: ' + label)
                total += sum((seconds(x) for x in warm[goal]), Decimal(0))
            require(total <= elapsed, 'call clocks exceed elapsed: ' + label)


def _values(rows, boundary, goal=None):
    if goal is None:
        return [r[boundary + '_seconds'] for r in rows]
    return [x for r in rows for x in r['warm_seconds'][goal]]


def _decisions(rows, goals):
    refs = [r for r in rows if r['role'] == 'reference']
    latency = []
    for state in STATES:
        for method in METHODS:
            candidates = [r for r in rows if r['role'] == 'candidate' and
                          r['method'] == method and r['state'] == state]

            def append(scope, boundary, reference, candidate, goal=None):
                for stat, result in compare(reference, candidate).items():
                    latency.append(dict(method=method, state=state,
                                        scope=scope, boundary=boundary,
                                        goal=goal, statistic=stat, **result))

            for boundary in ('parent', 'postload'):
                append('pooled', boundary, _values(refs, boundary),
                       _values(candidates, boundary))
            for goal in goals:
                append('pooled', 'warm', _values(refs, 'warm', goal),
                       _values(candidates, 'warm', goal), goal)
            for rotation in range(3):
                rgroup = [r for r in refs if r['rotation'] == rotation]
                cgroup = [r for r in candidates if r['rotation'] == rotation]
                for boundary in ('parent', 'postload'):
                    append('first_goal', boundary, _values(rgroup, boundary),
                           _values(cgroup, boundary), goals[rotation])
    return latency


def _stability(rows, goals):
    refs = [r for r in rows if r['role'] == 'reference']
    stability = []
    boundaries = [('parent', None), ('postload', None)] + [
        ('warm', goal) for goal in goals]
    for left, right in itertools.combinations(range(3), 2):
        for boundary, goal in boundaries:
            summaries = [summarize(_values(
                [r for r in refs if r['block'] == block], boundary, goal))
                for block in (left, right)]
            for stat in ('median', 'p95'):
                low, high = sorted(s[stat] for s in summaries)
                ceiling = Decimal('1.05' if stat == 'median' else '1.10')
                result = compare([low], [high], ceiling)[stat]
                stability.append(dict(scope='block_pair', blocks=[left, right],
                                      boundary=boundary, goal=goal,
                                      statistic=stat, **result))
    for rotation in range(3):
        for boundary in ('parent', 'postload'):
            xs = [seconds(x) for x in _values(
                [r for r in refs if r['rotation'] == rotation], boundary)]
            result = compare([min(xs)], [max(xs)])['p95']
            stability.append(dict(scope='first_goal', boundary=boundary,
                                  goal=goals[rotation], statistic='max/min',
                                  **result))
    return stability


def check(manifest, rows):
    """Fail closed; never mutate receipts or erase valid candidate failures."""
    report = {'schema_version': SCHEMA, 'status': 'INVALID', 'valid': False,
              'errors': [], 'latency': [], 'reference_stability': []}
    try:
        goals, slots = _manifest(manifest)
        _rows(manifest, rows, goals, slots)
        report['latency'] = _decisions(rows, goals)
        report['reference_stability'] = _stability(rows, goals)
        require(len(report['latency']) == 512, 'internal decision count error')
        require(len(report['reference_stability']) == 66,
                'internal reference count error')
        report['candidate_pass'] = all(x['pass'] for x in report['latency'])
        report['reference_valid'] = all(x['pass'] for x in
                                        report['reference_stability'])
        report['valid'] = report['reference_valid']
        if not report['reference_valid']:
            report['errors'].append('unstable reference cohort')
        else:
            report['status'] = 'PASS' if report['candidate_pass'] else 'FAIL'
        report['epoch'] = manifest['epoch']
    except (InvalidEvidence, KeyError, TypeError, ValueError, ArithmeticError,
            OverflowError) as error:
        report['errors'].append(str(error))
    return report


def _unique_object(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, 'duplicate JSON key: ' + key)
        result[key] = value
    return result


def load_json(path):
    """Keep decimal lexemes; reject ambiguous keys/nonstandard NaN literals."""
    def invalid_constant(value):
        raise InvalidEvidence('nonfinite JSON constant: ' + value)

    return json.loads(Path(path).read_text(), parse_float=Decimal,
                      parse_constant=invalid_constant,
                      object_pairs_hook=_unique_object)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('manifest')
    parser.add_argument('rows')
    parser.add_argument('--output')
    args = parser.parse_args(argv)
    try:
        report = check(load_json(args.manifest), load_json(args.rows))
    except (OSError, ValueError, ArithmeticError) as error:
        report = {'status': 'INVALID', 'valid': False, 'errors': [str(error)]}
    text = json.dumps(report, indent=2, sort_keys=True) + '\n'
    if args.output:
        # Never clobber an existing analysis, especially an input receipt.
        with Path(args.output).open('x') as output:
            output.write(text)
    else:
        sys.stdout.write(text)
    return {'PASS': 0, 'FAIL': 1, 'INVALID': 2}[report['status']]


if __name__ == '__main__':
    sys.exit(main())
