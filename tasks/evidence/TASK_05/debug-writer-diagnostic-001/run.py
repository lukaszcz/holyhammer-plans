import hashlib,json,os,types
from pathlib import Path
root=Path('/home/lukasz/work/HOL/worktrees/holyhammer')
basepath=root/'.agent-files/tasks/evidence/TASK_05/z3style-runner-001/runner.py'
raw=basepath.read_bytes()
assert hashlib.sha256(raw).hexdigest()=='5d2ff56af737c5a2b9330f2ff3e7d3ac3b3f695059bd84e291b7daf32ec2a9cb'
b=types.ModuleType('base');b.__file__=str(basepath);exec(compile(raw,str(basepath),'exec'),b.__dict__)
out=Path(__file__).resolve().parent; fixture=out/'fixture';fixture.mkdir()
(fixture/'start').touch();work=root/'.agent-files/task05-integration-002'
cwd=work/'src/holyhammer/debug-output-test';env=b.execution_env()
env.update({'HH_DEBUG_TEST_DIR':str(fixture),'HH_DEBUG_TEST_ID':'0'})
argv=[str(work/'bin/hol'),'--gcthreads=1','--maxheap=1024','run','selftest']
(out/'COMMAND.json').write_text(json.dumps({'argv':argv,'cwd':str(cwd),'env':env},sort_keys=True,indent=2)+'\n')
owner=b.owner_module(b.OWNER_SHA);os.chdir(cwd);b.WORKTREE=cwd
try: b.run_owned(owner,'debug-writer-diagnostic',argv,env,out,60)
except BaseException as e: (out/'FAILED.json').write_text(repr(e)+'\n');raise
