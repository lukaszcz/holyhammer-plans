"""Native-free integration tests for monitor readiness before run.py."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

HERE = Path(__file__).resolve().parent


class MonitorBarrierTests(unittest.TestCase):
    def run_case(self, monitor_mode):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            epoch = root / 'epoch'
            (epoch / 'rows').mkdir(parents=True)
            launcher = (HERE / 'launch_final.py').read_text()
            if monitor_mode == 'timeout':
                launcher = launcher.replace('wait_monitor_ready(timeout=60)',
                                            'wait_monitor_ready(timeout=0.2)')
            (root / 'launch_final.py').write_text(launcher)
            digest = hashlib.sha256((root / 'launch_final.py').read_bytes())
            (root / 'workflow-seal.json').write_text(json.dumps(
                {'launch_final.py': digest.hexdigest()}))
            (root / 'freeze.json').write_text(json.dumps({'epoch': str(epoch)}))
            (root / 'run.py').write_text(
                "from pathlib import Path\n"
                "assert Path('monitor-ready.json').is_file()\n"
                "Path('run-started').write_text('started')\n")
            if monitor_mode == 'real':
                monitor = (HERE / 'monitor_live.py').read_text()
                replacements = {
                    "Path('/dev/shm/.agent-files/task24-certification-ram-v11')":
                        'Path(' + repr(str(epoch)) + ')',
                    "Path('/dev/shm/.agent-files/task24-monitor-v11.jsonl')":
                        'Path(' + repr(str(root / 'monitor.jsonl')) + ')',
                    "Path('/dev/shm/.agent-files/task24-monitor-v11-error.json')":
                        'Path(' + repr(str(root / 'monitor-error.json')) + ')',
                    'time.sleep(30)': 'time.sleep(0.05)',
                }
                for original, replacement in replacements.items():
                    self.assertEqual(monitor.count(original), 1)
                    monitor = monitor.replace(original, replacement)
            elif monitor_mode == 'failure':
                monitor = 'raise RuntimeError("synthetic monitor failure")\n'
            else:
                monitor = 'import time\ntime.sleep(1)\n'
            (root / 'monitor_live.py').write_text(monitor)
            scope = (HERE / 'final_scope.sh').read_text()
            start = scope.index('D=')
            end = scope.index('\n', start)
            scope = scope[:start] + 'D=' + str(root) + scope[end:]
            script = root / 'scope.sh'
            script.write_text(scope)
            result = subprocess.run(['/bin/bash', str(script)], cwd=root,
                                    capture_output=True, text=True, timeout=10)
            return (result.returncode, (root / 'run-started').exists(),
                    (root / 'monitor-ready.json').exists(),
                    (root / 'supervisor-error.json').exists())

    def test_real_monitor_is_ready_before_run(self):
        self.assertEqual(self.run_case('real'), (0, True, True, False))

    def test_monitor_failure_prevents_run(self):
        code, started, ready, error = self.run_case('failure')
        self.assertNotEqual(code, 0)
        self.assertFalse(started)
        self.assertFalse(ready)
        self.assertTrue(error)

    def test_monitor_timeout_prevents_run(self):
        code, started, ready, error = self.run_case('timeout')
        self.assertNotEqual(code, 0)
        self.assertFalse(started)
        self.assertFalse(ready)
        self.assertTrue(error)


if __name__ == '__main__':
    unittest.main()
