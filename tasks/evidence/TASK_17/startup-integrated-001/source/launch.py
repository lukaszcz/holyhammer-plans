#!/usr/bin/env python3
"""Reuse the already qualified TASK17 theory load paths, with one runtime."""
import os
from pathlib import Path
import subprocess
import tempfile

workspace = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
integration = workspace / '.agent-files/task17-integration/src/holyhammer'
evidence = workspace / '.agent-files/tasks/evidence/TASK_17/final-perf-001'
runtime = '/tmp/task17-authority-fix-kernel'
old = (evidence / 'old-paths.txt').read_text().splitlines()
new = (evidence / 'load-paths.txt').read_text().splitlines()
if len(old) != len(new):
    raise SystemExit('load path list length mismatch')
stage = tempfile.mkdtemp(prefix='task17-startup-', dir='/tmp')
cmd = ['bwrap', '--die-with-parent', '--ro-bind', '/', '/', '--bind', '/tmp',
       '/tmp', '--ro-bind', runtime, runtime]
for prior, current in sorted(zip(old, new), key=lambda pair: len(pair[1])):
    cmd += ['--ro-bind', prior, current]
cmd += ['--dev', '/dev', '--chdir', str(integration),
        str(integration / 'delta-startup-bench/run.sh')]
env = os.environ.copy()
env.update({
    'HOLDIR': runtime,
    'HH17_SOURCE': str(integration),
    'HH17_STAGE': stage,
    'HHDELTA_INPUT': str(workspace / '.agent-files/tasks/evidence/TASK_10/'
                         'current-delta-001'),
    'HHDELTA_PATHS': str(evidence / 'load-paths.txt'),
    'HHDELTA_THEORIES': str(workspace / '.agent-files/tasks/evidence/TASK_07/'
                            'population-work-current-candidate-001/'
                            'qualification/theories.txt'),
    'HH17_EXPECTED_FIRST': str(workspace / '.agent-files/tasks/evidence/'
                               'TASK_16/max-current-source-004/'
                               'expected-first.tsv'),
})
print('TASK17_STARTUP_STAGE=' + stage, flush=True)
build_env = dict(env, HH17_PHASE='build')
build = subprocess.run([str(integration / 'delta-startup-bench/run.sh')],
                       env=build_env)
if build.returncode:
    raise SystemExit(build.returncode)
env['HH17_PHASE'] = 'run'
raise SystemExit(subprocess.run(cmd, env=env).returncode)
