"""Synthetic only; deliberately NOT run during the active final cohort.

After terminality (and serialized with all bulk/native work):
  cd .agent-files/tasks/evidence/TASK_24/ram-v8
  python3 -B -m unittest test_audit_final

No original controller/checker/validator imports or old/current cohort reads.
Fixtures below implement the published source interface independently.
"""

import copy
from contextlib import redirect_stdout
from decimal import Decimal, localcontext, ROUND_DOWN
import gzip
import hashlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock
import zlib

import audit_final as a


def pin(text):
    return hashlib.sha256(text.encode()).hexdigest()


def fixture():
    goals = ['goal-%d' % n for n in range(8)]
    slots, rows = [], []
    for index, descriptor in enumerate(a.schedule()):
        state, method, role = (descriptor[k] for k in ('state', 'method', 'role'))
        identities = {key: pin(key) for key in a.IDENTITIES}
        identities.update(source=pin(role + '-source'),
                          runtime=pin(role + '-runtime'),
                          checkpoint=pin('checkpoint-' + state),
                          controls=pin(role + method + state),
                          outputs=pin('outputs-' + method),
                          semantics=pin(role + method + state + '-semantics'))
        slot = dict(descriptor, slot_id='slot-%03d' % index,
                    identities=identities)
        slots.append(slot)
        order = goals[descriptor['rotation']:] + goals[:descriptor['rotation']]
        learned = role == 'candidate' and method in ('NB', 'MaSh', 'MeSh')
        rows.append(dict(copy.deepcopy(slot), epoch='synthetic-only',
            status='complete', returncode=0, started=True, interrupted=False,
            timed_out=False, oom=False, semantic_checks=True, resource_checks=True,
            restore='file' if learned else 'none' if role == 'reference' else
            'skipped', active_prefix=a.PREFIX[state] if role == 'candidate'
            else 0, first_goal=order[0], warm_goal_order=order,
            started_ns=index * 100 * 10**9,
            finished_ns=(index * 100 + 80) * 10**9,
            parent_seconds='10', postload_seconds='5',
            warm_seconds={g: ['0.1'] * 20 for g in goals}))
    manifest = dict(schema_version=a.SCHEMA, epoch='synthetic-only',
        reference_revision=a.REFERENCE, candidate_revision='a' * 40,
        goals=goals, workload=dict(theories=279, n=128, admitted_rows=27587,
            raw_bindings=29376, reference_context=[], state_prefixes=a.PREFIX),
        resources=dict(minheap_mib=128, maxheap_mib=4096, gcthreads=1,
            trial_timeout_seconds=600), slots=slots)
    return manifest, rows


class ArithmeticTests(unittest.TestCase):
    def test_even_median_and_integer_nearest_rank(self):
        self.assertEqual(a.summarize(['4', '1', '3', '2']),
                         dict(n=4, median=Decimal('2.5'), p95=Decimal('4')))
        for count, rank in ((3, 3), (8, 8), (20, 19), (24, 23),
                            (160, 152), (480, 456)):
            result = a.summarize(range(1, count + 1))
            self.assertEqual(result['p95'], Decimal(rank))

    def test_threshold_inclusive_no_ratio_allowance(self):
        exact = a.comparisons(['1'] * 24, ['1.10'] * 24)
        above = a.comparisons(['1'] * 24,
                              ['1.1000000000000000000000000000000000000001'] * 24)
        self.assertTrue(all(d['pass'] for d in exact.values()))
        self.assertFalse(any(d['pass'] for d in above.values()))
        self.assertTrue(a.comparisons(['100'], ['105'], '1.05')['median']['pass'])
        self.assertFalse(a.comparisons(['100'], ['105.00001'],
                                       '1.05')['median']['pass'])

    def test_precision_is_local_50_half_even(self):
        # Sum is an exact halfway case at precision 50: the even digit wins.
        low = '1.' + '0' * 48 + '2'
        high = '1.' + '0' * 48 + '3'
        with localcontext() as context:
            context.prec = 7
            context.rounding = ROUND_DOWN
            value = a.summarize([low, high])['median']
            self.assertEqual(context.prec, 7)
            self.assertEqual(context.rounding, ROUND_DOWN)
        self.assertEqual(value, Decimal(low))

    def test_malformed_clocks_and_duplicate_json(self):
        for value in (True, False, 0, '-1', 'NaN', 'Infinity', None, 1.2):
            with self.subTest(value=value), self.assertRaises((ValueError,
                                                              ArithmeticError)):
                a.summarize([value])
        for text in (b'{"x":1,"x":2}', b'{"x":NaN}', b'[01]',
                     b'{"x":"\\uD800"}', b'{"x":"bad\nstring"}'):
            with self.subTest(text=text), self.assertRaises(ValueError):
                a.Reader(io.BytesIO(text)).value()
        with self.assertRaises(ValueError):
            a.equal(True, 1, 'strict bool')


class MatrixTests(unittest.TestCase):
    def test_schedule_and_full_1040_76(self):
        manifest, rows = fixture()
        schedule = a.schedule()
        self.assertEqual(len(schedule), 360)
        refs = [(i, s) for i, s in enumerate(schedule) if s['role'] == 'reference']
        self.assertEqual([i for i, _ in refs],
                         list(range(8)) + list(range(176, 184)) +
                         list(range(352, 360)))
        for block in range(3):
            self.assertEqual([s['rotation'] for _, s in refs if
                              s['block'] == block], list(range(8)))
        first = [(r['method'], r['state']) for r in schedule[8:22]]
        reverse = [(r['method'], r['state']) for r in schedule[184:198]]
        self.assertEqual(reverse, first[::-1])
        arms = set(first)
        self.assertEqual(len(arms), 14)
        for method, state in arms:
            arm = [r for r in rows if r['role'] == 'candidate' and
                   r['method'] == method and r['state'] == state]
            self.assertEqual(len(arm), 24)
            self.assertEqual([r['rotation'] for r in arm], list(range(8)) * 3)
        report = a.derive_report(manifest, rows)
        self.assertEqual(report['status'], 'PASS')
        self.assertEqual(len(report['latency']), 1040)
        self.assertEqual(len(report['reference_stability']), 76)
        cold = [d for d in report['latency'] if d['boundary'] != 'warm']
        warm = [d for d in report['latency'] if d['boundary'] == 'warm']
        self.assertEqual((len(cold), len(warm)), (720, 320))
        self.assertEqual(len({(d['method'], d['state']) for d in cold}), 20)
        for decision in report['latency']:
            expected = 480 if decision['boundary'] == 'warm' else (
                3 if decision['scope'] == 'first_goal' else 24)
            self.assertEqual(decision['reference_n'], expected)
            self.assertEqual(decision['candidate_n'], expected)
            self.assertEqual(Decimal(decision['ratio']), 1)
            self.assertEqual(decision['ceiling'], '1.10')
            self.assertIs(decision['pass'], True)
        for decision in report['reference_stability']:
            self.assertEqual(decision['reference_n'], 1)
            self.assertEqual(decision['candidate_n'], 1)
            self.assertIs(decision['pass'], True)

    def test_warm_failure_is_not_cold_failure(self):
        manifest, rows = fixture()
        for row in rows:
            if row['role'] == 'candidate' and row['method'] == 'NB' and \
                    row['state'] == 'M':
                row['warm_seconds']['goal-3'] = ['0.2'] * 20
        report = a.derive_report(manifest, rows)
        self.assertEqual(report['status'], 'FAIL')
        bad = [d for d in report['latency'] if not d['pass']]
        self.assertEqual(len(bad), 2)
        self.assertTrue(all(d['boundary'] == 'warm' and d['goal'] == 'goal-3'
                            for d in bad))
        self.assertTrue(all(d['pass'] for d in report['latency'] if
                            d['boundary'] != 'warm'))

    def test_all_reference_pairs_and_invalid_preserved(self):
        manifest, rows = fixture()
        for row in rows:
            if row['role'] == 'reference' and row['block'] == 2:
                row['parent_seconds'] = '10.6'
                row['postload_seconds'] = '5.3'
                row['warm_seconds'] = {g: ['0.106'] * 20
                                       for g in manifest['goals']}
        report = a.derive_report(manifest, rows)
        self.assertEqual(report['status'], 'INVALID')
        self.assertFalse(report['valid'])
        self.assertTrue(report['candidate_pass'])
        self.assertEqual(report['errors'], ['unstable reference cohort'])
        bad = [d for d in report['reference_stability'] if not d['pass']]
        self.assertEqual(len(bad), 20)
        self.assertEqual({tuple(d['blocks']) for d in bad}, {(0, 2), (1, 2)})
        self.assertTrue(all(d['statistic'] == 'median' for d in bad))

    def test_no_pooling_filtering_or_schedule_repairs(self):
        for kind in ('epoch', 'missing', 'order', 'bool', 'warm', 'failure',
                     'sharing', 'overlap'):
            with self.subTest(kind=kind), self.assertRaises(ValueError):
                manifest, rows = fixture()
                if kind == 'epoch':
                    rows[-1]['epoch'] = 'other-epoch'
                elif kind == 'missing':
                    rows.pop()
                elif kind == 'order':
                    rows[8], rows[9] = rows[9], rows[8]
                elif kind == 'bool':
                    rows[0]['returncode'] = False
                elif kind == 'warm':
                    rows[0]['warm_seconds']['goal-0'].pop()
                elif kind == 'failure':
                    rows[8]['status'] = 'invalid'
                elif kind == 'sharing':
                    manifest['slots'][8]['state'] = 'R'
                elif kind == 'overlap':
                    rows[1]['started_ns'] = 1
                a.derive_report(manifest, rows)


class StreamingTests(unittest.TestCase):
    def test_snapshot_unicode_projection_and_chunk_boundaries(self):
        payload = ('a' * (a.CHUNK - 25)) + '\U0001f600' + '\n' + '"' + '\\'
        text = json.dumps({'snapshot': payload}, ensure_ascii=True).encode()
        result = a.Reader(io.BytesIO(text)).value()['snapshot']
        self.assertEqual(result, {'$utf8_sha256': pin(payload),
                                  '$bytes': len(payload.encode())})
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'oracle.json'
            with path.open('wb') as stream:
                stream.write(b'{"learned_snapshot":"')
                for _ in range(100):
                    stream.write(b'x' * a.CHUNK)
                stream.write(b'"}')
            result = a.load(path)['learned_snapshot']
            digest = hashlib.sha256()
            for _ in range(100):
                digest.update(b'x' * a.CHUNK)
            self.assertEqual(result['$utf8_sha256'], digest.hexdigest())
            self.assertEqual(result['$bytes'], 100 * a.CHUNK)

    def test_gzip_original_hash_and_ambiguity(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'raw'
            data = b'original bytes\n' * 1000
            with gzip.open(str(path) + '.gz', 'wb') as stream:
                stream.write(data)
            files = a.Files()
            self.assertEqual(files.check(path, hashlib.sha256(data).hexdigest()),
                             len(data))
            path.write_bytes(data)
            with self.assertRaises(ValueError):
                files.identity(path)

    def test_all_newlines_even_noise_are_bound_to_receipts(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'native.log'
            lines = [b'ordinary loader noise\n',
                     b'HHREF {"event":"candidate-entered"}\n',
                     b'HHREF {"event":"warm","seconds":"0.1"}\n']
            data = b''.join(lines)
            with gzip.open(str(path) + '.gz', 'wb') as stream:
                stream.write(data)
            end, stamps = 0, []
            for index, line in enumerate(lines):
                end += len(line)
                stamps.append(dict(end=end, ns=11 + index))
            process = dict(started_ns=10, finished_ns=20, events=stamps)
            result = list(a.stream_events(path, process))
            self.assertEqual(len(result), 2)
            self.assertEqual(result[0], ('HHREF',
                {'event': 'candidate-entered'}, 12))
            process['events'][0]['end'] -= 1
            with self.assertRaises(ValueError):
                list(a.stream_events(path, process))

    def test_independent_raw_reference_and_all_candidate_branches(self):
        for method, state in (('reference', 'E'), ('kNN', 'E'), ('MePo', 'E'),
                              ('NB', 'R'), ('MaSh', 'G'), ('MeSh', 'M')):
            with self.subTest(method=method), tempfile.TemporaryDirectory() as d:
                root = Path(d)
                (root / 'rows').mkdir()
                manifest, _ = fixture()
                slot = next(s for s in manifest['slots'] if
                            s['role'] == ('reference' if method == 'reference'
                                          else 'candidate') and
                            (method == 'reference' or s['method'] == method) and
                            s['state'] == state)
                name = slot['slot_id']
                reference = method == 'reference'
                learned = method in ('NB', 'MaSh', 'MeSh')
                rankings = {g: ['fact-' + g] for g in manifest['goals']}
                snapshot = 'synthetic exact snapshot' if learned else None
                oracle = dict(rankings=rankings, learned_snapshot=snapshot,
                              nb_captures=1 if learned else 0,
                              independent_evidence={'control': pin('control')})
                (root / 'oracle.json').write_text(json.dumps(oracle))
                slot['identities']['outputs'] = hashlib.sha256(
                    a.canonical(rankings)).hexdigest()
                frozen = dict(manifest=manifest,
                    policy=dict(max_rss_kib=4096 * 1024),
                    files={'control': pin('control')},
                    launch={name: {'oracle': 'oracle.json'}})
                rotation = slot['rotation']
                order = manifest['goals'][rotation:] + manifest['goals'][:rotation]
                common = dict(epoch=manifest['epoch'], row=name,
                    method=a.NATIVE_METHOD[slot['method']], state=state,
                    rotation=rotation, n=128)
                first = dict(common, event='public-first', goal=order[0],
                    ranking=rankings[order[0]], load_result='loaded' if learned
                    else 'none' if reference else 'skipped',
                    active_expected=a.PREFIX[state], setup_seconds='0.2',
                    imports_seconds='0.3', bootstrap_seconds='0' if reference
                    else '0.5', hook_seconds='0' if reference else '0.1',
                    hook_calls=0 if reference else 1, post_seconds='1',
                    rank_seconds='0.8', restore_seconds='0.1' if learned else '0',
                    driver_charged_seconds='1.2' if reference else '1.8')
                prefix = 'REFRESH' if reference else 'HHREF'
                entries = [('HHREF', {'event': slot['role'] + '-entered'},
                            100_000_000), (prefix, first, 3_000_000_000)]
                for index in range(160):
                    goal = order[index % 8]
                    entries.append((prefix, dict(common, event='warm', goal=goal,
                        round=index // 8, ranking=rankings[goal], seconds='0.01'),
                        3_010_000_000 + index * 10_000_000))
                if learned:
                    entries.append((prefix, dict(common, event='learned-state',
                                    snapshot=snapshot), 4_700_000_000))
                entries.append((prefix, dict(common, event='complete',
                    warm_calls=160, cold_calls=1, nb_captures=1 if learned else 0),
                    5_000_000_000))
                stamps, offset = [], 0
                with gzip.open(root / 'rows' / (name + '.log.gz'), 'wb') as log:
                    for marker, event, ns in entries:
                        line = (marker + ' ' + json.dumps(event) + '\n').encode()
                        log.write(line)
                        offset += len(line)
                        stamps.append(dict(end=offset, ns=ns))
                raw = dict(slot_id=name, epoch=manifest['epoch'],
                    status='complete', process=dict(started_ns=0,
                        finished_ns=10_000_000_000, returncode=0,
                        max_rss_kib=100, timed_out=False, interrupted=False,
                        oom=False, events=stamps))
                result = a.reconstruct(root, frozen, slot, raw)
                self.assertEqual(Decimal(result['parent_seconds']),
                                 Decimal('3' if reference else '3.5'))
                self.assertEqual(Decimal(result['postload_seconds']),
                                 Decimal('1.3' if reference else '1.9'))
                self.assertEqual(result['warm_seconds'],
                                 {g: ['0.01'] * 20 for g in manifest['goals']})
                self.assertEqual(result['restore'], 'file' if learned else
                                 'none' if reference else 'skipped')
                # Receipt-clock edits cannot silently pass as the same rows.
                raw['process']['events'][1]['end'] -= 1
                with self.assertRaises(ValueError):
                    a.reconstruct(root, frozen, slot, raw)

    def test_missing_partial_rejected_without_bulk(self):
        with tempfile.TemporaryDirectory() as directory:
            with self.assertRaisesRegex(ValueError, 'no terminal complete'):
                a.audit(Path(directory))


def put(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(a.canonical(value))


def file_pin(path):
    # Tiny synthetic fixtures only; never called on a retained cohort.
    return hashlib.sha256(path.read_bytes()).hexdigest()


def terminal_fixture(root, here, rows, status='PASS', delivered=True):
    here.mkdir(parents=True, exist_ok=True)
    workflow = {}
    names = ['admission.py', 'run.py', 'resume.py', 'native_root.py']
    if delivered:
        names.append('launch_final.py')
    for name in names:
        (here / name).write_text('synthetic inert bytes: ' + name)
        workflow[name] = file_pin(here / name)
    put(here / 'workflow-seal.json', workflow)
    code = {'PASS': '0', 'FAIL': '1', 'INVALID': '2'}[status]
    (here / 'run.exit').write_text(code + '\n')
    if delivered:
        (here / 'supervisor.exit').write_text(code + '\n')
    (here / 'supervisor.lock').touch()
    (root / '.lock').touch()
    (root / 'admission.jsonl').write_bytes(b'{"synthetic":true}\n')
    put(root / 'admission-seal.json',
        {'sha256': file_pin(root / 'admission.jsonl')})
    for block in range(3):
        refs = [r for r in rows if r['role'] == 'reference' and
                r['block'] <= block]
        put(root / ('reference-guard-%d.json' % block),
            a.reference_guards(refs))


def raw_fixture(root):
    """One inert row for the REAL verify_raw (no native process launched)."""
    manifest, _ = fixture()
    slot = manifest['slots'][0]
    name = slot['slot_id']
    base = root / 'rows'
    base.mkdir()
    (root / 'work').mkdir()
    (root / 'work/output').write_bytes(b'synthetic output')
    put(root / 'oracle.json', {'synthetic': True})
    command = dict(argv=['/synthetic/never-executed'], cwd=str(root),
                   env={'SYNTHETIC': '1'})
    launch = dict(command=command, validator=copy.deepcopy(command),
                  oracle='oracle.json', outputs=['work/output'])
    policy = dict(max_rss_kib=4096 * 1024,
                  min_available_memory_bytes=8 * 1024**3,
                  min_free_disk_bytes=1)
    observation = dict(limits={'/synthetic/memory.max': str(16 * 1024**3)},
        usage={'/synthetic/memory.current': '0'}, affinity=[0],
        available_memory_bytes=16 * 1024**3, free_disk_bytes=1024)
    frozen = dict(manifest=manifest, policy=policy, launch={name: launch},
                  files={'oracle.json': file_pin(root / 'oracle.json')})
    started = dict(slot=slot, epoch=manifest['epoch'], launch=launch,
                   monotonic_ns=1)
    put(base / (name + '.started'), started)
    (base / (name + '.log')).write_bytes(b'synthetic loader noise\n')
    raw = dict(slot_id=name, epoch=manifest['epoch'], status='complete',
        outputs={'work/output': file_pin(root / 'work/output')},
        preflight=observation, resources_after=copy.deepcopy(observation))
    raw['observed_outputs'] = dict(raw['outputs'])
    raw['hashes'] = {name + '.log': file_pin(base / (name + '.log'))}
    raw['validation'] = dict(valid=True, epoch=manifest['epoch'], slot_id=name,
        log_sha256=raw['hashes'][name + '.log'],
        oracle_sha256=frozen['files']['oracle.json'],
        identities=copy.deepcopy(slot['identities']), outputs=raw['outputs'])
    put(base / (name + '.validation.log'), raw['validation'])

    def transcript(suffix, start, end, spec):
        data = (base / (name + suffix + '.log')).read_bytes()
        proc = dict(started_ns=start, finished_ns=end, returncode=0,
            max_rss_kib=100, timed_out=False, interrupted=False, oom=False,
            events=[dict(end=len(data), ns=start + 1)])
        records = [dict(event='before-launch', **spec),
            dict(event='launch', ns=start),
            dict(event='bytes', offset=0, length=len(data), ns=start + 1),
            dict(event='exit', **proc)]
        (base / (name + suffix + '.resources')).write_bytes(
            b''.join(a.canonical(record) for record in records))
        return proc

    raw['process'] = transcript('', 10, 20, command)
    spec = copy.deepcopy(launch['validator'])
    spec['env'].update(HHREF_LOG=str(base / (name + '.log')),
        HHREF_ORACLE=str(root / 'oracle.json'),
        HHREF_OUTPUTS=a.canonical(raw['outputs']).decode().strip(),
        HHREF_IDENTITIES=a.canonical(slot['identities']).decode().strip(),
        HHREF_LOG_SHA256=raw['hashes'][name + '.log'],
        HHREF_ORACLE_SHA256=frozen['files']['oracle.json'])
    raw['validator_process'] = transcript('.validation', 30, 40, spec)
    for suffix in ('.started', '.resources', '.validation.log',
                   '.validation.resources'):
        raw['hashes'][name + suffix] = file_pin(base / (name + suffix))
    seal_raw(root, raw)
    return frozen, slot, raw, a.resource_identity(observation)


def seal_raw(root, raw):
    path = root / 'rows' / (raw['slot_id'] + '.json')
    put(path, raw)
    put(path.with_suffix('.done'), {'sha256': file_pin(path)})


def frozen_fixture(root, here):
    """One-slot frozen closure; every asset/executable is inert tiny bytes."""
    manifest, rows = fixture()
    manifest['slots'] = manifest['slots'][:1]
    terminal_fixture(root, here, rows, delivered=False)
    (root / 'controls').mkdir()
    (root / 'native-root').mkdir(mode=0o755)
    (root / 'native-root').chmod(0o755)
    (root / 'native-root/asset').write_bytes(b'native inert bytes')
    (root / 'native-root/asset').chmod(0o644)
    put(root / 'controls/native-root-layout.json', dict(
        dirs={'native-root': 0o755}, links={},
        files={'native-root/asset': dict(mode=0o644, size=18,
            sha256=file_pin(root / 'native-root/asset'))}))
    executable = root / 'inert-executable'
    executable.write_bytes(b'NOT an executable')
    external = root / 'external-inert'
    external.write_bytes(b'external inert bytes')
    put(root / 'controls/external.json', {str(external): file_pin(external)})
    (root / 'closure').write_bytes(b'closure')
    put(root / 'oracle.json', {'synthetic': True})
    files = {name: file_pin(root / name) for name in (
        'closure', 'oracle.json', 'controls/external.json',
        'controls/native-root-layout.json')}
    driver = here.parent / 'storage-v2/driver'
    driver.mkdir(parents=True)
    for name in a.TOOLS:
        (driver / name).write_text('inert tool bytes: ' + name)
        files['tools/' + name] = file_pin(driver / name)
    for name in ('admission.py', 'run.py', 'resume.py', 'native_root.py'):
        files['controls/retest-' + name] = file_pin(here / name)
    # These retained paths need actual bytes as well as equal source pins.
    for name, digest in list(files.items()):
        if name.startswith('tools/'):
            path = driver / Path(name).name
        elif name.startswith('controls/retest-'):
            path = here / Path(name).name.removeprefix('retest-')
        else:
            continue
        destination = root / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(path.read_bytes())
        assert file_pin(destination) == digest
    slot = manifest['slots'][0]
    closure = hashlib.sha256(a.canonical(
        {'closure': files['closure']})).hexdigest()
    for key in a.BINDINGS:
        slot['identities'][key] = closure
    slot['identities'].update(semantics=files['oracle.json'],
        resources=hashlib.sha256(a.canonical(
            manifest['resources'])).hexdigest(),
        instrumentation=hashlib.sha256(a.canonical(
            {t: files['tools/' + t] for t in a.TOOLS})).hexdigest())
    spec = dict(argv=[str(executable)], executable_sha256=file_pin(executable),
                cwd=str(root), env={})
    frozen = dict(version='task24-lossless-controller-v2', root=str(root),
        files=files, manifest=manifest, policy={'synthetic': True},
        launch={slot['slot_id']: dict(command=spec, validator=spec,
            identity_files={key: ['closure'] for key in a.BINDINGS},
            outputs=['work/output'], oracle='oracle.json')})
    put(root / 'manifest.json', frozen)
    put(root / 'frozen.json', {'sha256': file_pin(root / 'manifest.json')})
    put(root / 'checker-manifest.json', manifest)
    put(root / 'config.json', dict(manifest={k: v for k, v in manifest.items()
        if k != 'slots'}, policy=frozen['policy'],
        files={'closure': {'sha256': files['closure']}}))
    put(here / 'freeze.json', dict(manifest_sha256=file_pin(
        root / 'manifest.json'), source=manifest['candidate_revision'],
        reference=manifest['reference_revision']))
    put(here / 'freeze-seal.json', {'sha256': file_pin(here / 'freeze.json')})
    return frozen


class TerminalBindingTests(unittest.TestCase):
    def test_all_full_status_exit_combinations(self):
        _, rows = fixture()
        for status in ('PASS', 'FAIL', 'INVALID'):
            for code in range(3):
                with self.subTest(status=status, code=code), \
                        tempfile.TemporaryDirectory() as d:
                    root, here = Path(d), Path(d) / 'coordinator'
                    terminal_fixture(root, here, rows, status)
                    (here / 'run.exit').write_text(str(code) + '\n')
                    with mock.patch.object(a, 'HERE', here):
                        expected = {'PASS': 0, 'FAIL': 1, 'INVALID': 2}[status]
                        if code != expected:
                            with self.assertRaisesRegex(a.AuditError,
                                                        'run.exit'):
                                a.verify_terminal(root, {'status': status},
                                                  rows, a.Files())
                        else:
                            result = a.verify_terminal(root, {'status': status},
                                                       rows, a.Files())
                            self.assertEqual(
                                bool(result['acceptance_blockers']),
                                status != 'PASS')

    def test_delivery_and_each_failure_marker(self):
        _, rows = fixture()
        mutations = ['missing-supervisor', 'wrong-supervisor', 'nonterminal',
            'supervisor-error.json', 'manager-error.json',
            'resume-expired.json',
            'coordinator-stop.json', 'reference-stop.json']
        for mutation in mutations:
            with self.subTest(mutation=mutation), \
                    tempfile.TemporaryDirectory() as d:
                root, here = Path(d), Path(d) / 'coordinator'
                terminal_fixture(root, here, rows)
                if mutation == 'missing-supervisor':
                    (here / 'supervisor.exit').unlink()
                elif mutation == 'wrong-supervisor':
                    (here / 'supervisor.exit').write_text('2\n')
                elif mutation == 'nonterminal':
                    (here / 'run.exit').write_text('3\n')
                else:
                    directory = (root if mutation in (
                        'coordinator-stop.json', 'reference-stop.json')
                        else here)
                    put(directory / mutation, {'synthetic': 'failure'})
                with mock.patch.object(a, 'HERE', here):
                    if mutation in mutations[:3]:
                        with self.assertRaises(a.AuditError):
                            a.verify_terminal(root, {'status': 'PASS'}, rows,
                                              a.Files())
                    else:
                        result = a.verify_terminal(root, {'status': 'PASS'},
                                                   rows, a.Files())
                        self.assertTrue(any(mutation in reason for reason in
                                            result['acceptance_blockers']))

    def test_admission_guards_and_workflow_cannot_be_repaired(self):
        _, rows = fixture()
        for mutation in ('seal-missing', 'seal-fields', 'admission-bytes',
                         'workflow-bytes', 'workflow-pins', 'guard-missing-0',
                         'guard-missing-1', 'guard-missing-2',
                         'guard-decision',
                         'guard-bool'):
            with self.subTest(mutation=mutation), \
                    tempfile.TemporaryDirectory() as d:
                root, here = Path(d), Path(d) / 'coordinator'
                terminal_fixture(root, here, rows)
                if mutation == 'seal-missing':
                    (root / 'admission-seal.json').unlink()
                elif mutation == 'seal-fields':
                    put(root / 'admission-seal.json', {'sha256': '0' * 64,
                                                       'extra': True})
                elif mutation == 'admission-bytes':
                    (root / 'admission.jsonl').write_bytes(b'changed')
                elif mutation == 'workflow-bytes':
                    (here / 'run.py').write_bytes(b'changed')
                elif mutation == 'workflow-pins':
                    put(here / 'workflow-seal.json', {})
                elif mutation.startswith('guard-missing-'):
                    path = root / ('reference-guard-%s.json' % mutation[-1])
                    path.unlink()
                else:
                    path = root / 'reference-guard-2.json'
                    guard = json.loads(path.read_text())
                    if mutation == 'guard-bool':
                        guard['pass_all'] = 1
                    else:
                        guard['decisions'][0]['ratio'] = '0'
                    put(path, guard)
                with mock.patch.object(a, 'HERE', here), \
                        self.assertRaises((a.AuditError, OSError)):
                    a.verify_terminal(root, {'status': 'PASS'}, rows,
                                      a.Files())

    def test_base_workflow_and_failed_early_guard(self):
        _, rows = fixture()
        # Initial range guard is stricter than the final per-rotation controls.
        for row in rows:
            if row['role'] == 'reference' and row['rotation'] == 7:
                row['parent_seconds'] = '12'
        with tempfile.TemporaryDirectory() as d:
            root, here = Path(d), Path(d) / 'coordinator'
            terminal_fixture(root, here, rows, delivered=False)
            with mock.patch.object(a, 'HERE', here):
                result = a.verify_terminal(root, {'status': 'PASS'}, rows,
                                           a.Files())
            self.assertIsNone(result['supervisor_exit'])
            self.assertEqual(result['acceptance_blockers'],
                             ['reference guard 0 failed'])

    def test_guard_shape_and_values_independent_of_receipt_generator(self):
        _, rows = fixture()
        refs = [r for r in rows if r['role'] == 'reference']
        for block, count in ((0, 2), (1, 36), (2, 108)):
            guard = a.reference_guards(
                [r for r in refs if r['block'] <= block])
            self.assertEqual(guard['blocks'], list(range(block + 1)))
            self.assertIs(guard['pass_all'], True)
            self.assertEqual(len(guard['decisions']), count)
            self.assertTrue(all(d['reference_n'] == d['candidate_n'] == 1 and
                                d['ratio'] == '1' and d['pass'] is True
                                for d in guard['decisions']))
        initial = a.reference_guards(refs[:8])['decisions'][0]
        self.assertEqual(initial, dict(scope='initial_block_range',
            boundary='parent', reference_n=1, candidate_n=1, reference='10',
            candidate='10', ratio='1', ceiling='1.10', **{'pass': True}))

    def test_guard_order_survives_canonical_json_key_sorting(self):
        manifest, rows = fixture()
        names = ['z', 'b', 'q', 'a', 'x', 'c', 'w', 'd']
        rename = dict(zip(manifest['goals'], names))
        refs = [r for r in rows if r['role'] == 'reference']
        for row in refs:
            row['warm_goal_order'] = [rename[g] for g in row['warm_goal_order']]
            row['warm_seconds'] = {rename[g]: calls for g, calls in
                                   row['warm_seconds'].items()}
        original = a.reference_guards(refs)
        archived = json.loads(a.canonical(refs))
        self.assertEqual(a.reference_guards(archived), original)
        warm = [d['goal'] for d in original['decisions'] if
                d['scope'] == 'block_pair' and d['boundary'] == 'warm' and
                d['blocks'] == [0, 1] and d['statistic'] == 'median']
        self.assertEqual(warm, names)


class ReceiptBindingTests(unittest.TestCase):
    def test_actual_verify_raw_and_validator_negative_bindings(self):
        for mutation in (None, 'assertion', 'archived', 'environment', 'done',
                         'output', 'overlap', 'started'):
            with self.subTest(mutation=mutation), \
                    tempfile.TemporaryDirectory() as d:
                root = Path(d)
                frozen, slot, raw, resources = raw_fixture(root)
                name = slot['slot_id']
                if mutation == 'assertion':
                    raw['validation']['log_sha256'] = '0' * 64
                elif mutation == 'archived':
                    # Same-length wrong epoch; valid byte hashes and stamps.
                    path = root / 'rows' / (name + '.validation.log')
                    receipt = json.loads(path.read_text())
                    receipt['epoch'] = 'synthetic-evil'
                    put(path, receipt)
                    raw['hashes'][path.name] = file_pin(path)
                elif mutation == 'environment':
                    path = root / 'rows' / (name + '.validation.resources')
                    records = [json.loads(line) for line in
                               path.read_text().splitlines()]
                    records[0]['env']['HHREF_LOG_SHA256'] = '0' * 64
                    path.write_bytes(b''.join(a.canonical(r) for r in records))
                    raw['hashes'][path.name] = file_pin(path)
                elif mutation == 'output':
                    (root / 'work/output').write_bytes(b'wrong output')
                elif mutation == 'overlap':
                    raw['validator_process']['started_ns'] = 19
                elif mutation == 'started':
                    path = root / 'rows' / (name + '.started')
                    receipt = json.loads(path.read_text())
                    receipt['epoch'] = 'other'
                    put(path, receipt)
                    raw['hashes'][path.name] = file_pin(path)
                seal_raw(root, raw)
                if mutation == 'done':
                    put(root / 'rows' / (name + '.done'), {'sha256': '0' * 64})
                if mutation is None:
                    self.assertEqual(a.verify_raw(root, frozen, slot, raw,
                                     a.Files(), resources, None), 40)
                else:
                    with self.assertRaises(a.AuditError):
                        a.verify_raw(root, frozen, slot, raw, a.Files(),
                                     resources, None)

    def test_actual_verify_frozen_and_closure_negative_bindings(self):
        for mutation in (None, 'manifest', 'closure', 'executable', 'config',
                         'native', 'workflow', 'external', 'identity'):
            with self.subTest(mutation=mutation), \
                    tempfile.TemporaryDirectory() as d:
                root = Path(d) / 'epoch'
                root.mkdir()
                here = Path(d) / 'ram-v8'
                frozen = frozen_fixture(root, here)
                paths = {'manifest': root / 'manifest.json',
                    'closure': root / 'closure',
                    'executable': root / 'inert-executable',
                    'native': root / 'native-root/asset',
                    'workflow': here / 'run.py',
                    'external': root / 'external-inert'}
                if mutation in paths:
                    paths[mutation].write_bytes(b'changed')
                elif mutation == 'config':
                    config = json.loads((root / 'config.json').read_text())
                    config['policy'] = {'synthetic': False}
                    put(root / 'config.json', config)
                elif mutation == 'identity':
                    frozen['manifest']['slots'][0]['identities']['source'] = (
                        '0' * 64)
                    put(root / 'checker-manifest.json', frozen['manifest'])
                    config = json.loads((root / 'config.json').read_text())
                    config['manifest'] = {k: v for k, v in
                        frozen['manifest'].items() if k != 'slots'}
                    put(root / 'config.json', config)
                with mock.patch.object(a, 'HERE', here):
                    if mutation is None:
                        a.verify_frozen(root, frozen, a.Files())
                    else:
                        with self.assertRaises(a.AuditError):
                            a.verify_frozen(root, frozen, a.Files())


class FullReadFailureTests(unittest.TestCase):
    @staticmethod
    def corruptions():
        data = b'{"snapshot":"' + b'x' * (3 * a.CHUNK) + b'end"}\n'
        encoded = gzip.compress(data, mtime=0)
        crc = bytearray(encoded)
        crc[-8] ^= 1
        # Gzip header followed by reserved DEFLATE block type (BTYPE=3).
        deflate = b'\x1f\x8b\x08\x00\x00\x00\x00\x00\x00\xff\x07'
        return data, {'crc': bytes(crc), 'truncation': encoded[:-4],
                      'deflate': deflate}

    def test_hash_reaches_tail_and_never_caches_failed_read(self):
        data, corruptions = self.corruptions()
        for kind, encoded in corruptions.items():
            with self.subTest(kind=kind), tempfile.TemporaryDirectory() as d:
                path = Path(d) / 'payload'
                compressed = Path(str(path) + '.gz')
                compressed.write_bytes(encoded)
                files = a.Files()
                with self.assertRaises((OSError, EOFError, zlib.error)):
                    files.identity(path)
                self.assertFalse(files.cache)
                compressed.write_bytes(gzip.compress(data, mtime=0))
                self.assertEqual(files.check(path,
                    hashlib.sha256(data).hexdigest()), len(data))
                wrong = hashlib.sha256(data[:-1] + b'!').hexdigest()
                with self.assertRaisesRegex(a.AuditError, 'hash mismatch'):
                    files.check(path, wrong)

    def test_json_load_reaches_gzip_trailer_without_fallback(self):
        data, corruptions = self.corruptions()
        for kind, encoded in corruptions.items():
            with self.subTest(kind=kind), tempfile.TemporaryDirectory() as d:
                path = Path(d) / 'payload.json'
                compressed = Path(str(path) + '.gz')
                compressed.write_bytes(encoded)
                with self.assertRaises((OSError, EOFError, zlib.error)):
                    a.load(path)
                compressed.write_bytes(gzip.compress(data, mtime=0))
                self.assertEqual(a.load(path)['snapshot']['$bytes'],
                                 3 * a.CHUNK + 3)
                # A raw twin must not hide corrupt compressed evidence.
                path.write_bytes(data)
                compressed.write_bytes(encoded)
                with self.assertRaisesRegex(a.AuditError, 'ambiguous'):
                    a.load(path)

    def test_gzip_errors_publish_structured_rejection(self):
        _, corruptions = self.corruptions()
        for kind, encoded in corruptions.items():
            with self.subTest(kind=kind), tempfile.TemporaryDirectory() as d:
                root, here = Path(d), Path(d) / 'coordinator'
                _, rows = fixture()
                terminal_fixture(root, here, rows)
                path = root / 'payload'
                Path(str(path) + '.gz').write_bytes(encoded)

                def fail_read(unused):
                    a.Files().identity(path)

                with mock.patch.object(a, 'HERE', here), \
                        mock.patch.object(a, 'audit', side_effect=fail_read), \
                        redirect_stdout(io.StringIO()):
                    self.assertEqual(a.main(['--root', str(root)]), 2)
                receipt = json.loads((here / 'final-audit.json').read_text())
                self.assertEqual(receipt['audit_status'], 'REJECTED')
                self.assertIs(receipt['audit_agrees'], False)
                self.assertIs(receipt['task24_cold_accepted'], False)
                self.assertIn('error', receipt)
                if kind == 'deflate':
                    self.assertTrue(receipt['error'].startswith('error:'))


class AuditIntegrationTests(unittest.TestCase):
    """Real audit arithmetic/completion/terminal flow, with row/asset seams.

    verify_frozen and verify_raw are tested unmocked above. This orchestration
    fixture replaces only those heavyweight closures and raw reconstruction;
    it is not a substitute for an unmocked full-cohort end-to-end test.
    """
    def test_completion_terminal_and_nonpass_acceptance(self):
        for mutation in (None, 'warm-fail', 'invalid', 'completion-status',
                         'completion-inventory', 'completion-hash',
                         'run-exit', 'late-terminal', 'failure-marker'):
            with self.subTest(mutation=mutation), \
                    tempfile.TemporaryDirectory() as d:
                root, here = Path(d), Path(d) / 'coordinator'
                manifest, rows = fixture()
                if mutation == 'warm-fail':
                    for row in rows:
                        if (row['role'] == 'candidate' and
                                row['method'] == 'NB'):
                            row['warm_seconds']['goal-0'] = ['0.2'] * 20
                if mutation == 'invalid':
                    for row in rows:
                        if row['role'] == 'reference' and row['block'] == 2:
                            row['parent_seconds'] = '10.6'
                report = a.derive_report(manifest, rows)
                terminal_fixture(root, here, rows, report['status'])
                (root / 'rows').mkdir()
                (root / 'controls').mkdir()
                put(root / 'controls/resource-identity.json', {})
                put(root / 'manifest.json', {'manifest': manifest})
                put(root / 'frozen.json',
                    {'sha256': file_pin(root / 'manifest.json')})
                put(root / 'analysis.json', dict(manifest=manifest, rows=rows,
                    raw_rows=[{'synthetic_index': i} for i in range(360)],
                    report=report))
                finish = rows[-1]['finished_ns'] + 1
                put(root / 'finishing.json', dict(finished_ns=finish,
                    analysis_sha256=file_pin(root / 'analysis.json')))
                put(root / 'execution.json', {'deadline_ns': finish + 1})
                complete = dict(status=report['status'], finished_ns=finish,
                    hashes={name: file_pin(root / name) for name in
                            ('analysis.json', 'finishing.json',
                             'execution.json')})
                if mutation == 'completion-status':
                    complete['status'] = 'FAIL'
                elif mutation == 'completion-inventory':
                    del complete['hashes']['execution.json']
                elif mutation == 'completion-hash':
                    complete['hashes']['analysis.json'] = '0' * 64
                elif mutation == 'run-exit':
                    (here / 'run.exit').write_text('2\n')
                elif mutation == 'failure-marker':
                    put(here / 'manager-error.json', {'synthetic': 'failure'})
                put(root / 'complete.json', complete)

                def reconstruct(unused_root, frozen, slot, raw):
                    if mutation == 'late-terminal' and \
                            raw['synthetic_index'] == 359:
                        (here / 'supervisor.exit').write_text('2\n')
                    return rows[raw['synthetic_index']]

                with mock.patch.object(a, 'HERE', here), \
                        mock.patch.object(a, 'verify_frozen'), \
                        mock.patch.object(a, 'verify_raw',
                                          return_value=finish - 1), \
                        mock.patch.object(a, 'reconstruct',
                                          side_effect=reconstruct):
                    if mutation in ('completion-status',
                                    'completion-inventory', 'completion-hash',
                                    'run-exit', 'late-terminal'):
                        with self.assertRaises(a.AuditError):
                            a.audit(root)
                    else:
                        with a.terminal_locks(root):
                            result = a.audit(root)
                        self.assertIs(result['audit_agrees'], True)
                        self.assertEqual(result['task24_cold_accepted'],
                                         mutation is None)
                        self.assertEqual(
                            bool(result['task24_not_accepted_reasons']),
                            mutation is not None)
                        if mutation == 'warm-fail':
                            self.assertEqual(result['task24_cold_status'],
                                             'PASS')
                            self.assertIn('full checker status is FAIL',
                                result['task24_not_accepted_reasons'])

    def test_post_audit_lock_exit_failure_cannot_leave_accepted_receipt(self):
        with tempfile.TemporaryDirectory() as d:
            root, here = Path(d), Path(d) / 'coordinator'
            here.mkdir()
            (root / '.lock').touch()
            (here / 'supervisor.lock').touch()
            (here / 'run.exit').write_text('0\n')

            def changed_terminal(unused):
                (here / 'run.exit').write_text('2\n')
                return dict(audit_status='AGREES', audit_agrees=True,
                            task24_cold_accepted=True)

            with mock.patch.object(a, 'HERE', here), \
                    mock.patch.object(a, 'audit', side_effect=changed_terminal), \
                    redirect_stdout(io.StringIO()):
                self.assertEqual(a.main(['--root', str(root)]), 2)
            result = json.loads((here / 'final-audit.json').read_text())
            self.assertIs(result['audit_agrees'], False)
            self.assertIs(result['task24_cold_accepted'], False)


if __name__ == '__main__':
    unittest.main()
