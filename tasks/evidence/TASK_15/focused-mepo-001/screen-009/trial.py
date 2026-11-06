import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import threading
import time

phase, state, rotation, slot = sys.argv[1:]
root = Path(__file__).resolve().parent
out = root / slot
out.mkdir(parents=True, exist_ok=False)
argv = ['unshare', '--user', '--map-root-user', '--mount', '--propagation',
        'private', str(root.parent / 'profile.sh'), phase, state, rotation]
(out / 'command.json').write_text(json.dumps(argv, indent=2) + '\n')
clock = time.get_clock_info('monotonic')
started = time.monotonic()
first_at = post_at = None
preload = None
markers = {"start": 0, "preload": 0, "posttheory": 0}
marked = False
timed_out = threading.Event()
with (out / 'output.log').open('w') as log:
    process = subprocess.Popen(argv, stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT, text=True, bufsize=1, start_new_session=True)
    def timeout():
        timed_out.set()
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
    timer = threading.Timer(600, timeout)
    timer.start()
    try:
        for line in process.stdout:
            log.write(line)
            if line == 'TASK12_START\n':
                started = time.monotonic()
                markers['start'] += 1
                marked = True
            elif line.startswith('TASK12_PRELOAD\t'):
                markers['preload'] += 1
                preload = float(line.split('\t')[1].replace('~', '-'))
            elif line == 'TASK12_POSTTHEORY\n':
                markers['posttheory'] += 1
                post_at = time.monotonic()
            elif line.startswith('TASK12_RESULT\tfirst\t'):
                first_at = time.monotonic()
        code = process.wait()
    finally:
        timer.cancel()
        timer.join()
        if process.poll() is None:
            os.killpg(process.pid, signal.SIGKILL)
            process.wait()
finished = time.monotonic()
result = {'exit': code, 'timed_out': timed_out.is_set(),
          'start_marker': marked, 'markers': markers, 'started_at': started, 'first_at': first_at,
          'finished_at': finished, 'elapsed': finished - started,
          'process_first': None if first_at is None else first_at - started,
          'charged_postload': None if post_at is None or first_at is None or preload is None else
              first_at - post_at + preload,
          'clock': {'implementation': clock.implementation,
                    'monotonic': clock.monotonic,
                    'adjustable': clock.adjustable,
                    'resolution': clock.resolution}}
(out / 'result.json').write_text(json.dumps(result, indent=2) + '\n')
print(slot, json.dumps(result), flush=True)
raise SystemExit(code or int(timed_out.is_set()) or int(any(n != 1 for n in markers.values())))
