"""Narrow final-supervision tests; mocks only, never native/validator processes."""
import hashlib
import json
from pathlib import Path
from types import SimpleNamespace
import tempfile
import unittest
from unittest import mock
import launch_final as launch


class SupervisionTests(unittest.TestCase):
    def fixture(self, tmp):
        here = Path(tmp)
        root = here/'epoch'
        (root/'rows').mkdir(parents=True)
        (here/'freeze.json').write_text(json.dumps({'epoch': str(root)}))
        (here/'workflow-seal.json').write_text(json.dumps({
            'launch_final.py': hashlib.sha256(
                Path(launch.__file__).read_bytes()).hexdigest()}))
        return here, root

    def test_terminal_zero_or_two_never_calls_manager(self):
        for code in (0, 2):
            with self.subTest(code=code), tempfile.TemporaryDirectory() as tmp:
                here, _ = self.fixture(tmp)
                def child(argv, **kwargs):
                    Path(argv[3]).write_text('mock resource receipt\n')
                    self.assertEqual(Path(argv[6]).name, 'run.py')
                    self.assertEqual(argv[7:], ['run'])
                    return SimpleNamespace(returncode=code)
                with mock.patch.object(launch, 'HERE', here), \
                        mock.patch.object(launch, 'wait_monitor_ready'), \
                        mock.patch.object(launch.subprocess, 'run',
                                          side_effect=child) as run:
                    self.assertEqual(launch.main(), code)
                    self.assertEqual(run.call_count, 1)
                self.assertEqual((here/'run.exit').read_text(), str(code)+'\n')

    def test_only_three_delegates_to_existing_same_deadline_manager(self):
        with tempfile.TemporaryDirectory() as tmp:
            here, _ = self.fixture(tmp)
            calls = []
            def child(argv, **kwargs):
                name = Path(argv[6]).name
                calls.append(name)
                Path(argv[3]).write_text('mock resource receipt\n')
                if name == 'run.py':
                    return SimpleNamespace(returncode=3)
                (here/'run.exit').write_text('0\n')
                return SimpleNamespace(returncode=0)
            with mock.patch.object(launch, 'HERE', here), \
                    mock.patch.object(launch, 'wait_monitor_ready'), \
                    mock.patch.object(launch.subprocess, 'run',
                                      side_effect=child):
                self.assertEqual(launch.main(), 0)
            self.assertEqual(calls, ['run.py', 'resume.py'])

    def test_dead_or_reused_monitor_is_rejected(self):
        for state, ticks in (('Z', 'monitor-born'), ('S', 'other-born')):
            with self.subTest(state=state), tempfile.TemporaryDirectory() as tmp:
                here = Path(tmp)
                (here/'monitor-ready.json').write_text(json.dumps(dict(
                    supervisor_pid=123, supervisor_start_ticks='supervisor-born',
                    monitor_pid=456, monitor_start_ticks='monitor-born')))
                def identity(pid):
                    return ('S', 'supervisor-born') if pid == 123 else (state, ticks)
                with mock.patch.object(launch, 'HERE', here), \
                        mock.patch.object(launch.os, 'getpid', return_value=123), \
                        mock.patch.object(launch, 'process_identity', side_effect=identity):
                    with self.assertRaises(AssertionError):
                        launch.wait_monitor_ready(timeout=1)

    def test_existing_execution_is_refused_before_any_subprocess(self):
        with tempfile.TemporaryDirectory() as tmp:
            here, root = self.fixture(tmp)
            (root/'execution.json').write_text('{}\n')
            with mock.patch.object(launch, 'HERE', here), \
                    mock.patch.object(launch, 'wait_monitor_ready'), \
                    mock.patch.object(launch.subprocess, 'run') as run:
                with self.assertRaisesRegex(AssertionError, 'never reset'):
                    launch.main()
                run.assert_not_called()
            self.assertFalse((here/'resume.pid').exists())


if __name__ == '__main__':
    unittest.main()
