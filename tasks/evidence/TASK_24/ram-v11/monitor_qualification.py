#!/usr/bin/env python3
"""Independent30s watcher for one owned qualification-attempt wrapper PID."""
import hashlib
import json
import os
from pathlib import Path
import sys
import time

pid = int(sys.argv[1])
exit_path = Path(sys.argv[2]).resolve()
output = Path(sys.argv[3])
root = Path('/dev/shm/.agent-files/task24-qualification-ram-v11')
here = Path(__file__).resolve().parent


def identity():
    try:
        data = (Path('/proc')/str(pid)/'stat').read_text()
        fields = data.rsplit(')', 1)[1].split()
        return dict(state=fields[0], start_ticks=fields[19])
    except (FileNotFoundError, ProcessLookupError):
        return None


original = identity()
with output.open('x') as stream:
    while True:
        current = identity()
        same = (original is not None and current is not None and
                current['start_ticks'] == original['start_ticks'])
        done = exit_path.exists()
        value = dict(monotonic_ns=time.monotonic_ns(), owned_pid=pid,
            identity=current, same_owned_process=same,
            observer_sha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
            row_done=len(list((root/'rows').glob('*.done'))),
            qualification_pass=(here/'qualification-result.json').exists(),
            qualification_stop=(here/'qualification-stop.json').exists(),
            attempt_exit=exit_path.read_text().strip() if done else None)
        stream.write(json.dumps(value, sort_keys=True)+'\n')
        stream.flush()
        os.fsync(stream.fileno())
        if done or not same or current['state'] == 'Z':
            break
        time.sleep(30)
