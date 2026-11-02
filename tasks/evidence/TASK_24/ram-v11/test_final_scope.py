"""Exercise final-scope process coordination without launching benchmarks."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

HERE = Path(__file__).resolve().parent


class FinalScopeTests(unittest.TestCase):
    def run_wrapper(self, monitor_status):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            bin_dir = root / 'bin'
            bin_dir.mkdir()
            shim = bin_dir / 'python3'
            shim.write_text('''#!/bin/bash
shift
[[ "$1" == "$PWD/"* ]] || exit 98
case "${1##*/}" in
  launch_final.py)
    : > resume.pid
    sleep 0.2
    printf '%s\\n' "$$" > resume.pid; sleep 0.3; touch run.exit; exit 0 ;;
  monitor_live.py)
    [[ $(cat resume.pid) =~ ^[1-9][0-9]*$ ]] || exit 7
    if [[ "$FAKE_MONITOR_STATUS" == early ]]; then exit 0; fi
    if [[ "$FAKE_MONITOR_STATUS" != 0 ]]; then exit "$FAKE_MONITOR_STATUS"; fi
    while [[ ! -f run.exit ]]; do sleep 0.02; done
    exit 0 ;;
  *) exit 99 ;;
esac
''')
            shim.chmod(0o755)
            source = (HERE / 'final_scope.sh').read_text()
            start = source.index('D=')
            end = source.index('\n', start)
            script = root / 'final_scope.sh'
            script.write_text(source[:start] + 'D=' + str(root) + source[end:])
            env = dict(os.environ, PATH=str(bin_dir) + ':' + os.environ['PATH'],
                       FAKE_MONITOR_STATUS=str(monitor_status))
            process = subprocess.run(['/bin/bash', str(script)], env=env,
                                     timeout=10, capture_output=True, text=True)
            monitor = (root / 'monitor.exit').read_text().strip()
            marker = root / 'final-scope-error.txt'
            error = marker.read_text() if marker.exists() else None
            return process.returncode, monitor, error

    def test_successful_monitor_and_supervisor(self):
        self.assertEqual(self.run_wrapper(0), (0, '0', None))

    def test_monitor_failure_is_recorded(self):
        code, monitor, marker = self.run_wrapper(2)
        self.assertEqual(code, 2)
        self.assertEqual(monitor, '2')
        self.assertEqual(marker.strip(), 'MONITOR_EXITED_EARLY')

    def test_early_successful_monitor_exit_is_recorded(self):
        code, monitor, marker = self.run_wrapper('early')
        self.assertEqual(code, 2)
        self.assertEqual(monitor, '0')
        self.assertEqual(marker.strip(), 'MONITOR_EXITED_EARLY')


if __name__ == '__main__':
    unittest.main()
