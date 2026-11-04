import hashlib,json,os,types
from pathlib import Path
root=Path('/home/lukasz/work/HOL/worktrees/holyhammer')
work=root/'.agent-files/task05-integration-002'
out=Path(__file__).resolve().parent
basepath=root/'.agent-files/tasks/evidence/TASK_05/z3style-runner-001/runner.py'
raw=basepath.read_bytes()
assert hashlib.sha256(raw).hexdigest()=='5d2ff56af737c5a2b9330f2ff3e7d3ac3b3f695059bd84e291b7daf32ec2a9cb'
b=types.ModuleType('base');b.__file__=str(basepath);exec(compile(raw,str(basepath),'exec'),b.__dict__)
stage=work/'src/holyhammer/task05_debug_fault_diagnostic_001'
owner=b.owner_module(b.OWNER_SHA)
def run(name,cwd,argv,env,timeout):
 d=out/name;d.mkdir();(d/'COMMAND.json').write_text(json.dumps({'argv':argv,'cwd':str(cwd),'env':env},sort_keys=True,indent=2)+'\n')
 os.chdir(cwd);b.WORKTREE=cwd
 try:b.run_owned(owner,name,argv,env,d,timeout)
 except BaseException as e:(d/'FAILED.txt').write_text(repr(e)+'\n');raise
baseenv=b.execution_env()
run('prepare',work,['/usr/bin/python3','-B',str(work/'tools/task05-debug-fault/prepare.py'),
 '--source',str(work/'src/holyhammer/hhProver.sml'),'--runtime',str(work),
 '--stage',str(stage)],baseenv,180)
p=stage/'selftest.sml';text=p.read_text();old='else die "fault barrier was not reached"'
new='''else (case !outcome of
      SOME (Exn.Exn error) => die ("fault worker raised: " ^ General.exnMessage error)
    | SOME _ => die "fault worker returned before barrier"
    | NONE => die "fault worker remained active without reaching barrier")'''
assert text.count(old)==1
(out/'selftest-before.sml').write_text(text);p.write_text(text.replace(old,new))
(out/'selftest-after.sml').write_text(p.read_text())
(out/'source.sha256').write_text(hashlib.sha256(p.read_bytes()).hexdigest()+'\n')
run('build',stage,[str(work/'bin/Holmake'),'--holstate='+str(work/'bin/hol.state0'),'selftest.exe'],baseenv,600)
fixture=out/'before-fixture';fixture.mkdir()
env={'PATH':'/usr/bin:/bin','HOLDIR':str(work),'HH_DEBUG_FAULT_DIR':str(fixture),'HH_DEBUG_FAULT_MODE':'before'}
run('before',stage,[str(work/'bin/hol'),'--gcthreads=1','--maxheap=1024','run',
 '--holstate='+str(work/'bin/hol.state'),'selftest'],env,90)
