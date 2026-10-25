#!/usr/bin/env python3
"""Serial refreshed-reference controller (not native launch authority).

prepare CONFIG EPOCH copies and freezes an explicit epoch config; run EPOCH
executes it; verify EPOCH only reads; normalize EPOCH never launches anything.
CLI EPOCH must be under .agent-files. normalize emits manifest/raw rows/rows/
report, or --output NAME writes an exclusive epoch-relative checker rows file;
checker-manifest.json is the corresponding direct checker CLI manifest.
All commands, including an INDEPENDENT semantic validator, must be supplied.
There is no implicit HOL installation, inherited environment, shell, or retry.

Config API (test_controller.config is an executable synthetic example):
  manifest: checker metadata, excluding slots (generated slot-00 .. slot-56)
  files: {epoch-relative target: {source: config-relative/absolute, sha256: ...}}
  policy: min_free_disk_bytes, min_available_memory_bytes, max_rss_kib,
          hard_budget_seconds (all positive integers; budget <= 57*600)
  launch: {slot-id: {command: {argv, cwd, env}, validator: {argv, cwd, env},
      identity_files: {source/runtime/kernel/inputs/checkpoint/controls: [path]},
      oracle: path, outputs: [epoch-relative per-process audit paths]}}
Only {root}, {epoch}, {slot_id}, {method}, {state}, {rotation} are expanded.
argv[0] must be absolute; env is the ENTIRE environment. HHREF epoch/row/
method/state/rotation are injected and cannot be overridden. Runtime-specific
heap/GC flags, saved-state mappings, closure qualification and sandboxing are
explicit frozen command obligations, NOT inferred from an executable name.

Oracle: {rankings: {goal: [names]}, learned_snapshot: string|null,
         nb_captures: integer, independent_evidence: {retained-path: sha256}}.
Its rankings hash is identities.outputs; its byte hash is identities.semantics.
File-closure identities hash canonical sorted path->SHA256 JSON plus newline.
Resource/instrumentation identities hash the resource object/tool hash mapping.
The independent validator runs AFTER the measured child exits, with additional
HHREF_LOG, HHREF_ORACLE, HHREF_OUTPUTS (JSON path->hash), HHREF_IDENTITIES,
HHREF_LOG_SHA256, HHREF_ORACLE_SHA256. It must independently validate the full
semantic exports, not merely replay timed selectors or echo a boolean. stdout
must be exactly {valid:true, epoch, slot_id, log_sha256, oracle_sha256,
identities, outputs}. Its source/runtime MUST be in the frozen source/runtime
closures. Qualification of that independent implementation is a preflight
obligation; this controller additionally checks every ranking and exact snapshot.

Reference entry is HHREF, but Reference.emit uses REFRESH, unlike candidate's
HHREF. Noise is retained verbatim. Receipt clocks are captured when a complete
newline is read, never process-exit or the first bytes of an incomplete result.
Parent = launch->flushed-public-first + saved bootstrap. Postload = launch->
entry + setup + saved bootstrap + import-hook + post-import elapsed. Ordinary
imports are included in parent, hook work in both; restore/rank are subintervals,
not added again. Decimal clock equality tolerance is frozen at 1 microsecond
plus 1e-9 relative for rounded SML printers. No GC subtraction or batch division.

.started is immutable; .log and .resources are directly fsynced retained files.
.json exists before launch and is finalized once by its original owner; .done
seals its hash. Started without a verified .done is permanently interrupted.
Failures are sealed raw rows too, never filtered/replaced. Normalized exports
retain attempted failed rows as status=invalid, without unverified assertions.
Completed restart
rehashes inputs, tools, outputs and every receipt and launches zero children.
Local retained storage is not an off-host backup. No native work is authorized
merely by the existence of this implementation or a prepared manifest.
"""

import argparse
import copy
from decimal import Decimal, ROUND_HALF_EVEN, localcontext
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import selectors
import shutil
import signal
import subprocess
import sys
import time

import checker

VERSION = 'task18-controller-v2'
HERE = Path(__file__).resolve().parent
BINDINGS = {'source', 'runtime', 'kernel', 'inputs', 'checkpoint', 'controls'}
TOOLS = ('controller.py', 'checker.py', 'candidate.sml.in', 'reference.sml.in',
         'screen.py', 'validator.py', 'semantics.py', 'screen.sh.in')
METHOD = {'kNN': 'knn', 'MePo': 'mepo', 'NB': 'nb', 'MeSh': 'mesh'}
require = checker.require


def encode(value):
    return (json.dumps(value, sort_keys=True, separators=(',', ':'),
                       ensure_ascii=True) + '\n').encode()


def digest(data):
    return hashlib.sha256(data).hexdigest()


def sha(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(chunk)
    return h.hexdigest()


def json_bytes(data):
    return json.loads(data, parse_float=Decimal,
                      parse_constant=lambda x: require(False, 'nonfinite'),
                      object_pairs_hook=checker._unique_object)


def load(path):
    return json_bytes(Path(path).read_bytes())


def sync_dir(path):
    fd = os.open(path, os.O_RDONLY | os.O_DIRECTORY)
    try:
        os.fsync(fd)
    finally:
        os.close(fd)


def put(path, value, replace=False):
    data = encode(value)
    if replace:
        temp = path.with_name(path.name + '.new')
        with temp.open('xb') as stream:
            stream.write(data)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temp, path)
    else:
        with path.open('xb') as stream:
            stream.write(data)
            stream.flush()
            os.fsync(stream.fileno())
    sync_dir(path.parent)


def append(stream, value):
    stream.write(encode(value))
    stream.flush()
    os.fsync(stream.fileno())


def relative(name):
    p = Path(name)
    require(isinstance(name, str) and name and not p.is_absolute() and
            '..' not in p.parts and str(p) == name, 'unsafe retained path')
    return name


def inside(root, name):
    path = root / relative(name)
    require(path.resolve().is_relative_to(root.resolve()),
            'path escaped epoch')
    return path


def positive_int(value):
    require(type(value) is int and value > 0, 'positive integer required')
    return value


def command(spec, values):
    require(set(spec) == {'argv', 'cwd', 'env'}, 'wrong command fields')
    require(isinstance(spec['argv'], list) and spec['argv'] and
            all(isinstance(s, str) and s for s in spec['argv']), 'wrong argv')
    require(isinstance(spec['env'], dict) and
            all(isinstance(k, str) and k and '=' not in k and
                isinstance(v, str) for k, v in spec['env'].items()),
            'wrong env')

    def expand(s):
        for key, value in values.items():
            s = s.replace('{' + key + '}', str(value))
        require(not re.search(r'\{[a-z_]+\}', s) and '\0' not in s,
                'unknown command placeholder/NUL')
        return s

    result = dict(argv=[expand(s) for s in spec['argv']],
                  cwd=expand(spec['cwd']),
                  env={k: expand(v) for k, v in spec['env'].items()})
    require(Path(result['argv'][0]).is_absolute(),
            'executable must be absolute')
    require(Path(result['cwd']).is_absolute(), 'cwd must be absolute')
    require(Path(result['cwd']).resolve().is_relative_to(Path(values['root'])),
            'cwd outside epoch')
    for key in ('epoch', 'slot_id', 'method', 'state', 'rotation'):
        name = 'HHREF_' + ('ROW' if key == 'slot_id' else key.upper())
        value = str(values[key])
        require(name not in result['env'] or result['env'][name] == value,
                'conflicting controlled environment: ' + name)
        result['env'][name] = value
    return result


def oracle_check(root, path, goals, files):
    require(path in files, 'oracle not retained')
    oracle = load(inside(root, path))
    require(set(oracle) == {'rankings', 'learned_snapshot', 'nb_captures',
                            'independent_evidence'}, 'wrong oracle fields')
    rankings = oracle['rankings']
    require(isinstance(rankings, dict) and set(rankings) == set(goals),
            'oracle goal mismatch')
    for ranking in rankings.values():
        # Public MePo may legitimately select no premises for a goal.
        require(isinstance(ranking, list) and
                all(isinstance(s, str) and s for s in ranking) and
                len(set(ranking)) == len(ranking), 'invalid oracle ranking')
    require(oracle['learned_snapshot'] is None or
            isinstance(oracle['learned_snapshot'], str), 'invalid snapshot')
    require(type(oracle['nb_captures']) is int and oracle['nb_captures'] >= 0,
            'invalid capture oracle')
    evidence = oracle['independent_evidence']
    require(isinstance(evidence, dict) and evidence, 'no independent evidence')
    require(all(p in files and isinstance(h, str) and
                checker.SHA256.fullmatch(h) and files[p] == h
                for p, h in evidence.items()),
            'independent evidence not frozen')
    return oracle


def retain_asset(source, target, identity, immutable=None):
    """Copy live inputs; link only checked, same-mode immutable retained bytes.

    Never chmod/write a linked inode. The sandbox mounts these assets read-only.
    Linking is local retention, not an independent backup.
    """
    source, target = Path(source), Path(target)
    require(sha(source) == identity, 'asset source drift')
    if immutable is not None:
        immutable = Path(immutable)
        require('.agent-files' in immutable.resolve().parts and
                immutable.is_file() and not immutable.is_symlink() and
                sha(immutable) == identity and
                immutable.stat().st_mode == source.stat().st_mode,
                'immutable asset bytes/mode drift')
        require(immutable.stat().st_dev == target.parent.stat().st_dev,
                'immutable asset on different device')
        os.link(immutable, target)
    else:
        with source.open('rb') as src, target.open('xb') as dst:
            shutil.copyfileobj(src, dst)
            dst.flush()
            os.fsync(dst.fileno())
        shutil.copymode(source, target)
    require(sha(target) == identity, 'retained asset mismatch')


def prepare(config_path, destination):
    config_path = Path(config_path).resolve()
    config = load(config_path)
    require(set(config) == {'manifest', 'files', 'policy', 'launch'},
            'wrong config fields')
    root = Path(destination).resolve()
    root.mkdir(parents=True, exist_ok=False)
    (root / 'rows').mkdir()
    (root / 'tools').mkdir()
    files = {}
    # Only a sealed materializer output may supply immutable link donors.
    receipt_path = config_path.parent / 'preflight.json'
    receipt = load(receipt_path) if receipt_path.is_file() else None
    if receipt is not None:
        require(receipt['config_sha256'] == sha(config_path) and
                receipt['files'] == {n: x['sha256'] for n, x in
                                     config['files'].items()},
                'materializer receipt drift')
    for name, item in config['files'].items():
        relative(name)
        require(len(Path(name).parts) > 1 and
                name.split('/')[0] not in {'rows', 'tools', 'work'},
                'reserved retained path')
        require(set(item) == {'source', 'sha256'}, 'wrong file specification')
        source = (config_path.parent / item['source']).resolve()
        require(sha(source) == item['sha256'], 'input hash mismatch: ' + name)
        target = inside(root, name)
        target.parent.mkdir(parents=True, exist_ok=True)
        immutable = None
        if receipt is not None:
            require(source == inside(config_path.parent, name).resolve(),
                    'material source outside sealed material root')
            immutable = source
        retain_asset(source, target, item['sha256'], immutable)
        files[name] = item['sha256']
    for name in TOOLS:
        target = root / 'tools' / name
        with (HERE / name).open('rb') as src, target.open('xb') as dst:
            shutil.copyfileobj(src, dst)
            dst.flush()
            os.fsync(dst.fileno())
        files['tools/' + name] = sha(target)
        implementation = 'implementation/' + name
        if implementation in files:
            require(files[implementation] == files['tools/' + name],
                    'materialized implementation differs: ' + name)
    manifest = copy.deepcopy(config['manifest'])
    require('slots' not in manifest, 'slots are generated, not shared')
    manifest['slots'] = []
    policy = config['policy']
    require(set(policy) == {'min_free_disk_bytes',
                            'min_available_memory_bytes', 'max_rss_kib',
                            'hard_budget_seconds'}, 'wrong policy')
    for value in policy.values():
        positive_int(value)
    require(policy['hard_budget_seconds'] <= 57 * 600,
            'excessive serial budget')
    require(policy['max_rss_kib'] >= 4096 * 1024, 'RSS limit below heap limit')
    expected = ['slot-%02d' % i for i in range(57)]
    require(set(config['launch']) == set(expected),
            'exact 57 launch slots needed')
    launches, output_paths = {}, set()
    for name, descriptor in zip(expected, checker.schedule()):
        launch = config['launch'][name]
        require(set(launch) == {'command', 'validator', 'identity_files',
                                'oracle', 'outputs'}, 'wrong launch fields')
        bindings = launch['identity_files']
        require(set(bindings) == BINDINGS, 'missing identity closure')
        ids = {}
        for key, paths in bindings.items():
            require(isinstance(paths, list) and paths and
                    len(set(paths)) == len(paths) and
                    all(p in files for p in paths),
                    'unfrozen identity closure')
            ids[key] = digest(encode({p: files[p] for p in paths}))
        oracle = oracle_check(root, launch['oracle'], manifest['goals'], files)
        ids.update(outputs=digest(encode(oracle['rankings'])),
                   semantics=files[launch['oracle']],
                   resources=digest(encode(manifest['resources'])),
                   instrumentation=digest(encode(
                       {n: files['tools/' + n] for n in TOOLS})))
        slot = dict(descriptor, slot_id=name, identities=ids)
        manifest['slots'].append(slot)
        values = dict(root=str(root), epoch=manifest['epoch'], slot_id=name,
                      method=METHOD[slot['method']], state=slot['state'],
                      rotation=slot['rotation'])
        frozen = dict(launch)
        for key in ('command', 'validator'):
            frozen[key] = command(launch[key], values)
            require(Path(frozen[key]['cwd']).is_dir(), 'missing command cwd')
            # Every directly executed program is pinned, including Python or
            # /usr/bin/env. Transitive loader/runtime closure is explicit above.
            executable = Path(frozen[key]['argv'][0])
            frozen[key]['executable_sha256'] = sha(executable)
        require(isinstance(launch['outputs'], list), 'outputs must be a list')
        for path in launch['outputs']:
            relative(path)
            require(path.startswith('work/') and path not in files and
                    path not in output_paths and
                    not inside(root, path).exists(),
                    'output aliases input/another slot/reserved path')
            inside(root, path).parent.mkdir(parents=True, exist_ok=True)
            output_paths.add(path)
        launches[name] = frozen
    checker._manifest(manifest)
    put(root / 'checker-manifest.json', manifest)
    files['checker-manifest.json'] = sha(root / 'checker-manifest.json')
    put(root / 'config.json', config)
    files['config.json'] = sha(root / 'config.json')
    frozen = dict(version=VERSION, manifest=manifest, files=files,
                  launch=launches, policy=policy, root=str(root))
    put(root / 'manifest.json', frozen)
    put(root / 'frozen.json', {'sha256': sha(root / 'manifest.json')})
    sync_dir(root)
    return frozen


def verify_frozen(root):
    require(sha(root / 'manifest.json') ==
            load(root / 'frozen.json')['sha256'],
            'manifest changed')
    frozen = load(root / 'manifest.json')
    require(frozen['version'] == VERSION and frozen['root'] == str(root),
            'wrong version/root; reprepare commands after relocation')
    checker._manifest(frozen['manifest'])
    for name, expected in frozen['files'].items():
        require(sha(inside(root, name)) == expected,
                'frozen file drift: ' + name)
    for tool in TOOLS:
        require(sha(HERE / tool) == frozen['files']['tools/' + tool],
                'executing tool differs from frozen tool: ' + tool)
    # The screen materializer pins host loaders, libraries and Python files.
    # Their retained copies alone would not bind the actually executed bytes.
    if 'controls/external.json' in frozen['files']:
        for path, expected in load(root / 'controls/external.json').items():
            require(Path(path).is_absolute() and sha(path) == expected,
                    'external runtime drift: ' + path)
    for launch in frozen['launch'].values():
        for key in ('command', 'validator'):
            spec = launch[key]
            require(sha(spec['argv'][0]) == spec['executable_sha256'],
                    'executable drift')
    return frozen


def available_memory():
    with open('/proc/meminfo') as stream:
        for line in stream:
            if line.startswith('MemAvailable:'):
                return int(line.split()[1]) * 1024
    raise checker.InvalidEvidence('MemAvailable unavailable')


def preflight(root, policy):
    result = dict(free_disk_bytes=shutil.disk_usage(root).free,
                  available_memory_bytes=available_memory())
    require(result['free_disk_bytes'] >= policy['min_free_disk_bytes'],
            'insufficient retained disk headroom')
    require(result['available_memory_bytes'] >=
            policy['min_available_memory_bytes'],
            'insufficient memory headroom')
    return result


def execute(spec, log_path, resource_path, timeout=600, extra_env=None):
    """One process group; durable bytes and newline receipt offsets; wait4 RSS.

    A partial line never becomes an event. Resource transcript retains clocks
    even if JSON parsing, semantic validation or the parent subsequently fails.
    """
    env = dict(spec['env'])
    env.update(extra_env or {})
    result = dict(returncode=None, timed_out=False, interrupted=False,
                  oom=False, events=[])
    require(not log_path.exists() or log_path.stat().st_size == 0,
            'log already contains bytes; never retry')
    require(not resource_path.exists() or resource_path.stat().st_size == 0,
            'resource receipt already contains bytes; never retry')
    with log_path.open('ab') as log, resource_path.open('ab') as resources:
        append(resources, {'event': 'before-launch', 'env': env,
                           'argv': spec['argv'], 'cwd': spec['cwd']})
        start = time.monotonic_ns()
        result['started_ns'] = start
        append(resources, {'event': 'launch', 'ns': start})
        process = None
        old_term = signal.getsignal(signal.SIGTERM)
        old_int = signal.getsignal(signal.SIGINT)

        def terminate(signum, frame):
            # Never raise between os.read and durable write: that would discard
            # bytes already removed from the pipe. Stop at the next safe point.
            result['interrupted'] = True
            result['signal'] = signum

        signal.signal(signal.SIGTERM, terminate)
        signal.signal(signal.SIGINT, terminate)
        try:
            process = subprocess.Popen(spec['argv'], cwd=spec['cwd'], env=env,
                                       stdout=subprocess.PIPE,
                                       stderr=subprocess.STDOUT,
                                       start_new_session=True)
            append(resources, {'event': 'pid', 'pid': process.pid})
            fd = process.stdout.fileno()
            os.set_blocking(fd, False)
            offset, eof, usage = 0, False, None
            status = None
            with selectors.DefaultSelector() as selector:
                selector.register(fd, selectors.EVENT_READ)
                while status is None or not eof:
                    if result['interrupted']:
                        raise InterruptedError('controller stop signal')
                    overdue = time.monotonic_ns() - start - timeout * 10**9
                    if overdue >= 0:
                        result['timed_out'] = True
                        if overdue > 500_000_000:
                            raise TimeoutError('process group pipes still open')
                        try:
                            os.killpg(process.pid, signal.SIGKILL)
                        except ProcessLookupError:
                            pass
                    for key, _ in selector.select(0.02):
                        chunk = os.read(key.fd, 65536)
                        received = time.monotonic_ns()
                        if not chunk:
                            eof = True
                            selector.unregister(fd)
                            continue
                        log.write(chunk)
                        log.flush()
                        os.fsync(log.fileno())
                        append(resources, dict(event='bytes', ns=received,
                                               offset=offset, length=len(chunk)))
                        offset += len(chunk)
                        # Receipt offsets need only newline positions, not a
                        # growing copy of an unfinished 250 MB snapshot line.
                        # Chunk-local offsets also cover split/partial lines.
                        for newline in re.finditer(b'\n', chunk):
                            result['events'].append(dict(
                                end=offset - len(chunk) + newline.end(),
                                ns=received))
                    if status is None:
                        pid, waitstatus, usage = os.wait4(
                            process.pid, os.WNOHANG)
                        if pid:
                            status = os.waitstatus_to_exitcode(waitstatus)
                            process.returncode = status
                result.update(returncode=status,
                              max_rss_kib=int(usage.ru_maxrss),
                              user_seconds=str(usage.ru_utime),
                              system_seconds=str(usage.ru_stime))
                result['oom'] = (status == -signal.SIGKILL and
                                 not result['timed_out'])
        except BaseException as error:
            result['error'] = type(error).__name__ + ': ' + str(error)
            result['interrupted'] = True
            if process is not None:
                try:
                    os.killpg(process.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
                if process.returncode is None:
                    _, status, usage = os.wait4(process.pid, 0)
                    process.returncode = os.waitstatus_to_exitcode(status)
                result['returncode'] = process.returncode
        finally:
            signal.signal(signal.SIGTERM, old_term)
            signal.signal(signal.SIGINT, old_int)
            if process is not None and process.stdout is not None:
                # On interruption retain unread pipe bytes too. No interrupted
                # row is normalized, so no completion clock is invented here.
                if result['interrupted']:
                    os.set_blocking(process.stdout.fileno(), False)
                    while True:
                        try:
                            chunk = os.read(process.stdout.fileno(), 65536)
                        except BlockingIOError:
                            break
                        if not chunk:
                            break
                        log.write(chunk)
                        log.flush()
                        os.fsync(log.fileno())
                        append(resources, dict(event='interrupted-bytes',
                                               length=len(chunk),
                                               ns=time.monotonic_ns()))
                process.stdout.close()
            result['finished_ns'] = time.monotonic_ns()
            append(resources, dict(event='exit', **result))
    return result


def dec(value, positive=False):
    require(not isinstance(value, bool) and
            isinstance(value, (int, str, Decimal)),
            'invalid clock type')
    d = Decimal(str(value))
    require(d.is_finite() and (d > 0 if positive else d >= 0), 'invalid clock')
    return d


def close(left, right):
    require(abs(left - right) <= Decimal('0.000001') +
            max(abs(left), abs(right)) * Decimal('0.000000001'),
            'clock component sum mismatch')


def ns_seconds(ns):
    return Decimal(ns) / Decimal(10**9)


def parse_events(data, receipt, role):
    lines = data.splitlines(keepends=True)
    require(not lines or lines[-1].endswith(b'\n'), 'truncated final log line')
    ends = receipt['events']
    require(len(lines) == len(ends), 'line receipt count mismatch')
    events, offset, previous = [], 0, receipt['started_ns']
    for line, stamp in zip(lines, ends):
        offset += len(line)
        require(type(stamp['end']) is int and
                type(stamp['ns']) is int and previous <= stamp['ns'] <=
                receipt['finished_ns'] and stamp['end'] == offset,
                'receipt offset/clock mismatch')
        previous = stamp['ns']
        text = line.decode('utf-8', errors='strict').rstrip('\n')
        if text.startswith(('HHREF', 'REFRESH')):
            prefix, body = text.split(' ', 1)
            event = json_bytes(body)
            require(isinstance(event, dict), 'event must be object')
            entry = event.get('event') == role + '-entered'
            require(prefix == ('HHREF' if entry or role == 'candidate'
                               else 'REFRESH'), 'wrong event prefix')
            events.append((event, stamp['ns']))
    return events


def normalized(root, frozen, raw):
    """Normalize only independently validated raw rows, with Decimal50 clocks."""
    with localcontext() as context:
        context.prec = 50
        context.rounding = ROUND_HALF_EVEN
        return _normalized(root, frozen, raw)


def _normalized(root, frozen, raw):
    manifest = frozen['manifest']
    slot = next(s for s in manifest['slots'] if s['slot_id'] == raw['slot_id'])
    launch = frozen['launch'][slot['slot_id']]
    require(raw['epoch'] == manifest['epoch'], 'raw epoch mismatch')
    require(raw['status'] == 'complete', 'failed/incomplete raw process')
    receipt = raw['process']
    for key in ('started_ns', 'finished_ns', 'max_rss_kib', 'returncode'):
        require(type(receipt[key]) is int, 'noninteger process resource/clock')
    require(receipt['started_ns'] >= 0 and receipt['max_rss_kib'] > 0,
            'invalid process resource/clock')
    require(receipt['returncode'] == 0 and all(receipt[k] is False for k in
            ('timed_out', 'interrupted', 'oom')), 'failed process')
    require(0 < receipt['finished_ns'] - receipt['started_ns'] <= 600 * 10**9,
            'process exceeded 600s')
    require(receipt['max_rss_kib'] <= frozen['policy']['max_rss_kib'],
            'RSS limit exceeded')
    oracle = oracle_check(root, launch['oracle'], manifest['goals'],
                          frozen['files'])
    require(set(raw['outputs']) == set(launch['outputs']),
            'missing/extra semantic export')
    for name, expected_hash in raw['outputs'].items():
        require(sha(inside(root, name)) == expected_hash,
                'semantic export changed after validation')
    validator = raw['validator_process']
    require(type(validator['returncode']) is int and
            validator['returncode'] == 0 and
            all(validator[k] is False for k in
                ('timed_out', 'interrupted', 'oom')) and
            0 < validator['finished_ns'] - validator['started_ns'] <=
            600 * 10**9 and
            validator['max_rss_kib'] <= frozen['policy']['max_rss_kib'],
            'independent validator failed/resources invalid')
    require(receipt['finished_ns'] <= validator['started_ns'],
            'semantic validation overlaps measured child')
    validation = raw['validation']
    require(load(root / 'rows' / (slot['slot_id'] + '.validation.log')) ==
            validation, 'independent validation receipt changed')
    expected = dict(valid=True, epoch=manifest['epoch'],
                    slot_id=slot['slot_id'],
                    log_sha256=raw['hashes'][raw['slot_id'] + '.log'],
                    oracle_sha256=frozen['files'][launch['oracle']],
                    identities=slot['identities'], outputs=raw['outputs'])
    require(validation == expected and validation['valid'] is True,
            'independent semantic validation missing/mismatched')
    data = (root / 'rows' / (slot['slot_id'] + '.log')).read_bytes()
    events = parse_events(data, receipt, slot['role'])
    learned = slot['role'] == 'candidate' and slot['method'] in ('NB', 'MeSh')
    require(len(events) == 163 + int(learned), 'missing/extra protocol event')
    entry, entry_ns = events[0]
    require(entry == {'event': slot['role'] + '-entered'}, 'entry not first')
    common = dict(epoch=manifest['epoch'], row=slot['slot_id'],
                  method=METHOD[slot['method']], state=slot['state'],
                  rotation=slot['rotation'], n=128)
    for event, _ in events[1:]:
        require(all(type(event.get(k)) is type(v) and event[k] == v
                    for k, v in common.items()), 'raw identity/control drift')
    first, first_ns = events[1]
    rotation = slot['rotation']
    order = manifest['goals'][rotation:] + manifest['goals'][:rotation]
    require(first['event'] == 'public-first' and first['goal'] == order[0],
            'wrong first public call')
    require(first['ranking'] == oracle['rankings'][order[0]],
            'cold ranking drift')
    restore = 'loaded' if learned else ('none' if slot['role'] == 'reference'
                                       else 'skipped')
    require(first['load_result'] == restore, 'wrong public restore outcome')
    if slot['role'] == 'candidate':
        require(type(first['active_expected']) is int and
                first['active_expected'] == checker.PREFIXES[slot['state']],
                'wrong active prefix')
    setup, imports, bootstrap, hook, post, rank, charged = [
        dec(first[k + '_seconds'], k in ('post', 'rank', 'charged'))
        for k in ('setup', 'imports', 'bootstrap', 'hook', 'post', 'rank',
                  'driver_charged')]
    require(setup > 0 and imports > 0 and 0 < rank <= post and hook <= imports,
            'invalid clock nesting')
    require(type(first['hook_calls']) is int, 'invalid hook count')
    if slot['role'] == 'reference':
        require(bootstrap == hook == first['hook_calls'] == 0,
                'reference contains candidate bootstrap/hook')
    else:
        require(bootstrap > 0 and hook > 0 and first['hook_calls'] > 0,
                'missing bootstrap/hook')
        restore_seconds = dec(first['restore_seconds'])
        require(restore_seconds + rank <= post + Decimal('0.000001'),
                'restore/rank outside post clock')
    close(charged, setup + bootstrap + hook + post)
    # Receiving the flushed entry is an UPPER bound on its emission: parent
    # scheduling/pipe transport can delay reception after the setup timer starts.
    # Only launch is a lower bound on all driver work. Do not subtract receipt
    # delay from any charged boundary or use it as a latency allowance.
    require(setup + imports + post <=
            ns_seconds(first_ns - receipt['started_ns']) +
            Decimal('0.000001'), 'driver clocks exceed observed interval')
    parent = ns_seconds(first_ns - receipt['started_ns']) + bootstrap
    # Verify the printed subtotal, but charge the actual component addition;
    # its printer tolerance must never become a subtraction allowance.
    postload = (ns_seconds(entry_ns - receipt['started_ns']) +
                setup + bootstrap + hook + post)
    require(0 < postload <= parent <= ns_seconds(
                receipt['finished_ns'] - receipt['started_ns']),
            'charged cold boundaries inconsistent')
    warm = {goal: [] for goal in manifest['goals']}
    for index, (event, _) in enumerate(events[2:162]):
        goal, round_number = order[index % 8], index // 8
        require(event['event'] == 'warm' and type(event['round']) is int and
                event['round'] == round_number and event['goal'] == goal,
                'individual warm call order mismatch')
        require(event['ranking'] == oracle['rankings'][goal],
                'warm ranking drift')
        warm[goal].append(str(dec(event['seconds'], positive=True)))
    require(parent + sum((dec(s) for calls in warm.values() for s in calls),
                         Decimal(0)) <= ns_seconds(
                receipt['finished_ns'] - receipt['started_ns']),
            'individual charged calls exceed process interval')
    if learned:
        state = events[162][0]
        require(state['event'] == 'learned-state' and
                state['snapshot'] == oracle['learned_snapshot'] and
                oracle['learned_snapshot'] is not None,
                'exact learned state drift')
    else:
        require(oracle['learned_snapshot'] is None, 'ordinary learned state')
    complete = events[-1][0]
    require(complete['event'] == 'complete' and
            type(complete['warm_calls']) is int and
            complete['warm_calls'] == 160 and
            type(complete['cold_calls']) is int and
            complete['cold_calls'] == 1 and
            type(complete['nb_captures']) is int and
            complete['nb_captures'] == oracle['nb_captures'] and
            (learned or complete['nb_captures'] == 0),
            'bad completion diagnostics')
    return dict(copy.deepcopy(slot), epoch=manifest['epoch'],
                status='complete',
                returncode=0, started=True, interrupted=False, timed_out=False,
                oom=False, semantic_checks=True, resource_checks=True,
                restore='file' if learned else restore, active_prefix=(
                    checker.PREFIXES[slot['state']]
                    if slot['role'] == 'candidate'
                    else 0), first_goal=order[0], warm_goal_order=order,
                started_ns=receipt['started_ns'],
                finished_ns=receipt['finished_ns'],
                parent_seconds=str(parent), postload_seconds=str(postload),
                warm_seconds=warm)


def row_paths(root, name):
    return root / 'rows' / name


def read_row(root, name, frozen):
    path = row_paths(root, name + '.json')
    require(sha(path) == load(row_paths(root, name + '.done'))['sha256'],
            'raw row changed: ' + name)
    raw = load(path)
    require(raw['slot_id'] == name, 'raw row identity drift')
    required = {name + s for s in ('.started', '.log', '.resources')}
    allowed = required | {name + '.validation' + s for s in
                          ('.log', '.resources')}
    require(required <= set(raw['hashes']) <= allowed,
            'missing/unexpected raw receipt inventory')
    for filename, expected in raw['hashes'].items():
        require(sha(row_paths(root, filename)) == expected,
                'raw receipt drift: ' + filename)
    slot = next(s for s in frozen['manifest']['slots'] if s['slot_id'] == name)
    started = load(row_paths(root, name + '.started'))
    require(set(started) == {'slot', 'epoch', 'launch', 'monotonic_ns'} and
            started['slot'] == slot and
            started['epoch'] == frozen['manifest']['epoch'] and
            started['launch'] == frozen['launch'][name], 'start receipt drift')
    for key, suffix in (('process', ''), ('validator_process', '.validation')):
        if key not in raw:
            continue
        transcript = [json_bytes(line) for line in row_paths(
            root, name + suffix + '.resources').read_bytes().splitlines()]
        require(len(transcript) >= 3, 'missing resource transcript')
        spec = frozen['launch'][name]['validator' if suffix else 'command']
        require(transcript[0]['argv'] == spec['argv'] and
                transcript[0]['cwd'] == spec['cwd'] and
                all(transcript[0]['env'].get(k) == v for k, v in
                    spec['env'].items()), 'resource command/env drift')
        require(transcript[1] == dict(event='launch',
                                      ns=raw[key]['started_ns']),
                'resource launch clock drift')
        require(transcript[-1] == dict(event='exit', **raw[key]),
                'resource exit/receipt drift')
        require(started['monotonic_ns'] <= raw[key]['started_ns'],
                'launch precedes started receipt')
        size = sum(e['length'] for e in transcript
                   if e['event'] in ('bytes', 'interrupted-bytes'))
        require(size == row_paths(root, name + suffix + '.log').stat().st_size,
                'resource byte count drift')
    for inventory in ('outputs', 'observed_outputs'):
        for filename, expected in raw.get(inventory, {}).items():
            require(sha(inside(root, filename)) == expected,
                    'semantic output drift')
    return raw


def run_slot(root, frozen, slot, deadline_ns=None):
    name = slot['slot_id']
    launch = frozen['launch'][name]
    base = lambda suffix: row_paths(root, name + suffix)
    raw = dict(slot_id=name, epoch=frozen['manifest']['epoch'],
               status='started',
               hashes={}, outputs={})
    put(base('.started'), dict(slot=slot, epoch=raw['epoch'],
                              launch=launch, monotonic_ns=time.monotonic_ns()))
    put(base('.json'), raw)
    for suffix in ('.log', '.resources'):
        with base(suffix).open('xb') as stream:
            stream.flush()
            os.fsync(stream.fileno())
    sync_dir(root / 'rows')
    try:
        raw['preflight'] = preflight(root, frozen['policy'])
        def timeout():
            if deadline_ns is None:
                return 600
            remaining = (deadline_ns - time.monotonic_ns()) // 10**9
            require(remaining > 0, 'hard serial budget exhausted')
            return min(600, remaining)

        raw['process'] = execute(launch['command'], base('.log'),
                                 base('.resources'), timeout=timeout())
        p = raw['process']
        require(p['returncode'] == 0 and not any(p[k] for k in
                ('timed_out', 'interrupted', 'oom')),
                'child failed/interrupted')
        require(p['max_rss_kib'] <= frozen['policy']['max_rss_kib'],
                'RSS limit')
        # Check every frozen asset again before any independent validation.
        verify_frozen(root)
        raw['outputs'] = {path: sha(inside(root, path))
                          for path in launch['outputs']}
        raw['hashes'][name + '.log'] = sha(base('.log'))
        extra = dict(HHREF_LOG=str(base('.log')),
                     HHREF_ORACLE=str(inside(root, launch['oracle'])),
                     HHREF_OUTPUTS=encode(raw['outputs']).decode().strip(),
                     HHREF_IDENTITIES=(
                         encode(slot['identities']).decode().strip()),
                     HHREF_LOG_SHA256=sha(base('.log')),
                     HHREF_ORACLE_SHA256=frozen['files'][launch['oracle']])
        raw['validator_process'] = execute(launch['validator'],
            base('.validation.log'), base('.validation.resources'),
            extra_env=extra, timeout=timeout())
        v = raw['validator_process']
        require(v['returncode'] == 0 and not any(v[k] for k in
                ('timed_out', 'interrupted', 'oom')) and
                v['max_rss_kib'] <= frozen['policy']['max_rss_kib'],
                'semantic validator failed')
        raw['validation'] = load(base('.validation.log'))
        raw['status'] = 'complete'
        with localcontext() as context:
            context.prec = 50
            normalized(root, frozen, raw)
    except BaseException as error:
        raw.update(status='invalid',
                   error=type(error).__name__ + ': ' + str(error))
    finally:
        # Keep partial semantic exports even on child/validator failure. They
        # are evidence, never replacements for a validated output identity.
        raw['observed_outputs'] = {}
        for path in launch['outputs']:
            try:
                output = inside(root, path)
                if output.is_file():
                    raw['observed_outputs'][path] = sha(output)
            except (OSError, ValueError) as error:
                raw.update(status='invalid', error=str(error))
        # Even a pre-launch resource failure has all four retained row files.
        for suffix in ('.log', '.resources'):
            if not base(suffix).exists():
                with base(suffix).open('xb') as stream:
                    stream.flush()
                    os.fsync(stream.fileno())
        for suffix in ('.started', '.log', '.resources', '.validation.log',
                       '.validation.resources'):
            if base(suffix).exists():
                raw['hashes'][name + suffix] = sha(base(suffix))
        put(base('.json'), raw, replace=True)
        put(base('.done'), {'sha256': sha(base('.json'))})
    return raw


def audit_row_inventory(root, frozen):
    names = {s['slot_id'] for s in frozen['manifest']['slots']}
    suffixes = ('.started', '.json', '.json.new', '.log', '.resources',
                '.done', '.validation.log', '.validation.resources')
    allowed = {name + suffix for name in names for suffix in suffixes}
    for path in (root / 'rows').iterdir():
        require(path.is_file() and path.name in allowed,
                'unexpected raw receipt (never silently discard rows)')
        name = path.name.split('.', 1)[0]
        require(row_paths(root, name + '.started').exists(),
                'orphan receipt without start; never retry: ' + name)


def verify_complete(root):
    seal = load(root / 'complete.json')
    actual = {str(p.relative_to(root)) for p in (root / 'rows').iterdir()
              if p.is_file()} | {'analysis.json', 'execution.json'}
    require(set(seal['hashes']) == actual, 'completion inventory drift')
    for name, expected in seal['hashes'].items():
        require(sha(inside(root, name)) == expected,
                'completion drift: ' + name)


def failed_row(slot, epoch, raw, error):
    """Keep an attempted failed process in the checker input, without asserting
    any unverified clocks, resources or semantics. Never success-filter rows.
    """
    process = raw.get('process', {})
    return dict(copy.deepcopy(slot), epoch=epoch, status='invalid',
                returncode=process.get('returncode'), started=True,
                interrupted=process.get('interrupted', True),
                timed_out=process.get('timed_out', False),
                oom=process.get('oom', False), normalization_error=str(error))


def collect(root, frozen):
    if (root / 'complete.json').exists():
        verify_complete(root)
    audit_row_inventory(root, frozen)
    raws, rows, errors = [], [], []
    for slot in frozen['manifest']['slots']:
        name = slot['slot_id']
        if not row_paths(root, name + '.started').exists():
            errors.append('unstarted: ' + name)
            continue
        if not row_paths(root, name + '.done').exists():
            errors.append('interrupted started row (no retry): ' + name)
            # Preserve the first bytes; no replacement completion is invented.
            raw = load(row_paths(root, name + '.json'))
            raws.append(raw)
            rows.append(failed_row(slot, frozen['manifest']['epoch'], raw,
                                   'interrupted started row (no retry)'))
            continue
        raw = read_row(root, name, frozen)
        raws.append(raw)
        try:
            with localcontext() as context:
                context.prec = 50
                rows.append(normalized(root, frozen, raw))
        except (ValueError, KeyError, TypeError, ArithmeticError) as error:
            rows.append(failed_row(slot, frozen['manifest']['epoch'],
                                   raw, error))
            errors.append(name + ': ' + str(error))
    report = checker.check(frozen['manifest'], rows)
    if (root / 'complete.json').exists():
        finished = load(root / 'complete.json')['finished_ns']
        if finished > load(root / 'execution.json')['deadline_ns']:
            errors.append('hard serial deadline exceeded')
    if errors:
        report.update(status='INVALID', valid=False)
        report['errors'] = errors + report['errors']
    return dict(manifest=frozen['manifest'], raw_rows=raws, rows=rows,
                report=report)


def run(root):
    root = Path(root).resolve()
    # The persistent lock inode is never replaced; interrupted locks auto-release.
    with (root / '.lock').open('a+b') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        frozen = verify_frozen(root)
        audit_row_inventory(root, frozen)
        if (root / 'complete.json').exists():
            return collect(root, frozen)  # zero children, including validators
        # Audit ALL prior starts before writing even execution metadata or
        # launching a later slot. A hole/interruption permanently invalidates it.
        existing = set()
        for slot in frozen['manifest']['slots']:
            name = slot['slot_id']
            if not row_paths(root, name + '.started').exists():
                continue
            require(row_paths(root, name + '.done').exists(),
                    'interrupted started row; never retry: ' + name)
            raw = read_row(root, name, frozen)
            require(raw['status'] == 'complete', 'failed row; never retry')
            with localcontext() as context:
                context.prec = 50
                normalized(root, frozen, raw)
            existing.add(name)
        require(existing == {s['slot_id'] for s in
                             frozen['manifest']['slots'][:len(existing)]},
                'hole in started process schedule')
        require(not existing or (root / 'execution.json').exists(),
                'missing epoch execution receipt')
        boot_id = Path('/proc/sys/kernel/random/boot_id').read_text().strip()
        if not (root / 'execution.json').exists():
            put(root / 'execution.json', dict(boot_id=boot_id,
                deadline_ns=time.monotonic_ns() +
                frozen['policy']['hard_budget_seconds'] * 10**9))
        execution = load(root / 'execution.json')
        require(execution['boot_id'] == boot_id,
                'monotonic clock epoch changed')
        for slot in frozen['manifest']['slots']:
            name = slot['slot_id']
            if name in existing:
                continue
            remaining = execution['deadline_ns'] - time.monotonic_ns()
            require(remaining >= 10**9, 'hard serial budget exhausted')
            raw = run_slot(root, frozen, slot, execution['deadline_ns'])
            if raw['status'] != 'complete':
                break
        result = collect(root, frozen)
        finished_ns = time.monotonic_ns()
        if finished_ns > execution['deadline_ns']:
            result['report'].update(status='INVALID', valid=False)
            result['report']['errors'].append('hard serial deadline exceeded')
        put(root / 'analysis.json', result)
        hashes = {str(p.relative_to(root)): sha(p) for p in
                  (root / 'rows').iterdir() if p.is_file()}
        hashes['analysis.json'] = sha(root / 'analysis.json')
        hashes['execution.json'] = sha(root / 'execution.json')
        put(root / 'complete.json', dict(
            status=result['report']['status'], finished_ns=finished_ns,
            hashes=hashes))
        return result


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='action', required=True)
    prep = sub.add_parser('prepare')
    prep.add_argument('config')
    prep.add_argument('epoch')
    for action in ('run', 'verify', 'normalize'):
        action_parser = sub.add_parser(action)
        action_parser.add_argument('epoch')
        if action == 'normalize':
            action_parser.add_argument('--output',
                help='exclusive epoch-relative normalized rows JSON output')
    args = parser.parse_args(argv)
    try:
        require('.agent-files' in Path(args.epoch).resolve().parts,
                'CLI epochs must be retained under .agent-files')
        if args.action == 'prepare':
            prepare(args.config, args.epoch)
            print('PREPARED; no native work authorized or launched')
            return 0
        root = Path(args.epoch).resolve()
        result = (run(root) if args.action == 'run'
                  else collect(root, verify_frozen(root)))
        if args.action == 'normalize':
            if args.output:
                put(inside(root, args.output), result['rows'])
            else:
                print(json.dumps(result, sort_keys=True))
        else:
            print(json.dumps(result['report'], sort_keys=True))
        return {'PASS': 0, 'FAIL': 1, 'INVALID': 2}[result['report']['status']]
    except (OSError, ValueError, KeyError, TypeError,
            ArithmeticError) as error:
        print(json.dumps(dict(status='INVALID', errors=[str(error)])))
        return 2


if __name__ == '__main__':
    sys.exit(main())
