import os
from pathlib import Path
import subprocess

stage = Path('/tmp/task17-fixed-theory-check-001')
runtime = '/tmp/task17-authority-fix-kernel'
old = (stage / 'old-paths.txt').read_text().splitlines()
new = Path('/tmp/task17-final-load-paths.txt').read_text().splitlines()
if len(old) != len(new):
    raise SystemExit('load path list length mismatch')
cmd = ['bwrap', '--die-with-parent', '--ro-bind', '/', '/', '--bind', '/tmp',
       '/tmp', '--ro-bind', runtime, runtime]
for source, dest in sorted(zip(old, new), key=lambda pair: len(pair[1])):
    cmd += ['--ro-bind', source, dest]
cmd += ['--dev', '/dev', '--chdir', str(stage), '/bin/sh', '-c',
        f'{runtime}/bin/Holmake selftest.uo && '
        f'{runtime}/bin/hol --gcthreads=1 --maxheap=4096 run '
        f'--holstate={runtime}/bin/hol.state selftest']
env = os.environ.copy()
env.update({'HOLDIR':runtime, 'TMPDIR':str(stage),
    'HHDELTA_PATHS':'/tmp/task17-final-load-paths.txt',
    'HHDELTA_THEORIES':('/home/lukasz/work/HOL/worktrees/holyhammer/'
      '.agent-files/tasks/evidence/TASK_07/'
      'population-work-current-candidate-001/qualification/theories.txt')})
with (stage/'run.log').open('w') as log:
    result = subprocess.run(cmd, env=env, stdout=log, stderr=subprocess.STDOUT)
(stage/'status').write_text(str(result.returncode)+'\n')
raise SystemExit(result.returncode)
