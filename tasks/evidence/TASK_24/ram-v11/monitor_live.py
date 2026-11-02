#!/usr/bin/env python3
"""Read-only30s own-run liveness checks, not measured implementation/input.

Journal outside the frozen epoch on RAM to survive persistent disk exhaustion.
Records only sealed completed row metadata; never changes trials or scheduling.
"""
from pathlib import Path
import collections
import json
import os
import shutil
import sys
import time

HERE = Path(__file__).resolve().parent
ROOT = Path('/dev/shm/.agent-files/task24-certification-ram-v11')
JOURNAL = Path('/dev/shm/.agent-files/task24-monitor-v11.jsonl')


def identity(pid):
    try:
        text = Path('/proc/%d/stat' % pid).read_text()
    except (FileNotFoundError, ProcessLookupError):
        return None
    fields = text.rsplit(')', 1)[1].split()
    return None if fields[0] in ('Z', 'X') else fields[19]


def main():
    pid = int((HERE/'resume.pid').read_text())
    born = identity(pid)
    cmd = Path('/proc/%d/cmdline' % pid).read_bytes() if born else b''
    assert not born or str(HERE).encode() in cmd, 'not the owned coordinator'
    seen = {}
    rounds = int(sys.argv[1]) if len(sys.argv) > 1 else 120
    for index in range(rounds):
        for path in (ROOT/'rows').glob('*.done'):
            if path.stem not in seen:
                row = json.loads(path.with_suffix('.json').read_text())
                seen[path.stem] = row['status']
        status = dict(ns=time.monotonic_ns(), pid=pid,
            pid_alive=born is not None and identity(pid) == born,
            statuses=dict(collections.Counter(seen.values())), done=len(seen),
            active_started=len(list((ROOT/'rows').glob('*.started'))),
            persistent_free_bytes=shutil.disk_usage(HERE).free,
            tmpfs_free_bytes=shutil.disk_usage(ROOT).free)
        guard = ROOT/'reference-guard-0.json'
        if guard.exists():
            status['initial_guard'] = json.loads(guard.read_text())['pass_all']
        if (HERE/'run.exit').exists():
            status['exit'] = (HERE/'run.exit').read_text().strip()
        with JOURNAL.open('a') as stream:
            stream.write(json.dumps(status, sort_keys=True)+'\n')
        if index == 0 and status['pid_alive']:
            ready = dict(supervisor_pid=pid, supervisor_start_ticks=born,
                         monitor_pid=os.getpid(),
                         monitor_start_ticks=identity(os.getpid()),
                         monotonic_ns=status['ns'])
            temporary = HERE/'monitor-ready.tmp'
            with temporary.open('x') as stream:
                json.dump(ready, stream, sort_keys=True)
                stream.write('\n')
                stream.flush()
                os.fsync(stream.fileno())
            os.replace(temporary, HERE/'monitor-ready.json')
        if index % 10 == 0 or not status['pid_alive'] or 'exit' in status:
            print(json.dumps(status, sort_keys=True), flush=True)
        if not status['pid_alive'] or 'exit' in status:
            return
        time.sleep(30)


if __name__ == '__main__':
    try:
        main()
    except Exception as error:
        import traceback
        traceback.print_exc()
        Path('/dev/shm/.agent-files/task24-monitor-v11-error.json').write_text(
            json.dumps(dict(error=type(error).__name__+': '+str(error),
                            ns=time.monotonic_ns()))+'\n')
        sys.exit(2)
