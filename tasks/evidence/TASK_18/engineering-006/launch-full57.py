from pathlib import Path
from datetime import datetime, timezone
import json
import os
HERE = Path(__file__).resolve().parent
A = HERE.parent.parent
MAIN = A.parent.parent
controller = A / '.agent-files/task18-reference-accounting-002/controller.py'
epoch = MAIN / '.agent-files/artifacts/task31/reference-refresh/epochs/task18-engineering-final-006'
assert not (epoch / 'execution.json').exists()
argv = ['/usr/bin/python3.12', '-B', '-u', str(controller), 'run', str(epoch)]
record = dict(pid=os.getpid(), utc=datetime.now(timezone.utc).isoformat(), argv=argv, cwd=str(Path.cwd()), stdout=str(epoch/'run.stdout'), stderr=str(epoch/'run.stderr'))
with (HERE / 'FULL57-LAUNCH.json').open('x') as stream:
    json.dump(record, stream, sort_keys=True, indent=2)
    stream.write('\n')
print(json.dumps(record), flush=True)
stdout = os.open(epoch/'run.stdout', os.O_WRONLY|os.O_CREAT|os.O_EXCL, 0o644)
stderr = os.open(epoch/'run.stderr', os.O_WRONLY|os.O_CREAT|os.O_EXCL, 0o644)
os.dup2(stdout, 1)
os.dup2(stderr, 2)
os.close(stdout)
os.close(stderr)
os.execv(argv[0], argv)
