#!/usr/bin/env python3
"""One final cohort: initial run, then ONLY exit3's same-deadline manager."""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent


def attempt(script, stem, extra=()):
    with Path(str(stem)+'.log').open('xb') as stream:
        result = subprocess.run(['/usr/bin/time', '-v', '-o',
            str(stem)+'.time', sys.executable, '-B', str(HERE/script), *extra],
            stdout=stream, stderr=subprocess.STDOUT)
    Path(str(stem)+'.exit').write_text(str(result.returncode)+'\n')
    return result.returncode


def process_identity(pid):
    fields = Path('/proc/%d/stat' % pid).read_text().rsplit(')', 1)[1].split()
    return fields[0], fields[19]


def wait_monitor_ready(timeout=60):
    """Require a live monitor receipt before starting the final workflow."""
    deadline = time.monotonic() + timeout
    own = os.getpid()
    _, born = process_identity(own)
    ready = HERE/'monitor-ready.json'
    while time.monotonic() < deadline:
        if (HERE/'final-scope-error.txt').exists():
            raise RuntimeError('monitor failed before final launch')
        if ready.exists():
            receipt = json.loads(ready.read_text())
            assert receipt['supervisor_pid'] == own
            assert receipt['supervisor_start_ticks'] == born
            monitor_pid = receipt['monitor_pid']
            assert isinstance(monitor_pid, int) and monitor_pid > 0
            state, ticks = process_identity(monitor_pid)
            assert state not in ('Z', 'X'), 'monitor is not live'
            assert ticks == receipt['monitor_start_ticks'], 'monitor PID reused'
            return
        time.sleep(0.05)
    raise RuntimeError('monitor readiness timeout')


def main():
    seal = json.loads((HERE/'workflow-seal.json').read_text())
    assert seal['launch_final.py'] == hashlib.sha256(
        Path(__file__).read_bytes()).hexdigest(), 'unsealed supervisor'
    root = Path(json.loads((HERE/'freeze.json').read_text())['epoch'])
    assert not (root/'execution.json').exists(), 'never reset an execution'
    assert not list((root/'rows').iterdir()), 'never restart this supervisor'
    assert not (HERE/'run.exit').exists(), 'already terminal'
    with (HERE/'supervisor.lock').open('a+b') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        with (HERE/'resume.pid').open('x') as stream:
            stream.write(str(os.getpid())+'\n')
        wait_monitor_ready()
        code = attempt('run.py', HERE/'initial-run', ('run',))
        if code == 3:
            code = attempt('resume.py', HERE/'manager')
            assert (HERE/'run.exit').read_text().strip() == str(code), (
                'manager terminal receipt missing/disagrees')
        else:
            shutil.copyfile(HERE/'initial-run.log', HERE/'run.log')
            shutil.copyfile(HERE/'initial-run.time', HERE/'run.time')
            (HERE/'run.exit').write_text(str(code)+'\n')
        (HERE/'supervisor.exit').write_text(str(code)+'\n')
        return code


if __name__ == '__main__':
    try:
        status = main()
    except Exception as error:
        import traceback
        traceback.print_exc()
        path = HERE/'supervisor-error.json'
        if not path.exists():
            path.write_text(json.dumps(dict(pid=os.getpid(),
                status='SUPERVISOR_ERROR_NO_RETRY',
                error=type(error).__name__+': '+str(error)))+'\n')
        status = 2
    sys.exit(status)
