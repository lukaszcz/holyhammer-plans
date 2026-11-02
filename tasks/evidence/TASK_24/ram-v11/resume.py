#!/usr/bin/env python3
"""Resume the documented pending schedule; no new epoch or sample retries.

Waits cheaply rather than rehashing gigabytes while observable host contention
is inadmissible. The frozen run.py repeats all admission/identity checks itself.
"""
import json
from pathlib import Path
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
AGENT = HERE.parents[3]
sys.path.insert(0, str(HERE.parent / 'storage-v2/driver'))
import controller as c
import resources
import admission


def readiness(root, expected, policy):
    observed = resources.observe(root)
    c.require(resources.identity(observed) == expected,
              'effective resource identity drift')
    ready, metrics = admission.assess(observed, policy)
    try:
        resources.check(observed, expected)
    except ValueError as error:
        # Temporary memory/headroom shortage is a reason to keep waiting,
        # not an uncaught exception that silently kills the resume manager.
        metrics['resource_rejection'] = str(error)
        ready = False
    return ready, metrics


def main():
    root = AGENT / c.load(HERE / 'freeze.json')['epoch']
    policy = c.load(root / 'controls/admission-policy.json')
    expected = c.load(root / 'controls/resource-identity.json')
    execution = c.load(root / 'execution.json')
    attempts = HERE / 'attempts'
    attempts.mkdir(exist_ok=True)
    with (HERE / 'resume.lock').open('a+b') as lock:
        c.fcntl.flock(lock, c.fcntl.LOCK_EX | c.fcntl.LOCK_NB)
        while time.monotonic_ns() < execution['deadline_ns']:
            ready, metrics = readiness(root, expected, policy)
            with (HERE / 'readiness.jsonl').open('ab') as stream:
                c.append(stream, dict(ns=time.monotonic_ns(), ready=ready,
                                      metrics=metrics))
            if not ready:
                time.sleep(30)
                continue
            number = len(list(attempts.glob('*.exit')))
            stem = attempts / ('run-%03d' % number)
            with Path(str(stem) + '.log').open('xb') as output:
                result = subprocess.run(['/usr/bin/time', '-v', '-o',
                    str(stem) + '.time', sys.executable, '-B',
                    str(HERE / 'run.py'), 'run'], stdout=output,
                    stderr=subprocess.STDOUT)
            Path(str(stem) + '.exit').write_text(str(result.returncode) + '\n')
            if result.returncode == 3:
                time.sleep(30)
                continue
            (HERE / 'run.log').write_bytes(Path(str(stem) + '.log').read_bytes())
            (HERE / 'run.time').write_bytes(Path(str(stem) + '.time').read_bytes())
            (HERE / 'run.exit').write_text(str(result.returncode) + '\n')
            return result.returncode
        (HERE / 'resume-expired.json').write_bytes(c.encode(dict(
            status='INVALID', reason='original epoch deadline expired',
            pending_rows_preserved=True, new_epoch_created=False)))
        (HERE / 'run.exit').write_text('2\n')
        return 2


def entry():
    try:
        status = main()
    except Exception as error:
        import traceback
        traceback.print_exc()
        (HERE / 'manager-error.json').write_bytes(c.encode(dict(
            status='MANAGER_ERROR_PENDING_ROWS_PRESERVED',
            error=type(error).__name__ + ': ' + str(error))))
        (HERE / 'run.exit').write_text('2\n')
        status = 2
    return status


if __name__ == '__main__':
    sys.exit(entry())
