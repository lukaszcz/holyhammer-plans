"""Exercise the real monitor's supervisor command-line identity check."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest

HERE = Path(__file__).resolve().parent


class MonitorIdentityTests(unittest.TestCase):
    def exercise(self, absolute):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            epoch = root / 'epoch'
            (epoch / 'rows').mkdir(parents=True)
            journal = root / 'monitor.jsonl'
            error = root / 'monitor-error.json'
            monitor = (HERE / 'monitor_live.py').read_text()
            for target in (
                'task24-certification-ram-v11', 'task24-monitor-v11.jsonl',
                'task24-monitor-v11-error.json', 'time.sleep(30)'):
                self.assertEqual(monitor.count(target), 1)
            monitor = monitor.replace(
                "Path('/dev/shm/.agent-files/task24-certification-ram-v11')",
                'Path(' + repr(str(epoch)) + ')')
            monitor = monitor.replace(
                "Path('/dev/shm/.agent-files/task24-monitor-v11.jsonl')",
                'Path(' + repr(str(journal)) + ')')
            monitor = monitor.replace(
                "Path('/dev/shm/.agent-files/task24-monitor-v11-error.json')",
                'Path(' + repr(str(error)) + ')')
            monitor = monitor.replace('time.sleep(30)', 'time.sleep(0.01)')
            (root / 'monitor_live.py').write_text(monitor)
            supervisor = root / 'launch_final.py'
            supervisor.write_text(
                "import os, time\nfrom pathlib import Path\n"
                "Path('resume.pid').write_text(str(os.getpid()))\n"
                "time.sleep(10)\n")
            argument = str(supervisor) if absolute else supervisor.name
            process = subprocess.Popen([sys.executable, '-B', argument],
                                       cwd=root)
            try:
                deadline = time.monotonic() + 5
                while not (root / 'resume.pid').exists():
                    self.assertIsNone(process.poll())
                    self.assertLess(time.monotonic(), deadline)
                    time.sleep(0.01)
                result = subprocess.run(
                    [sys.executable, '-B', str(root / 'monitor_live.py'), '1'],
                    cwd=root, capture_output=True, text=True, timeout=5)
                if absolute:
                    self.assertEqual(result.returncode, 0, result.stderr)
                    record = json.loads(journal.read_text().splitlines()[0])
                    self.assertTrue(record['pid_alive'])
                    self.assertFalse(error.exists())
                else:
                    self.assertEqual(result.returncode, 2)
                    self.assertIn('not the owned coordinator',
                                  json.loads(error.read_text())['error'])
                    self.assertFalse(journal.exists())
            finally:
                process.terminate()
                process.wait(timeout=5)

    def test_absolute_supervisor_is_observed(self):
        self.exercise(True)

    def test_relative_supervisor_reproduces_identity_failure(self):
        self.exercise(False)


if __name__ == '__main__':
    unittest.main()
