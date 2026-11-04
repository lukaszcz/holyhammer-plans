import hashlib, json, os, sys, types
from pathlib import Path
ROOT=Path('/home/lukasz/work/HOL/worktrees/holyhammer')
HERE=Path(__file__).resolve().parent
STAGE=HERE/'stage'
FULL=ROOT/'.agent-files/tasks/evidence/TASK_06/full-validation-003/stage'
RUNTIME=ROOT/'.agent-files/task05-integration-002'
RUNNER=ROOT/'.agent-files/tasks/evidence/TASK_05/targeted-runner-007/runner.py'
EXPECTED='57061cf2042bea00f82535450e71fdce1ec876c4ad86f756f9809eac8ff3b5c9'
raw=RUNNER.read_bytes()
if hashlib.sha256(raw).hexdigest()!=EXPECTED: raise ValueError('runner drift')
r=types.ModuleType('runner');r.__file__=str(RUNNER);exec(compile(raw,str(RUNNER),'exec'),r.__dict__)
b=r.load_base();b.capacity('targeted',True);o=b.owner_module(b.OWNER_SHA)
env=b.execution_env();env.update(HOME=str(HERE/'home'),HOL4_HAMMER_DIR=str(HERE/'state'),HOL4_SCRATCH=str(HERE/'scratch'),TMPDIR='/tmp')
phase=sys.argv[1]
if phase=='build': inner=[str(RUNTIME/'bin/Holmake'),'--nolmbc','--no_prereqs','--holstate='+str(RUNTIME/'bin/hol.state'),'selftest.exe']
elif phase=='run': inner=[str(STAGE/'selftest.exe')]
else: raise ValueError('phase')
command=['/usr/bin/bwrap','--ro-bind','/','/','--dev-bind','/dev/null','/dev/null','--bind',str(HERE),str(HERE),'--ro-bind',str(FULL),str(RUNTIME/'src/holyhammer'),'--tmpfs','/tmp','--chdir',str(STAGE),'--']+inner
directory=HERE/phase
with (directory/'COMMAND.json').open('x') as f: json.dump({'command':command,'cwd':str(STAGE),'env':env,'timeout':120},f,sort_keys=True,indent=2)
os.chdir(STAGE);b.WORKTREE=STAGE;b.run_owned(o,phase,command,env,directory,120)
