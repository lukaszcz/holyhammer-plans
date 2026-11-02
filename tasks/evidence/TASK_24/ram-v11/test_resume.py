"""Operational watcher regressions; do not change frozen trial source/tests."""
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / 'storage-v2/driver'))
import resources
import resume
from test_retest import observation, POLICY


class WatcherTests(unittest.TestCase):
    def test_transient_memory_shortage_waits_instead_of_dying(self):
        with mock.patch.object(resources, 'observe',
                               return_value=observation()), \
                mock.patch.object(resources, 'identity', return_value={}), \
                mock.patch.object(resources, 'check',
                    side_effect=ValueError('less than 8 GiB MemAvailable')):
            ready, metrics = resume.readiness(HERE, {}, POLICY)
        self.assertFalse(ready)
        self.assertEqual(metrics['resource_rejection'],
                         'less than 8 GiB MemAvailable')

    def test_unexpected_error_publishes_terminal_marker_for_monitor(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            with mock.patch.object(resume, 'HERE', root), \
                    mock.patch.object(resume, 'main',
                        side_effect=RuntimeError('synthetic watcher failure')):
                self.assertEqual(resume.entry(), 2)
            self.assertEqual((root/'run.exit').read_text(), '2\n')
            self.assertTrue((root/'manager-error.json').exists())

    def test_identity_drift_is_still_fatal(self):
        with mock.patch.object(resources, 'observe',
                               return_value=observation()), \
                mock.patch.object(resources, 'identity',
                                  return_value={'changed': True}):
            with self.assertRaisesRegex(ValueError, 'identity drift'):
                resume.readiness(HERE, {}, POLICY)


if __name__ == '__main__':
    unittest.main()
