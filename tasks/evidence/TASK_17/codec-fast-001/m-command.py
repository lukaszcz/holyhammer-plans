import os
from pathlib import Path
import subprocess

workspace = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
source = workspace / '.agent-files/task17-current'
evidence = workspace / '.agent-files/tasks/evidence/TASK_17/codec-fast-001'
runtime = '/tmp/task17-authority-fix-kernel'
old = Path('/tmp/task17-fixed-theory-check-001/old-paths.txt').read_text().splitlines()
new = (evidence/'load-paths.txt').read_text().splitlines()
if len(old) != len(new):
    raise SystemExit('load path list length mismatch')
cmd = ['bwrap', '--die-with-parent', '--ro-bind', '/', '/', '--bind', '/tmp',
       '/tmp', '--ro-bind', runtime, runtime]
for prior, current in sorted(zip(old,new), key=lambda pair: len(pair[1])):
    cmd += ['--ro-bind', prior, current]
cmd += ['--bind', '/tmp/task17-final-perf-001/reference',
        runtime + '/src/AI/machine_learning/reference']
cmd += ['--dev', '/dev', '--chdir', str(source),
        str(source/'src/holyhammer/delta-persistence-bench/run.sh')]
env = os.environ.copy()
env.update({'HOLDIR':runtime, 'HH17_N':'8192',
    'HH17_EVIDENCE_ROOT':'/tmp/task17-codec-fast-perf-001',
    'HHDELTA_INPUT':str(workspace/'.agent-files/tasks/evidence/TASK_10/current-delta-001'),
    'HHDELTA_PATHS':str(evidence/'load-paths.txt'),
    'HHDELTA_THEORIES':str(workspace/'.agent-files/tasks/evidence/TASK_07/'
      'population-work-current-candidate-001/qualification/theories.txt')})
with (evidence/'m-sample.log').open('w') as log:
    result = subprocess.run(cmd, env=env, stdout=log, stderr=subprocess.STDOUT)
(evidence/'m-exit-status').write_text(str(result.returncode)+'\n')
raise SystemExit(result.returncode)
