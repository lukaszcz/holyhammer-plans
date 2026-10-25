#!/usr/bin/env python3
"""Synthetic Python processes ONLY; no HOL, native benchmark or build.

python3 -B -m unittest discover -s <this-directory> -p test_controller.py -v
The fake independent validator is deliberately labeled synthetic: it validates
our generated audit and oracle, not real HOL features/dependencies/learning.
"""
import copy
from decimal import Decimal
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import time
import unittest
from unittest import mock

import checker
import controller as c
import test_checker


SYNTHETIC = r'''
import hashlib, json, os, sys, time
from pathlib import Path

def emit(event, prefix):
    print(prefix + ' ' + json.dumps(event), flush=True)

epoch, row = os.environ['HHREF_EPOCH'], os.environ['HHREF_ROW']
oracle = json.loads(Path(os.environ['ORACLE']).read_text())
role = os.environ['ROLE']
if sys.argv[1] == 'validate':
    # Synthetic independent export audit. Never claim real HOL qualification.
    if os.environ.get('BAD_VALIDATOR'):
        sys.exit(7)
    outputs = json.loads(os.environ['HHREF_OUTPUTS'])
    root = Path(os.environ['ROOT'])
    for name, expected in outputs.items():
        data = (root / name).read_bytes()
        assert hashlib.sha256(data).hexdigest() == expected
        assert json.loads(data) == oracle['rankings']
    events = []
    for line in Path(os.environ['HHREF_LOG']).read_text().splitlines():
        if line.startswith(('HHREF ', 'REFRESH ')):
            events.append(json.loads(line.split(' ', 1)[1]))
    for event in events:
        if 'ranking' in event:
            assert event['ranking'] == oracle['rankings'][event['goal']]
    print(json.dumps(dict(valid=True, epoch=epoch, slot_id=row,
        log_sha256=os.environ['HHREF_LOG_SHA256'],
        oracle_sha256=os.environ['HHREF_ORACLE_SHA256'],
        identities=json.loads(os.environ['HHREF_IDENTITIES']),
        outputs=outputs)))
    sys.exit(0)
if os.environ.get('FAIL'):
    print('synthetic child failure', flush=True)
    sys.exit(9)
print('ordinary loader noise', flush=True)
entry = {'event':role+'-entered'}
emit(entry, 'HHREF')
# Synthetic-only receipt handshake: never assume that an arbitrary sleep is
# long enough for the parent to read an entry under a slow fsync scheduler.
# No native driver uses this artificial handshake or these artificial clocks.
wanted = len(('ordinary loader noise\nHHREF ' + json.dumps(entry) + '\n').encode())
receipt = Path(os.environ['RECEIPT'])
deadline = time.monotonic() + 10
while True:
    lines = receipt.read_bytes().splitlines()
    records = []
    for line in lines:
        try:
            records.append(json.loads(line))
        except ValueError:
            pass
    received = sum(r.get('length',0) for r in records if r['event']=='bytes')
    if received >= wanted:
        break
    assert time.monotonic() < deadline, 'synthetic receipt handshake timeout'
    time.sleep(0.001)
method, state = os.environ['HHREF_METHOD'], os.environ['HHREF_STATE']
r = int(os.environ['HHREF_ROTATION'])
goals = list(oracle['rankings'])
order = goals[r:] + goals[:r]
common = dict(epoch=epoch, row=row, method=method, state=state,
              rotation=r, n=128)
prefix = 'REFRESH' if role == 'reference' else 'HHREF'
time.sleep(0.008)
bootstrap = '0' if role == 'reference' else '0.000001'
hook = '0' if role == 'reference' else '0.000001'
learned = role == 'candidate' and method in ('nb','mesh')
first = dict(common, event='public-first', goal=order[0],
    ranking=oracle['rankings'][order[0]],
    load_result=('none' if role == 'reference' else
                 'loaded' if learned else 'skipped'),
    setup_seconds='0.000001', imports_seconds='0.000002',
    bootstrap_seconds=bootstrap, hook_seconds=hook,
    hook_calls=0 if role == 'reference' else 279,
    post_seconds='0.000004', rank_seconds='0.000001',
    driver_charged_seconds='0.000005' if role == 'reference' else '0.000007')
if role == 'candidate':
    first.update(active_expected={'E':0,'R':1024,'G':4096,'M':8192}[state],
                 restore_seconds='0.000001')
if os.environ.get('SPLIT'):
    text = prefix + ' ' + json.dumps(first)
    sys.stdout.write(text)
    sys.stdout.flush()
    time.sleep(0.04)
    sys.stdout.write('\n')
    sys.stdout.flush()
else:
    emit(first,prefix)
for round_number in range(20):
    for goal in order:
        emit(dict(common,event='warm',round=round_number,goal=goal,
            seconds='0.000001',ranking=oracle['rankings'][goal]),prefix)
if learned:
    emit(dict(common,event='learned-state',
              snapshot=oracle['learned_snapshot']),prefix)
time.sleep(0.002)
Path(os.environ['AUDIT']).write_text(json.dumps(oracle['rankings']))
emit(dict(common,event='complete',warm_calls=160,cold_calls=1,
          nb_captures=oracle['nb_captures']),prefix)
'''


def config(base, overrides=None):
    """Full prepare API example with role/arm-specific frozen file closures."""
    assets = base / 'assets'
    assets.mkdir()
    files = {}

    def asset(name, data):
        path = assets / name
        path.parent.mkdir(parents=True, exist_ok=True)
        data = data if isinstance(data, bytes) else data.encode()
        path.write_bytes(data)
        target = 'inputs/' + name
        files[target] = dict(source=str(path), sha256=c.digest(data))
        return target

    script = asset('synthetic.py', SYNTHETIC)
    evidence = asset('independent-audit.json', '{"synthetic_only":true}\n')
    sources = {role: asset(role + '-source', role + ' synthetic source')
               for role in ('reference', 'candidate')}
    runtimes = {role: asset(role + '-runtime', role + ' synthetic runtime')
                for role in ('reference', 'candidate')}
    kernel = asset('kernel', 'synthetic compatible kernel')
    inputs = asset('fixed-input', 'synthetic eight goals, not real HOL inputs')
    checkpoints = {s: asset(s + '.delta', s + ' synthetic checkpoint')
                   for s in checker.STATES}
    manifest, _ = test_checker.fixture()
    del manifest['slots']
    rankings = {g: ['fact-' + str(i)] for i, g in enumerate(manifest['goals'])}
    oracles, controls = {}, {}
    for d in checker.schedule():
        role, method, state = (d[k] for k in ('role', 'method', 'state'))
        arm = role + '-' + method + '-' + state
        if arm in oracles:
            continue
        learned = role == 'candidate' and method in ('NB', 'MeSh')
        oracle_rankings = (rankings if method == 'kNN' else
                          {g: [method + state + name for name in names]
                           for g, names in rankings.items()})
        if method == 'MePo':
            oracle_rankings[manifest['goals'][0]] = []
        oracles[arm] = asset(arm + '.oracle', c.encode(dict(
            rankings=oracle_rankings,
            learned_snapshot='exact-synthetic-' + state if learned else None,
            nb_captures=1 if learned else 0,
            independent_evidence={evidence: files[evidence]['sha256']})))
        controls[arm] = asset(arm + '.controls', arm)
    launch = {}
    for i, d in enumerate(checker.schedule()):
        name = 'slot-%02d' % i
        role, method, state = (d[k] for k in ('role', 'method', 'state'))
        arm = role + '-' + method + '-' + state
        env = dict(ROLE=role, ORACLE='{root}/' + oracles[arm], ROOT='{root}',
                   AUDIT='{root}/work/' + name + '.audit',
                   RECEIPT='{root}/rows/' + name + '.resources',
                   PYTHONDONTWRITEBYTECODE='1')
        env.update((overrides or {}).get(name, {}))
        command = dict(argv=[sys.executable, '-B',
                             '{root}/' + script, 'trial'],
                       cwd='{root}', env=env)
        validator = copy.deepcopy(command)
        validator['argv'][-1] = 'validate'
        launch[name] = dict(command=command, validator=validator,
            oracle=oracles[arm], outputs=['work/' + name + '.audit'],
            identity_files=dict(source=[sources[role], script],
                runtime=[runtimes[role]], kernel=[kernel], inputs=[inputs],
                checkpoint=[checkpoints[state]], controls=[controls[arm]]))
    result = dict(manifest=manifest, files=files, launch=launch,
                  policy=dict(min_free_disk_bytes=1,
                              min_available_memory_bytes=1,
                              max_rss_kib=5 * 1024 * 1024,
                              hard_budget_seconds=34200))
    config_path = base / 'config.json'
    config_path.write_bytes(c.encode(result))
    return config_path, result


def prepared(base, overrides=None):
    path, _ = config(base, overrides)
    root = base / 'epoch'
    frozen = c.prepare(path, root)
    return root, frozen


def snapshot(root):
    return {str(p.relative_to(root)): p.read_bytes()
            for p in root.rglob('*') if p.is_file() and p.name != '.lock'}


class OracleTests(unittest.TestCase):
    def test_empty_ranking_is_exact_not_missing_or_malformed(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            (root / 'evidence').write_bytes(b'synthetic-only')
            oracle = dict(rankings={'goal': []}, learned_snapshot=None,
                          nb_captures=0, independent_evidence={
                              'evidence': c.sha(root / 'evidence')})
            for ranking in ([], None, '', {}, [''], ['duplicate', 'duplicate']):
                oracle['rankings']['goal'] = ranking
                (root / 'oracle').write_bytes(c.encode(oracle))
                files = {n: c.sha(root / n) for n in ('oracle', 'evidence')}
                if ranking == []:
                    self.assertEqual(c.oracle_check(root, 'oracle', ['goal'],
                                                    files), oracle)
                else:
                    with self.assertRaises(ValueError):
                        c.oracle_check(root, 'oracle', ['goal'], files)


class CompletedTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp = tempfile.TemporaryDirectory()
        cls.root, cls.frozen = prepared(Path(cls.temp.name),
                                       {'slot-00': {'SPLIT': '1'}})
        cls.result = c.run(cls.root)

    @classmethod
    def tearDownClass(cls):
        cls.temp.cleanup()

    def test_complete_57_physical_slots_and_raw_retention(self):
        result = self.result
        self.assertEqual(len(result['raw_rows']), 57,
                         result['report']['errors'])
        self.assertEqual(len(result['rows']), 57, result['report']['errors'])
        # Real synthetic process scheduling noise is deliberately not a stable
        # latency fixture: PASS is not asserted from wall-clock timings.
        self.assertEqual(len(result['report']['latency']), 512)
        self.assertEqual(len(result['report']['reference_stability']), 66)
        for raw in result['raw_rows']:
            self.assertEqual(raw['status'], 'complete', raw)
            self.assertTrue(raw['validation']['valid'])
            self.assertEqual(len(raw['outputs']), 1)
            for suffix in ('.started', '.json', '.log', '.resources', '.done'):
                self.assertTrue((self.root / 'rows' /
                                 (raw['slot_id'] + suffix)).is_file())

    def test_completed_restart_zero_launch_and_first_receipt_bytes(self):
        before = snapshot(self.root)
        with mock.patch.object(c.subprocess, 'Popen',
                               side_effect=AssertionError('restart launched')):
            result = c.run(self.root)
        self.assertEqual(result, self.result)
        self.assertEqual(snapshot(self.root), before)

    def test_launch_entry_and_flushed_newline_boundary_not_first_bytes(self):
        raw = self.result['raw_rows'][0]
        row = self.result['rows'][0]
        events = c.parse_events((self.root / 'rows/slot-00.log').read_bytes(),
                                raw['process'], 'reference')
        entry, first = events[0][1], events[1][1]
        self.assertGreater(first - entry, 40_000_000)
        self.assertEqual(Decimal(row['parent_seconds']),
                         c.ns_seconds(first - raw['process']['started_ns']))
        self.assertEqual(Decimal(row['postload_seconds']),
                         c.ns_seconds(entry - raw['process']['started_ns']) +
                         Decimal('0.000005'))

    def test_bootstrap_in_both_boundaries_without_double_restore(self):
        raw = self.result['raw_rows'][3]
        row = self.result['rows'][3]
        events = c.parse_events((self.root / 'rows/slot-03.log').read_bytes(),
                                raw['process'], 'candidate')
        self.assertEqual(Decimal(row['parent_seconds']), c.ns_seconds(
            events[1][1] - raw['process']['started_ns']) + Decimal('0.000001'))
        self.assertEqual(Decimal(row['postload_seconds']), c.ns_seconds(
            events[0][1] - raw['process']['started_ns']) + Decimal('0.000007'))
        self.assertEqual(len(row['warm_seconds']['goal-0']), 20)

    def test_wrong_semantic_receipt_identity_each_category(self):
        for key in checker.IDENTITY_KEYS:
            raw = copy.deepcopy(self.result['raw_rows'][0])
            raw['validation']['identities'][key] = 'a' * 64
            with self.subTest(key=key), self.assertRaises(
                    checker.InvalidEvidence):
                c.normalized(self.root, self.frozen, raw)

    def test_entry_receipt_is_not_lower_bound_on_driver_start(self):
        raw = self.result['raw_rows'][0]
        data = (self.root / 'rows/slot-00.log').read_bytes()
        events = c.parse_events(data, raw['process'], 'reference')
        # Seven us of driver work; entry receipt delayed until six us before
        # first receipt. Five us remain charged at the postload boundary.
        events[0] = (events[0][0], events[1][1] - 6000)
        with mock.patch.object(c, 'parse_events', return_value=events):
            row = c.normalized(self.root, self.frozen, raw)
        self.assertEqual(row['parent_seconds'],
                         self.result['rows'][0]['parent_seconds'])
        events[1][0]['imports_seconds'] = str(c.ns_seconds(
            events[1][1] - raw['process']['started_ns']) + 1)
        with mock.patch.object(c, 'parse_events', return_value=events):
            with self.assertRaisesRegex(checker.InvalidEvidence,
                                        'driver clocks exceed'):
                c.normalized(self.root, self.frozen, raw)

    def test_missing_clocks_and_bad_components(self):
        root, frozen = self.root, self.frozen
        original = self.result['raw_rows'][3]
        log = (root / 'rows/slot-03.log').read_bytes()
        events = c.parse_events(log, original['process'], 'candidate')
        for key in ('setup_seconds', 'imports_seconds', 'bootstrap_seconds',
                    'hook_seconds', 'post_seconds', 'rank_seconds',
                    'driver_charged_seconds'):
            for value in (None, 'NaN', '-1', 'Infinity', True):
                changed = copy.deepcopy(events)
                if value is None:
                    del changed[1][0][key]
                else:
                    changed[1][0][key] = value
                with self.subTest(key=key, value=value):
                    with mock.patch.object(c, 'parse_events',
                                           return_value=changed):
                        with self.assertRaises((ValueError, KeyError,
                                                ArithmeticError)):
                            c.normalized(root, frozen, copy.deepcopy(original))
        changed = copy.deepcopy(events)
        changed[1][0]['driver_charged_seconds'] = '0.0001'
        with mock.patch.object(c, 'parse_events', return_value=changed):
            with self.assertRaisesRegex(checker.InvalidEvidence,
                                        'sum mismatch'):
                c.normalized(root, frozen, original)

    def test_subtotal_printer_tolerance_never_subtracts_charged_work(self):
        raw = self.result['raw_rows'][3]
        data = (self.root / 'rows/slot-03.log').read_bytes()
        events = c.parse_events(data, raw['process'], 'candidate')
        events[1][0]['driver_charged_seconds'] = '0.0000065'
        with mock.patch.object(c, 'parse_events', return_value=events):
            row = c.normalized(self.root, self.frozen, raw)
        self.assertEqual(row['postload_seconds'],
                         self.result['rows'][3]['postload_seconds'])

    def test_warm_call_order_state_and_rankings_checked(self):
        index = next(i for i, r in enumerate(self.result['rows'])
                     if r['method'] == 'NB')
        raw = self.result['raw_rows'][index]
        data = (self.root / 'rows' / (raw['slot_id'] + '.log')).read_bytes()
        events = c.parse_events(data, raw['process'], 'candidate')
        for mutate in (lambda e: e[2][0].update(round=1),
                       lambda e: e[2][0].update(goal='goal-7'),
                       lambda e: e[2][0].update(ranking=['wrong']),
                       lambda e: e[162][0].update(snapshot='wrong'),
                       lambda e: e[-1][0].update(nb_captures=0),
                       lambda e: e[1][0].update(load_result='skipped'),
                       lambda e: e[1][0].update(active_expected=999)):
            changed = copy.deepcopy(events)
            mutate(changed)
            with mock.patch.object(c, 'parse_events', return_value=changed):
                with self.assertRaises(checker.InvalidEvidence):
                    c.normalized(self.root, self.frozen, raw)

    def test_resource_process_and_epoch_errors_fail_closed(self):
        for mutate in (lambda r: r.update(epoch='wrong'),
                       lambda r: r['process'].update(max_rss_kib=10**12),
                       lambda r: r['process'].update(returncode=9),
                       lambda r: r['process'].update(timed_out=True),
                       lambda r: r['process'].update(oom=True),
                       lambda r: r['process'].update(interrupted=True),
                       lambda r: r.update(validation={'valid': True}),
                       lambda r: r.update(outputs={}),
                       lambda r: r['validator_process'].update(returncode=9)):
            raw = copy.deepcopy(self.result['raw_rows'][0])
            mutate(raw)
            with self.assertRaises((checker.InvalidEvidence, KeyError)):
                c.normalized(self.root, self.frozen, raw)

    def test_noise_reference_prefix_and_receipt_offsets(self):
        raw = self.result['raw_rows'][0]
        data = (self.root / 'rows/slot-00.log').read_bytes()
        events = c.parse_events(data, raw['process'], 'reference')
        self.assertEqual(len(events), 163)
        self.assertTrue(data.startswith(b'ordinary loader noise\n'))
        wrong_prefix = data.replace(b'REFRESH', b'HHREF  ')
        with self.assertRaises(checker.InvalidEvidence):
            c.parse_events(wrong_prefix, raw['process'], 'reference')
        with self.assertRaises(checker.InvalidEvidence):
            c.parse_events(data[:-1], raw['process'], 'reference')
        receipt = copy.deepcopy(raw['process'])
        receipt['events'][0]['end'] += 1
        with self.assertRaises(checker.InvalidEvidence):
            c.parse_events(data, receipt, 'reference')


class FailureTests(unittest.TestCase):
    def test_child_failure_retained_no_retry(self):
        with tempfile.TemporaryDirectory() as temp:
            root, _ = prepared(Path(temp), {'slot-00': {'FAIL': '1'}})
            result = c.run(root)
            self.assertEqual(result['report']['status'], 'INVALID')
            self.assertEqual(len(result['raw_rows']), 1)
            raw = result['raw_rows'][0]
            self.assertEqual(raw['process']['returncode'], 9)
            self.assertIn(b'failure', (root / 'rows/slot-00.log').read_bytes())
            before = snapshot(root)
            with mock.patch.object(c.subprocess, 'Popen',
                                   side_effect=AssertionError('retry')):
                c.run(root)
            self.assertEqual(snapshot(root), before)

    def test_independent_validator_failure_not_success_filtered(self):
        with tempfile.TemporaryDirectory() as temp:
            root, _ = prepared(Path(temp), {'slot-00': {'BAD_VALIDATOR': '1'}})
            result = c.run(root)
            self.assertEqual(result['report']['status'], 'INVALID')
            raw = result['raw_rows'][0]
            self.assertEqual(raw['process']['returncode'], 0)
            self.assertEqual(raw['validator_process']['returncode'], 7)
            self.assertEqual(raw['status'], 'invalid')
            self.assertEqual(len(result['rows']), 1)
            self.assertEqual(result['rows'][0]['status'], 'invalid')

    def test_interrupted_started_row_preserves_first_bytes(self):
        with tempfile.TemporaryDirectory() as temp:
            root, frozen = prepared(Path(temp))
            # Crash after start, before seal. No recovery overwrites any bytes.
            c.put(root / 'rows/slot-00.started', {'first': 'receipt'})
            c.put(root / 'rows/slot-00.json', {'slot_id': 'slot-00',
                                             'status': 'started'})
            (root / 'rows/slot-00.log').write_bytes(b'partial first result')
            (root / 'rows/slot-00.resources').write_bytes(b'first clocks')
            before = snapshot(root)
            with mock.patch.object(c.subprocess, 'Popen',
                                   side_effect=AssertionError('retry')):
                with self.assertRaisesRegex(checker.InvalidEvidence,
                                            'never retry'):
                    c.run(root)
                result = c.collect(root, frozen)
            self.assertEqual(result['report']['status'], 'INVALID')
            self.assertEqual(len(result['raw_rows']), 1)
            self.assertEqual(snapshot(root), before)

    def test_frozen_identity_and_input_output_receipt_corruption(self):
        for target in ('inputs/kernel', 'manifest.json', 'rows/slot-00.log',
                       'work/slot-00.audit', 'rows/slot-00.json',
                       'rows/slot-00.resources', 'rows/slot-00.started'):
            with (self.subTest(target=target),
                  tempfile.TemporaryDirectory() as temp):
                root, frozen = prepared(Path(temp))
                c.run_slot(root, frozen, frozen['manifest']['slots'][0])
                with (root / target).open('ab') as stream:
                    stream.write(b'corruption')
                with mock.patch.object(c.subprocess, 'Popen',
                                       side_effect=AssertionError('retry')):
                    with self.assertRaises((checker.InvalidEvidence,
                                            ValueError)):
                        c.run(root)

    def test_orphan_receipt_never_recreates_started_bytes(self):
        with tempfile.TemporaryDirectory() as temp:
            root, _ = prepared(Path(temp))
            (root / 'rows/slot-00.log').write_bytes(b'first receipt')
            before = snapshot(root)
            with mock.patch.object(c.subprocess, 'Popen',
                                   side_effect=AssertionError('retry')):
                with self.assertRaisesRegex(checker.InvalidEvidence, 'orphan'):
                    c.run(root)
            self.assertEqual(snapshot(root), before)

    def test_large_partial_line_receipt_offsets_without_pending_copy(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            spec = dict(argv=[sys.executable, '-B', '-c',
                'import os; os.write(1,b"entry\\n"); '
                '[os.write(1,b"x"*4096) for _ in range(1024)]; '
                'os.write(1,b"\\ncomplete\\npartial")'], env={}, cwd=str(root))
            result = c.execute(spec, root / 'raw.log', root / 'raw.resources')
            self.assertEqual(result['returncode'], 0)
            self.assertEqual([r['end'] for r in result['events']],
                             [6, 6 + 4096 * 1024 + 1,
                              6 + 4096 * 1024 + 10])
            self.assertTrue((root / 'raw.log').read_bytes().endswith(b'partial'))
            source = (c.HERE / 'controller.py').read_text()
            self.assertNotIn('pending += chunk', source)

    def test_timeout_kills_group_and_retains_bytes(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            spec = dict(argv=[sys.executable, '-B', '-c',
                              'import time; print("first",flush=True); '
                              'time.sleep(9)'],
                        env={}, cwd=str(root))
            result = c.execute(spec, root / 'raw.log', root / 'raw.resources',
                               timeout=0.15)
            self.assertTrue(result['timed_out'])
            self.assertEqual(result['returncode'], -signal.SIGKILL)
            self.assertIn(b'first\n', (root / 'raw.log').read_bytes())
            self.assertLess(result['finished_ns'] - result['started_ns'],
                            2 * 10**9)
            resources = [c.json_bytes(line) for line in
                         (root / 'raw.resources').read_bytes().splitlines()]
            self.assertEqual(resources[-1]['event'], 'exit')

    def test_sigterm_kills_child_and_restores_handler(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            spec = dict(argv=[sys.executable, '-B', '-c',
                'import os,signal,time; print("before-term",flush=True); '
                'os.kill(os.getppid(),signal.SIGTERM); time.sleep(9)'],
                env={}, cwd=str(root))
            previous = signal.getsignal(signal.SIGTERM)
            result = c.execute(spec, root / 'raw.log', root / 'raw.resources')
            self.assertTrue(result['interrupted'])
            self.assertEqual(result['returncode'], -signal.SIGKILL)
            self.assertIn(b'before-term', (root / 'raw.log').read_bytes())
            self.assertEqual(signal.getsignal(signal.SIGTERM), previous)

    def test_cli_prepare_run_verify_normalize_and_exclusive_output(self):
        with tempfile.TemporaryDirectory() as temp:
            base = Path(temp)
            path, _ = config(base, {'slot-00': {'FAIL': '1'}})
            root = base / '.agent-files' / 'synthetic-epoch'

            def cli(*args):
                return subprocess.run([sys.executable, '-B', str(c.HERE /
                    'controller.py'), *map(str, args)], capture_output=True,
                    text=True, timeout=30)

            result = cli('prepare', path, root)
            self.assertEqual(result.returncode, 0,
                             result.stdout + result.stderr)
            before = snapshot(root)
            result = cli('verify', root)
            self.assertEqual(result.returncode, 2)
            self.assertEqual(snapshot(root), before)
            result = cli('run', root)
            self.assertEqual(result.returncode, 2,
                             result.stdout + result.stderr)
            before = snapshot(root)
            self.assertEqual(cli('run', root).returncode, 2)
            self.assertEqual(snapshot(root), before)
            result = cli('normalize', root, '--output', 'normalized.json')
            self.assertEqual(result.returncode, 2)
            rows = c.load(root / 'normalized.json')
            self.assertEqual(len(rows), 1)
            self.assertEqual(rows[0]['status'], 'invalid')
            self.assertEqual(cli('normalize', root, '--output',
                                 'normalized.json').returncode, 2)

    def test_resource_preflight_failure_retains_all_row_files(self):
        with tempfile.TemporaryDirectory() as temp:
            root, frozen = prepared(Path(temp))
            with mock.patch.object(c, 'available_memory', return_value=0):
                result = c.run(root)
            self.assertEqual(result['report']['status'], 'INVALID')
            self.assertNotIn('process', result['raw_rows'][0])
            for suffix in ('.started', '.json', '.log', '.resources', '.done'):
                self.assertTrue((root / 'rows' /
                                 ('slot-00' + suffix)).exists())

    def test_budget_failure_launches_nothing(self):
        with tempfile.TemporaryDirectory() as temp:
            path, conf = config(Path(temp))
            conf['policy']['hard_budget_seconds'] = 1
            path.write_bytes(c.encode(conf))
            root = Path(temp) / 'epoch'
            c.prepare(path, root)
            # The deadline is expired BEFORE admission, not a guessed 1200s
            # reserve that would incorrectly stop a 4200s qualified schedule.
            c.put(root / 'execution.json', dict(
                boot_id=Path('/proc/sys/kernel/random/boot_id').read_text().strip(),
                deadline_ns=time.monotonic_ns() - 1))
            with mock.patch.object(c.subprocess, 'Popen',
                                   side_effect=AssertionError('over budget')):
                with self.assertRaisesRegex(checker.InvalidEvidence, 'budget'):
                    c.run(root)

    def test_prepare_is_exclusive_and_rejects_identity_drift(self):
        with tempfile.TemporaryDirectory() as temp:
            path, conf = config(Path(temp))
            root = Path(temp) / 'epoch'
            c.prepare(path, root)
            before = snapshot(root)
            with self.assertRaises(FileExistsError):
                c.prepare(path, root)
            self.assertEqual(snapshot(root), before)
            conf['launch']['slot-03']['identity_files']['kernel'] = [
                'inputs/candidate-source']
            path.write_bytes(c.encode(conf))
            with self.assertRaisesRegex(checker.InvalidEvidence, 'kernel'):
                c.prepare(path, Path(temp) / 'bad-epoch')

    def test_checker_synthetic_noise_and_valid_failure(self):
        manifest, rows = test_checker.fixture(candidate='1.100001')
        self.assertEqual(checker.check(manifest, rows)['status'], 'FAIL')
        manifest, rows = test_checker.fixture()
        for row in rows:
            if row['role'] == 'reference' and row['block'] == 1:
                row['postload_seconds'] = '1.06'
        self.assertEqual(checker.check(manifest, rows)['status'], 'INVALID')


if __name__ == '__main__':
    unittest.main()
