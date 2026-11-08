"""Synthetic finalization checks; no native calls or subprocesses."""
from pathlib import Path
import copy
import importlib.util
import unittest
from unittest.mock import patch

HERE = Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location(
    'corrected_runner', HERE / 'run.corrected.py')
RUNNER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(RUNNER)


class FinalizationTests(unittest.TestCase):
    def finish(self, native=0, source_error=None, runtime_error=None):
        events = []
        records = {}

        def verify():
            events.append('guard')
            if source_error:
                raise source_error

        def pin(path):
            events.append('runtime-pin')
            if runtime_error:
                raise runtime_error
            return {'path': str(path), 'sha256': 'synthetic'}

        def put(path, value):
            events.append(path.name)
            records[path.name] = copy.deepcopy(value)

        with patch.object(RUNNER, 'verify_source', verify), \
             patch.object(RUNNER, 'pin', pin), \
             patch.object(RUNNER, 'put', put), \
             patch.object(RUNNER.subprocess, 'run') as native_call, \
             patch.object(RUNNER.subprocess, 'check_output') as source_call:
            result = RUNNER.finish_phase('integration', {'exit': native},
                {'grant': 'grant', 'started_ns': 1}, {'runtime10': ['heap']})
            native_call.assert_not_called()
            source_call.assert_not_called()
        return result, records, events

    def test_post_source_failure_cannot_publish_zero(self):
        result, records, events = self.finish(
            source_error=AssertionError('source drift'))
        self.assertEqual(result['native_exit'], 0)
        self.assertNotEqual(result['exit'], 0)
        self.assertFalse(result['completed'])
        self.assertEqual(result['postguard']['error'], 'AssertionError')
        self.assertEqual(events, ['guard', 'integration.result.json'])
        self.assertEqual(records['integration.result.json'], result)

    def test_native_failure_is_preserved(self):
        result, records, events = self.finish(native=7)
        self.assertEqual(result['native_exit'], 7)
        self.assertEqual(result['exit'], 7)
        self.assertFalse(result['completed'])
        self.assertTrue(result['postguard']['ok'])
        self.assertNotIn('runtime-final.json', records)

    def test_runtime_final_failure_cannot_publish_zero(self):
        result, records, events = self.finish(
            runtime_error=OSError('runtime pin failure'))
        self.assertEqual(result['native_exit'], 0)
        self.assertEqual(result['exit'], 1)
        self.assertFalse(result['completed'])
        self.assertEqual(result['postguard']['error'], 'OSError')
        self.assertNotIn('runtime-final.json', records)

    def test_success_published_only_after_guard_and_runtime(self):
        result, records, events = self.finish()
        self.assertEqual(events, ['guard', 'runtime-pin',
            'runtime-final.json', 'integration.result.json'])
        self.assertEqual(result['native_exit'], 0)
        self.assertEqual(result['exit'], 0)
        self.assertIs(result['completed'], True)
        self.assertTrue(result['postguard']['ok'])

    def test_native_failure_and_guard_failure_keep_native_exit(self):
        result, records, events = self.finish(native=9,
            source_error=AssertionError('source drift'))
        self.assertEqual(result['exit'], 9)
        self.assertEqual(result['native_exit'], 9)
        self.assertFalse(result['postguard']['ok'])
        self.assertFalse(result['completed'])

    def test_prerequisites_reject_legacy_and_failed_receipts(self):
        invalid = [{'exit': 0}, {'exit': 0, 'completed': False},
            {'exit': 1, 'completed': True}, {'exit': 0, 'completed': 1}]
        for record in invalid:
            with self.subTest(record=record), \
                 patch.object(RUNNER, 'read', return_value=record):
                with self.assertRaises(AssertionError):
                    RUNNER.require_completed(['prior'])
        with patch.object(RUNNER, 'read',
                return_value={'exit': 0, 'completed': True}):
            RUNNER.require_completed(['prior'])


if __name__ == '__main__':
    unittest.main(verbosity=2)
