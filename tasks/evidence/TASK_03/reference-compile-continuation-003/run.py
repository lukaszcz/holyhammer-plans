"""Compile retained, source-checked overlay after reviewed Python test result."""
import hashlib,json,os,stat,subprocess,sys,time,types
from pathlib import Path
ROOT=Path('/home/lukasz/work/HOL/worktrees/holyhammer');T=ROOT/'.agent-files/tasks/evidence/TASK_03';HERE=Path(__file__).resolve().parent
RUNNER=T/'reference-rebuild-runner-002/run.py';RUNNER_SHA='5f8ed7697886902b92373b4f4b0978551c0a01e7c55142acc0f197272f6d70a2'
PRIOR=T/'reference-rebuild-run-002';PINS={'PREFLIGHT.json':'4193c47a69ebfec755360d1dbd8190220efdc86fb9a20d94eee59a61899576ac','python-tests.EXIT.json':'7c4f15b64a061e4ad2337fa9edc0d958031249c551315981a67227264341853b','python-tests.stderr':'68c483499bb68cc30bfd5c2cd4bd0640c9a56424e4b853bb26ac86c96daef600','FAILED.json':'0973d090520d30964e82f3e9b6be3039e4f217a525c654c6cdd4eb4896c2dc29'}
OUT=T/'reference-compile-run-003';SCRATCH=Path('/tmp/task03-reference-compile-003');COMMIT='89fd3e5ff3ed8de8ebb156cdf2743d53732284e1'

def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()

def cache_inventory(path):
 result={}
 for p in sorted(path.iterdir()):
  st=p.lstat()
  if not stat.S_ISREG(st.st_mode):raise ValueError('unsupported cache entry')
  result[p.name]={'sha256':sha(p),'size':st.st_size,'mode':stat.S_IMODE(st.st_mode)}
 return result


def build_command(m,overlay,cache,parent):
 return ['/usr/bin/bwrap','--die-with-parent','--new-session','--ro-bind','/','/',
         '--dev-bind','/dev/null','/dev/null','--dev-bind','/dev/urandom','/dev/urandom',
         '--bind',str(SCRATCH),str(SCRATCH),'--bind',str(overlay),str(m.H),
         '--bind',str(cache),str(parent),'--chdir',str(m.H),'--',
         str(m.R/'bin/Holmake'),'--nolmbc','--no_preexecs','--no_prereqs',
         '--holstate='+str(m.R/'bin/hol.state'),'selftest.exe']

def main():
 if sys.argv!=[sys.argv[0],'--reviewed-and-lane-allocated']:raise SystemExit('lane required')
 OUT.mkdir(mode=0o700,exist_ok=False)
 def save(name,obj):
  with (OUT/name).open('x') as f:json.dump(obj,f,indent=2,sort_keys=True);f.write('\n');f.flush();os.fsync(f.fileno())
 save('STARTED.json',{'source_sha256':sha(__file__),'time_ns':time.time_ns(),'scope':'compile continuation only'})
 try:
  for name,pin in PINS.items():
   if sha(PRIOR/name)!=pin:raise ValueError('prior receipt drift')
  if sha(RUNNER)!=RUNNER_SHA:raise ValueError('runner drift')
  m=types.ModuleType('prior');m.__file__=str(RUNNER);exec(compile(RUNNER.read_bytes(),str(RUNNER),'exec'),m.__dict__);m.OUT=OUT
  data=json.loads((PRIOR/'python-tests.EXIT.json').read_text());o=data['owner'];log=(PRIOR/'python-tests.stderr').read_text()
  if o['returncode']!=0 or o['timeout'] or o['interrupted_signal'] is not None or o['error'] is not None or not o['group_clean'] or o['observed_live_or_unknown_descendants'] or data['monitor_errors'] or not re_match(log):raise ValueError('prior test execution not acceptable')
  source=json.loads((PRIOR/'PREFLIGHT.json').read_text())['source'];previous=m.SCRATCH/'reference'
  if m.SCRATCH.is_symlink() or m.SCRATCH.stat().st_uid!=os.getuid() or set(p.name for p in previous.iterdir())!=set(m.FILES):raise ValueError('prior overlay changed or unexpected entries')
  if os.path.lexists(SCRATCH):raise ValueError('scratch exists')
  SCRATCH.mkdir(mode=0o700);overlay=SCRATCH/'reference';overlay.mkdir();(SCRATCH/'tmp').mkdir()
  env=m.ENV
  if subprocess.check_output(['/usr/bin/git','-C',str(m.S),'rev-parse','HEAD'],env=env,text=True).strip()!=COMMIT:raise ValueError('source HEAD drift')
  for name,row in source.items():
   for p in (m.SRC/name,previous/name):
    st=p.lstat()
    if not stat.S_ISREG(st.st_mode) or stat.S_IMODE(st.st_mode)!=row['mode'] or sha(p)!=row['sha256']:raise ValueError('source/overlay drift')
  m.verify_runtime_graph();save('CAPACITY.json',m.resources())
  for name,row in source.items():
   with (overlay/name).open('xb') as f:os.fchmod(f.fileno(),row['mode']);f.write((m.SRC/name).read_bytes());f.flush();os.fsync(f.fileno())
   if sha(overlay/name)!=row['sha256']:raise ValueError('source copy drift')
  parent=m.R/'src/AI/machine_learning/.hol/make-deps';cache=SCRATCH/'parent-deps';cache.mkdir()
  before=cache_inventory(parent)
  if len(before)!=19 or sum(row['size'] for row in before.values())>1024*1024:raise ValueError('parent cache scope drift')
  for name,row in before.items():
   with (cache/name).open('xb') as f:os.fchmod(f.fileno(),row['mode']);f.write((parent/name).read_bytes());f.flush();os.fsync(f.fileno())
  if cache_inventory(parent)!=before or cache_inventory(cache)!=before:raise ValueError('parent cache copy drift')
  save('PARENT-CACHE.before.json',before)
  common=m.load(m.COMMON,m.COMMON_SHA);owner=m.load(m.OWNER,m.OWNER_SHA)
  env=dict(m.ENV,HOME=str(SCRATCH),TMPDIR=str(SCRATCH/'tmp'))
  cmd=build_command(m,overlay,cache,parent)
  save('compile.STARTED.json',{'argv':cmd,'cwd':str(m.H),'env':env,'timeout':300})
  result=common.run(owner,cmd,m.H,env,OUT/'stdout',OUT/'stderr',[SCRATCH,OUT],300,lambda pid:save('PID.json',{'pid':pid}));save('compile.EXIT.json',result);o=result['owner']
  if o['returncode']!=0 or o['timeout'] or o['interrupted_signal'] is not None or o['error'] is not None or not o['group_clean'] or o['surviving_group_after_leader'] or result['monitor_errors']:raise ValueError('compile failed or unclean')
  for name,row in source.items():
   if sha(m.SRC/name)!=row['sha256'] or sha(overlay/name)!=row['sha256']:raise ValueError('source drift after compile')
  m.verify_runtime_graph()
  if cache_inventory(parent)!=before:raise ValueError('007 parent cache drift')
  save('PARENT-CACHE.after.json',cache_inventory(cache))
  inventory={}
  for p in sorted(overlay.rglob('*')):
   st=p.lstat()
   if stat.S_ISDIR(st.st_mode):continue
   if not stat.S_ISREG(st.st_mode):raise ValueError('unexpected overlay entry type')
   inventory[str(p.relative_to(overlay))]={'sha256':sha(p),'mode':stat.S_IMODE(st.st_mode),'size':st.st_size}
  for name in ('.hol/objs/Reference.uo','.hol/objs/selftest.uo','selftest.exe'):
   if name not in inventory:raise ValueError('compiled artifact missing')
  save('INVENTORY.json',inventory);save('COMPLETED.json',{'scope':'local compile only; object/loader proof and HOL selftest pending','time_ns':time.time_ns()})
 except BaseException as ex:
  save('FAILED.json',{'type':type(ex).__name__,'detail':str(ex),'scope':'stop; no retry'});raise

def re_match(log):
 import re
 return bool(re.search(r'^Ran 24 tests in .*\n\nOK\s*$',log,re.MULTILINE))

if __name__=='__main__':main()
