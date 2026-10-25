#!/usr/bin/env python3
"""Synthetic only: no native benchmark, build, historical receipt edits or IO.

Run: python3 -B -m unittest discover -s <this-directory> -p test_checker.py -v
fixture() is the normalized manifest/row API example for the new driver.
Completed-driver zero-launch restart is a DRIVER test, not claimed here.
"""
import copy
from decimal import Decimal, localcontext, ROUND_DOWN
import hashlib
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

import checker


def digest(label):
    return hashlib.sha256(label.encode()).hexdigest()


def fixture(candidate='1', reference='1'):
    goals = ['goal-' + str(i) for i in range(8)]
    manifest = dict(schema_version=checker.SCHEMA, epoch='synthetic-only',
                    reference_revision=checker.REFERENCE_REVISION,
                    candidate_revision=(
                        'fc999e037c75667c7817d9a5ce2186a31d425484'),
                    goals=goals, workload=copy.deepcopy(checker.WORKLOAD),
                    resources=dict(minheap_mib=4096, maxheap_mib=4096,
                                   gcthreads=1, trial_timeout_seconds=600),
                    slots=[])
    rows = []
    for i, descriptor in enumerate(checker.schedule()):
        role, method, state = [descriptor[k] for k in
                               ('role', 'method', 'state')]
        identities = {key: digest(key) for key in checker.IDENTITY_KEYS}
        for key in ('source', 'runtime'):
            identities[key] = digest(role + key)
        identities['checkpoint'] = digest('checkpoint-' + state)
        identities['controls'] = digest(role + method + state)
        identities['outputs'] = digest('kNN' if method == 'kNN' else
                                       method + state)
        identities['semantics'] = digest(role + method + state + '-oracle')
        slot = dict(slot_id='slot-' + str(i), identities=identities,
                    **descriptor)
        manifest['slots'].append(slot)
        scale = Decimal(reference if role == 'reference' else candidate)
        rotation = descriptor['rotation']
        row = dict(copy.deepcopy(slot), epoch=manifest['epoch'],
                   status='complete', returncode=0, started=True,
                   interrupted=False, timed_out=False, oom=False,
                   semantic_checks=True, resource_checks=True,
                   restore=('none' if role == 'reference' else
                            'file' if method in ('NB', 'MeSh') else 'skipped'),
                   active_prefix=0 if role == 'reference' else
                   checker.PREFIXES[state], first_goal=goals[rotation],
                   warm_goal_order=goals[rotation:] + goals[:rotation],
                   started_ns=(i * 101 + 1) * 10**9,
                   finished_ns=(i * 101 + 101) * 10**9,
                   parent_seconds=str(Decimal(10) * scale),
                   postload_seconds=str(scale),
                   warm_seconds={g: [str(Decimal('0.1') * scale)] * 20
                                 for g in goals})
        rows.append(row)
    return manifest, rows


class ArithmeticTests(unittest.TestCase):
    def test_median_and_nearest_rank_not_interpolated(self):
        self.assertEqual(checker.summarize(['1', '2', '3', '4']),
                         {'n': 4, 'median': Decimal('2.5'), 'p95': Decimal(4)})
        for count, rank in ((3, 3), (9, 9), (20, 19), (60, 57), (180, 171)):
            xs = list(range(count, 0, -1))
            self.assertEqual(checker.summarize(xs)['p95'], Decimal(rank))

    def test_frozen_task04_arithmetic_unchanged(self):
        path = Path(__file__).parents[2] / 'TASK_04' / 'contract_math.py'
        spec = importlib.util.spec_from_file_location('frozen_math', path)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        for count in (1, 3, 9, 20, 60, 180):
            xs = [str(Decimal(i + 1) / 1000) for i in range(count)]
            self.assertEqual(checker.summarize(xs), module.summarize(xs))
            original = module.compare(xs, [str(Decimal(x) * Decimal('1.1'))
                                           for x in xs])
            new = checker.compare(xs, [str(Decimal(x) * Decimal('1.1'))
                                       for x in xs])
            for stat in ('median', 'p95'):
                for key in original[stat]:
                    self.assertEqual(original[stat][key], new[stat][key])

    def test_decimal_equality_and_above_ceiling(self):
        self.assertTrue(checker.compare(['1'], ['1.10'])['median']['pass'])
        above = '1.10000000000000000000000000000000000000001'
        self.assertFalse(checker.compare(['1'], [above])['median']['pass'])
        self.assertTrue(checker.compare(['0.1'], ['0.11'])['p95']['pass'])

    def test_decimal50_not_ambient_precision_or_rounding(self):
        with localcontext() as ctx:
            ctx.prec = 3
            ctx.rounding = ROUND_DOWN
            summary = checker.summarize(['1', '2.0000000000000000001'])
            comparison = checker.compare(['3'], ['1'])
        self.assertEqual(summary['median'], Decimal('1.50000000000000000005'))
        self.assertEqual(comparison['median']['ratio'],
                         '0.' + '3' * 50)

    def test_bad_clock_values(self):
        for value in ('NaN', 'Infinity', '-Infinity', '0', '-1', None,
                      True, False, {}, [], 'invalid', float('nan')):
            with self.subTest(value=value):
                with self.assertRaises(checker.InvalidEvidence):
                    checker.summarize([value])
        with self.assertRaises(checker.InvalidEvidence):
            checker.summarize([])


class ComparisonTests(unittest.TestCase):
    def test_full_matrix_and_counts(self):
        manifest, rows = fixture()
        result = checker.check(manifest, rows)
        self.assertEqual(result['status'], 'PASS', result['errors'])
        self.assertEqual(len(result['latency']), 512)
        self.assertEqual(len(result['reference_stability']), 66)
        self.assertTrue(result['valid'])
        for decision in result['latency']:
            self.assertTrue(decision['pass'])
            if decision['scope'] == 'first_goal':
                self.assertEqual((decision['candidate_n'],
                                  decision['reference_n']), (1, 3))
            elif decision['boundary'] == 'warm':
                self.assertEqual((decision['candidate_n'],
                                  decision['reference_n']), (60, 180))
            else:
                self.assertEqual((decision['candidate_n'],
                                  decision['reference_n']), (3, 9))
        arms = {(d['method'], d['state']) for d in result['latency']}
        self.assertEqual(len(arms), 16)
        for arm in arms:
            self.assertEqual(sum((d['method'], d['state']) == arm
                                 for d in result['latency']), 32)

    def test_schedule_exact_midpoint_and_reverse_round(self):
        schedule = checker.schedule()
        self.assertEqual([i for i, s in enumerate(schedule)
                          if s['role'] == 'reference'],
                         [0, 1, 2, 27, 28, 29, 54, 55, 56])
        candidates = [s for s in schedule if s['role'] == 'candidate']
        arms = lambda xs: [(s['method'], s['state']) for s in xs]
        self.assertEqual(arms(candidates[16:32]),
                         list(reversed(arms(candidates[:16]))))
        self.assertEqual(arms(candidates[:16]), arms(candidates[32:]))

    def test_exact_threshold_whole_matrix_and_valid_failure(self):
        manifest, rows = fixture(candidate='1.10')
        self.assertEqual(checker.check(manifest, rows)['status'], 'PASS')
        manifest, rows = fixture(candidate='1.100001')
        result = checker.check(manifest, rows)
        self.assertEqual(result['status'], 'FAIL')
        self.assertTrue(result['valid'])
        self.assertEqual(sum(not d['pass'] for d in result['latency']), 512)

    def test_single_warm_goal_cannot_hide_in_pooled_goal_stats(self):
        manifest, rows = fixture()
        for row in rows:
            if row['role'] == 'candidate' and row['method'] == 'NB' and \
                    row['state'] == 'G':
                row['warm_seconds']['goal-7'] = ['0.12'] * 20
        result = checker.check(manifest, rows)
        failed = [d for d in result['latency'] if not d['pass']]
        self.assertEqual(result['status'], 'FAIL')
        self.assertEqual(len(failed), 2)
        self.assertTrue(all(d['goal'] == 'goal-7' and d['state'] == 'G' and
                            d['method'] == 'NB' for d in failed))

    def test_first_goal_guard_even_if_pooled_median_passes(self):
        manifest, rows = fixture()
        row = rows[3]
        row['postload_seconds'] = '1.11'
        result = checker.check(manifest, rows)
        selected = [d for d in result['latency'] if d['method'] == 'kNN' and
                    d['state'] == 'E' and d['boundary'] == 'postload']
        self.assertTrue(next(d for d in selected if d['scope'] == 'pooled' and
                             d['statistic'] == 'median')['pass'])
        self.assertEqual(sum(not d['pass'] for d in selected
                             if d['scope'] == 'first_goal'), 2)

    def test_block_drift_invalid_independent_of_candidate_ratios(self):
        for boundary in ('parent_seconds', 'postload_seconds', 'warm_seconds'):
            manifest, rows = fixture(candidate='0.5')
            for row in rows:
                if row['role'] == 'reference' and row['block'] == 1:
                    if boundary == 'warm_seconds':
                        row[boundary]['goal-4'] = ['0.106'] * 20
                    else:
                        row[boundary] = str(Decimal(row[boundary]) *
                                            Decimal('1.06'))
            result = checker.check(manifest, rows)
            self.assertEqual(result['status'], 'INVALID')
            self.assertTrue(result['candidate_pass'])
            self.assertFalse(result['reference_valid'])
            self.assertEqual(len(result['latency']), 512)

    def test_stability_thresholds_inclusive_and_p95_separate(self):
        manifest, rows = fixture()
        for row in rows:
            if row['role'] == 'reference' and row['block'] == 1:
                row['postload_seconds'] = '1.05'
        self.assertEqual(checker.check(manifest, rows)['status'], 'PASS')
        # 4/60 calls affect block p95, but not the block median.
        for row in rows:
            if row['role'] == 'reference' and row['block'] == 1:
                row['warm_seconds']['goal-5'][-2:] = ['0.111', '0.111']
        result = checker.check(manifest, rows)
        failed = [d for d in result['reference_stability'] if not d['pass']]
        self.assertEqual(result['status'], 'INVALID')
        self.assertTrue(all(d['statistic'] == 'p95' for d in failed))

    def test_first_goal_reference_max_min_guard(self):
        manifest, rows = fixture()
        # Same per-block cold distributions: block checks all pass, but each
        # rotation's observations vary across blocks by 1.11.
        for block in range(3):
            group = [r for r in rows if r['role'] == 'reference' and
                     r['block'] == block]
            for rotation, row in enumerate(group):
                row['postload_seconds'] = ['1', '1', '1.11'][
                    (rotation + block) % 3]
        result = checker.check(manifest, rows)
        failed = [d for d in result['reference_stability'] if not d['pass']]
        self.assertEqual(len(failed), 3)
        self.assertTrue(all(d['scope'] == 'first_goal' for d in failed))

    def test_inputs_are_not_mutated(self):
        manifest, rows = fixture()
        original = copy.deepcopy((manifest, rows))
        checker.check(manifest, rows)
        self.assertEqual((manifest, rows), original)


class ValidationTests(unittest.TestCase):
    def invalid(self, manifest, rows):
        result = checker.check(manifest, rows)
        self.assertEqual(result['status'], 'INVALID', result)
        self.assertFalse(result['valid'])
        self.assertTrue(result['errors'])

    def test_missing_extra_duplicate_shuffled_rows(self):
        for mutate in (lambda rows: rows.pop(),
                       lambda rows: rows.append(copy.deepcopy(rows[-1])),
                       lambda rows: rows.__setitem__(
                           4, copy.deepcopy(rows[3])),
                       lambda rows: rows.reverse()):
            manifest, rows = fixture()
            mutate(rows)
            self.invalid(manifest, rows)

    def test_every_required_row_field_missing(self):
        manifest, template = fixture()
        for field in template[3]:
            with self.subTest(field=field):
                rows = copy.deepcopy(template)
                del rows[3][field]
                self.invalid(manifest, rows)

    def test_wrong_identity_each_category(self):
        for key in checker.IDENTITY_KEYS:
            manifest, rows = fixture()
            rows[3]['identities'][key] = digest('wrong')
            self.invalid(manifest, rows)

    def test_manifest_drift_rejects_even_matching_rows(self):
        for key in ('kernel', 'inputs', 'resources', 'instrumentation',
                    'checkpoint', 'outputs', 'source', 'runtime', 'semantics'):
            manifest, rows = fixture()
            manifest['slots'][3]['identities'][key] = digest('wrong')
            rows[3]['identities'][key] = digest('wrong')
            self.invalid(manifest, rows)

    def test_outcomes_flags_and_restore(self):
        changes = {'status': 'started', 'returncode': 1, 'started': False,
                   'interrupted': True, 'timed_out': True, 'oom': True,
                   'semantic_checks': False, 'resource_checks': False,
                   'restore': 'file', 'epoch': 'different', 'active_prefix': 1,
                   'rotation': True, 'first_goal': 'goal-7',
                   'warm_goal_order': ['goal-0'] * 8}
        for key, value in changes.items():
            manifest, rows = fixture()
            rows[3][key] = value
            self.invalid(manifest, rows)
        manifest, rows = fixture()
        rows[5]['restore'] = 'memory'
        self.invalid(manifest, rows)

    def test_invalid_clock_rows(self):
        for value in ('NaN', 'Infinity', '-1', 0, None, True):
            for key in ('parent_seconds', 'postload_seconds', 'warm_seconds'):
                manifest, rows = fixture()
                if key == 'warm_seconds':
                    rows[3][key]['goal-0'][0] = value
                else:
                    rows[3][key] = value
                self.invalid(manifest, rows)

    def test_serial_clock_and_timeout_accounting(self):
        for change in ({'finished_ns': 1}, {'started_ns': 0},
                       {'finished_ns': 10**30}, {'started_ns': True},
                       {'parent_seconds': '101'}, {'postload_seconds': '11'},
                       {'parent_seconds': '90'}):
            manifest, rows = fixture()
            rows[3].update(change)
            self.invalid(manifest, rows)

    def test_wrong_warm_counts_and_goals(self):
        for mutate in (lambda warm: warm['goal-0'].pop(),
                       lambda warm: warm['goal-0'].append('0.1'),
                       lambda warm: warm.pop('goal-0'),
                       lambda warm: warm.update(extra=['0.1'] * 20)):
            manifest, rows = fixture()
            mutate(rows[3]['warm_seconds'])
            self.invalid(manifest, rows)

    def test_manifest_fixed_workload_resources_and_goals(self):
        manifest, rows = fixture()
        manifest['workload']['admitted_rows'] -= 1
        self.invalid(manifest, rows)
        for key, value in (('maxheap_mib', 8192), ('minheap_mib', 0),
                           ('gcthreads', 2), ('gcthreads', True),
                           ('trial_timeout_seconds', 601)):
            manifest, rows = fixture()
            manifest['resources'][key] = value
            self.invalid(manifest, rows)
        manifest, rows = fixture()
        manifest['goals'][-1] = manifest['goals'][0]
        self.invalid(manifest, rows)
        manifest, rows = fixture()
        manifest['slots'][3], manifest['slots'][4] = \
            manifest['slots'][4], manifest['slots'][3]
        rows[3], rows[4] = rows[4], rows[3]
        self.invalid(manifest, rows)

    def test_manifest_provenance_and_checkpoint_states(self):
        manifest, rows = fixture()
        manifest['reference_revision'] = '0' * 40
        self.invalid(manifest, rows)
        manifest, rows = fixture()
        manifest['candidate_revision'] = 'not-a-commit'
        self.invalid(manifest, rows)
        manifest, rows = fixture()
        for slot, row in zip(manifest['slots'], rows):
            if slot['role'] == 'candidate':
                slot['identities']['checkpoint'] = digest('same-state')
                row['identities']['checkpoint'] = digest('same-state')
        self.invalid(manifest, rows)

    def test_kNN_outputs_match_reference_all_states(self):
        manifest, rows = fixture()
        for slot, row in zip(manifest['slots'], rows):
            if slot['role'] == 'candidate' and slot['method'] == 'kNN':
                slot['identities']['outputs'] = digest('wrong output')
                row['identities']['outputs'] = digest('wrong output')
        self.invalid(manifest, rows)


class CLITests(unittest.TestCase):
    def test_json_precision_duplicate_keys_and_nonfinite_literals(self):
        with tempfile.TemporaryDirectory() as root:
            path = Path(root) / 'input.json'
            path.write_text('{"clock": 0.10000000000000000000001}')
            self.assertEqual(checker.load_json(path)['clock'],
                             Decimal('0.10000000000000000000001'))
            for text in ('{"x": 1, "x": 2}', '{"x": NaN}',
                         '{"x": Infinity}'):
                path.write_text(text)
                with self.assertRaises(checker.InvalidEvidence):
                    checker.load_json(path)

    def test_cli_status_and_read_only_completed_recheck(self):
        # Arithmetic checker recheck only; zero-launch driver restart is owned
        # by test_driver, and must additionally preserve every raw receipt.
        with tempfile.TemporaryDirectory() as root:
            root = Path(root)
            manifest, rows = fixture()
            mp, rp = root / 'manifest.json', root / 'rows.json'
            mp.write_text(json.dumps(manifest))
            rp.write_text(json.dumps(rows))
            before = (mp.read_bytes(), rp.read_bytes())
            command = [sys.executable, '-B', str(Path(checker.__file__)),
                       str(mp), str(rp)]
            for _ in range(2):
                result = subprocess.run(command, capture_output=True,
                                        text=True)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(json.loads(result.stdout)['status'], 'PASS')
                self.assertEqual((mp.read_bytes(), rp.read_bytes()), before)
            rows[3]['postload_seconds'] = '2'
            rp.write_text(json.dumps(rows))
            result = subprocess.run(command, capture_output=True, text=True)
            self.assertEqual(result.returncode, 1)
            rows.pop()
            rp.write_text(json.dumps(rows))
            result = subprocess.run(command, capture_output=True, text=True)
            self.assertEqual(result.returncode, 2)


if __name__ == '__main__':
    unittest.main()
