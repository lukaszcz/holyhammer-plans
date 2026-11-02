"""Synthetic admission/early-stop tests only; zero HOL observations."""
import copy
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / 'storage-v2/driver'))
import checker
import controller as c
import resources
import test_checker
import admission
import run as retest

POLICY = dict(io_avg10_max='1.0', cpu_avg10_max='10.0',
              io_metric='effective-cgroup-some-avg10',
              admission_free_bytes=8 * 1024**3,
              consecutive_observations=2, poll_seconds=5,
              max_wait_seconds=300)


def observation(io='0.0', cpu='0.0', load='8.0', free=20 * 1024**3):
    return dict(cgroup='0::/scope',
                usage={'/sys/fs/cgroup/io.pressure': 'some avg10=' + io,
                       '/sys/fs/cgroup/scope/io.pressure': 'some avg10=' + io,
                       '/sys/fs/cgroup/cpu.pressure': 'some avg10=' + cpu},
                loadavg=load + ' 8 8 1/100 1', free_disk_bytes=free)


class AdmissionTests(unittest.TestCase):
    def setUp(self):
        identity = mock.patch.object(resources, 'identity', return_value={})
        identity.start()
        self.addCleanup(identity.stop)

    def test_all_thresholds_are_inclusive_and_independent(self):
        self.assertTrue(admission.assess(observation(io='1.0', cpu='10.0',
            load='16', free=8 * 1024**3), POLICY)[0])
        for obs in (observation(io='1.01'), observation(cpu='10.01'),
                    observation(free=8*1024**3-1)):
            self.assertFalse(admission.assess(obs, POLICY)[0])

    def test_pressure_visibility_is_not_invented(self):
        obs = observation()
        del obs['usage']['/sys/fs/cgroup/io.pressure']
        with self.assertRaisesRegex(ValueError, 'unavailable'):
            admission.assess(obs, POLICY)

    def test_two_consecutive_observations_reset_after_noise(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            (root/'controls').mkdir()
            c.put(root/'controls/resource-identity.json', {})
            samples = iter([observation(), observation(io='2'),
                            observation(), observation()])
            now = [0]
            records = []

            def sleep(seconds):
                now[0] += seconds * 10**9

            with mock.patch.object(resources, 'check', side_effect=lambda x,y:x):
                admission.wait(root, 'slot-000', POLICY, 1000 * 10**9,
                    records.append, observe=lambda _: next(samples),
                    clock=lambda: now[0], sleep=sleep)
            self.assertEqual([x['consecutive'] for x in records], [1,0,1,2])
            self.assertEqual(now[0], 15 * 10**9)
            self.assertFalse((root/'rows').exists())

    def test_pause_before_any_started_receipt(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            (root/'controls').mkdir()
            c.put(root/'controls/resource-identity.json', {})
            now = [0]

            def sleep(seconds):
                now[0] += seconds * 10**9

            with mock.patch.object(resources, 'check', side_effect=lambda x,y:x):
                with self.assertRaises(admission.Paused):
                    admission.wait(root, 'slot-000', POLICY, 1000 * 10**9,
                        lambda _: None, observe=lambda _: observation(io='2'),
                        clock=lambda: now[0], sleep=sleep)
            self.assertLessEqual(now[0], 300 * 10**9)
            self.assertFalse((root/'rows').exists())

    def test_delayed_good_observation_cannot_admit_after_deadline(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            (root/'controls').mkdir()
            c.put(root/'controls/resource-identity.json', {})
            now = [0]
            calls = [0]

            def observe(_):
                calls[0] += 1
                if calls[0] == 2:
                    now[0] = 11 * 10**9
                return observation()

            def sleep(seconds):
                now[0] += seconds * 10**9

            with mock.patch.object(resources, 'check', side_effect=lambda x,y:x):
                with self.assertRaisesRegex(admission.Paused, 'deadline'):
                    admission.wait(root, 'slot-000', POLICY, 10 * 10**9,
                        lambda _: None, observe=observe,
                        clock=lambda: now[0], sleep=sleep)
            self.assertFalse((root/'rows').exists())

    def test_temporary_headroom_shortage_resets_streak_not_epoch(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            (root/'controls').mkdir()
            c.put(root/'controls/resource-identity.json', {})
            records = []
            now = [0]

            def sleep(seconds):
                now[0] += seconds * 10**9

            with mock.patch.object(resources, 'check', side_effect=[
                    ValueError('less than 8 GiB MemAvailable'), {}, {}]):
                admission.wait(root, 'slot-000', POLICY, 1000 * 10**9,
                    records.append, observe=lambda _: observation(),
                    clock=lambda: now[0], sleep=sleep)
            self.assertEqual([x['consecutive'] for x in records], [0, 1, 2])
            self.assertIn('resource_rejection', records[0]['metrics'])
            self.assertFalse((root/'rows').exists())

    def test_resource_identity_drift_is_not_waited_away(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            (root/'controls').mkdir()
            c.put(root/'controls/resource-identity.json', {})
            with mock.patch.object(resources, 'identity',
                    return_value={'changed': True}):
                with self.assertRaisesRegex(ValueError, 'identity drift'):
                    admission.wait(root, 'slot-000', POLICY, 1000 * 10**9,
                        lambda _: None, observe=lambda _: observation())


class GuardTests(unittest.TestCase):
    def setUp(self):
        _, rows = test_checker.fixture()
        self.refs = [r for r in rows if r['role'] == 'reference']

    def test_first_block_stable_and_exact_threshold(self):
        rows = copy.deepcopy(self.refs[:8])
        self.assertTrue(admission.guards(rows)['pass_all'])
        rows[0]['parent_seconds'] = '11'
        self.assertTrue(admission.guards(rows)['pass_all'])
        rows[0]['parent_seconds'] = '11.00000000000000000001'
        self.assertFalse(admission.guards(rows)['pass_all'])

    def test_midpoint_uses_the_frozen_pair_controls(self):
        result = admission.guards(self.refs[:16])
        self.assertEqual(len(result['decisions']), 36)
        expected = [d for d in checker._stability(self.refs,
                    list(self.refs[0]['warm_seconds'])) if
                    d['scope'] == 'block_pair' and d['blocks'] == [0,1]]
        actual = [d for d in result['decisions'] if d['scope']=='block_pair']
        self.assertEqual(actual, expected)

    def test_slow_reference_is_stopped_not_removed(self):
        rows = copy.deepcopy(self.refs[:16])
        rows[8]['postload_seconds'] = '3'
        result = admission.guards(rows)
        self.assertFalse(result['pass_all'])
        self.assertEqual(len(rows), 16)
        self.assertEqual(rows[8]['postload_seconds'], '3')

    def test_requires_complete_blocks(self):
        with self.assertRaisesRegex(ValueError, 'whole reference blocks'):
            admission.guards(self.refs[:7])

    def test_three_blocks_agree_with_final_reference_validity(self):
        for rotation in range(8):
            rows = copy.deepcopy(self.refs)
            rows[16+rotation]['parent_seconds'] = '12'
            final = checker._stability(rows, list(rows[0]['warm_seconds']))
            self.assertEqual(admission.guards(rows)['pass_all'],
                             all(d['pass'] for d in final))
        self.assertTrue(admission.guards(self.refs)['pass_all'])


class CoordinatorTests(unittest.TestCase):
    def test_outer_verification_defers_transient_memory_to_admission(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            (root/'controls').mkdir()
            c.put(root/'controls/resource-identity.json', {})
            obs = dict(observation(), available_memory_bytes=0)
            with mock.patch.object(resources, 'observe', return_value=obs), \
                    mock.patch.object(resources, 'identity', return_value={}), \
                    mock.patch.object(resources, 'check') as check:
                self.assertEqual(retest.observe_identity(root), obs)
                check.assert_not_called()

    def test_outer_verification_never_defers_identity_drift(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            (root/'controls').mkdir()
            c.put(root/'controls/resource-identity.json', {})
            with mock.patch.object(resources, 'observe',
                                   return_value=observation()), \
                    mock.patch.object(resources, 'identity',
                                      return_value={'changed': True}):
                with self.assertRaisesRegex(ValueError, 'identity drift'):
                    retest.observe_identity(root)

    def test_admission_precedes_unchanged_raw_slot_function(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            (root/'controls').mkdir()
            c.put(root/'controls/admission-policy.json', POLICY)
            c.put(root/'controls/native-root-layout.json', {})
            order = []
            slot = dict(slot_id='slot-008', role='candidate')

            def native(*args):
                order.append('raw slot function')
                return dict(status='invalid')

            def outer(_):
                c.run_slot(root, {}, slot, 1000)
                return dict(report=dict(status='INVALID'))

            with mock.patch.object(c, 'run_slot', side_effect=native) as raw, \
                    mock.patch.object(c, 'run', side_effect=outer), \
                    mock.patch.object(retest, 'collect_reference_rows',
                                      return_value=[]), \
                    mock.patch.object(admission, 'wait', side_effect=lambda
                                      *a: order.append('admission')), \
                    mock.patch.object(retest.native_root, 'verify',
                                      side_effect=lambda *a: order.append(
                                          'native layout')):
                retest.coordinated(root, {})
                self.assertIs(c.run_slot, raw)
            self.assertEqual(order, ['admission', 'native layout',
                                     'raw slot function', 'native layout'])

    def test_restart_cannot_skip_unpublished_initial_reference_guard(self):
        _, rows = test_checker.fixture()
        refs = [r for r in rows if r['role']=='reference'][:8]
        refs[0]['parent_seconds'] = '20'
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            (root/'controls').mkdir()
            c.put(root/'controls/admission-policy.json', POLICY)
            with mock.patch.object(retest, 'collect_reference_rows',
                                   return_value=refs), \
                    mock.patch.object(c, 'run') as collector:
                with self.assertRaisesRegex(retest.ReferenceStopped,
                                            'recovered reference'):
                    retest.coordinated(root, {})
                collector.assert_not_called()
            self.assertFalse(c.load(root/'reference-guard-0.json')['pass_all'])
            self.assertTrue((root/'reference-stop.json').exists())
            self.assertFalse((root/'rows').exists())

    def test_unexpected_coordinator_failure_cannot_silently_resume(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            c.put(root/'execution.json', {'synthetic': True})
            with mock.patch.object(sys, 'argv', ['run.py', 'run']), \
                    mock.patch.object(retest, 'verify',
                                      return_value=(root, {}, {})), \
                    mock.patch.object(retest, 'coordinated',
                                      side_effect=ValueError('identity drift')):
                self.assertEqual(retest.main(), 2)
            self.assertEqual(c.load(root/'coordinator-stop.json')['error'],
                             'identity drift')
            (root/'controls').mkdir()
            c.put(root/'controls/admission-policy.json', POLICY)
            with mock.patch.object(retest, 'collect_reference_rows',
                                   return_value=[]):
                with self.assertRaisesRegex(ValueError, 'already stopped'):
                    retest.coordinated(root, {})

    def test_pause_does_not_call_raw_slot_function(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            (root/'controls').mkdir()
            c.put(root/'controls/admission-policy.json', POLICY)

            def outer(_):
                return c.run_slot(root, {}, dict(slot_id='slot-000'), 1000)

            with mock.patch.object(c, 'run_slot') as raw, \
                    mock.patch.object(c, 'run', side_effect=outer), \
                    mock.patch.object(retest, 'collect_reference_rows',
                                      return_value=[]), \
                    mock.patch.object(admission, 'wait',
                                      side_effect=admission.Paused('wait')):
                with self.assertRaises(admission.Paused):
                    retest.coordinated(root, {})
                raw.assert_not_called()
                self.assertIs(c.run_slot, raw)


if __name__ == '__main__':
    unittest.main()
