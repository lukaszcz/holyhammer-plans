import hashlib,json,os,tempfile,time
from pathlib import Path
R=Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files');D=R/'tasks/evidence/TASK_02/current-reconciliation-002';E=R/'tasks/evidence/TASK_02/current-reconciliation-application-001';EXPECTED='5a3ba241b397c3c1030c9177ee2c551c1b2c19f755ed5e3c106a768c0c2e5df3'
def sha(b):return hashlib.sha256(b).hexdigest()
def write(p,b):
 with p.open('xb') as f:f.write(b);f.flush();os.fsync(f.fileno())
def rec(n,o):write(E/n,(json.dumps(o,indent=2,sort_keys=True)+'\n').encode())
E.mkdir(exist_ok=False);(E/'originals').mkdir();done=[]
try:
 raw=(D/'MANIFEST.json').read_bytes()
 if sha(raw)!=EXPECTED:raise ValueError('manifest drift')
 m=json.loads(raw);assert len(m['files'])==6
 contents={}
 for i,(name,x) in enumerate(sorted(m['files'].items()),1):
  p=R/name
  if p.is_symlink() or not p.is_file():raise ValueError('target type '+name)
  old=p.read_bytes();new=(D/x['proposed']).read_bytes()
  if sha(old)!=x['original_sha256'] or sha(new)!=x['proposed_sha256'] or (D/x['original']).read_bytes()!=old:raise ValueError('drift '+name)
  write(E/'originals'/f'{i:02}.bin',old);contents[name]=(old,new,statmode) if (statmode:=p.stat().st_mode&0o7777) else (old,new,statmode)
 for name,(old,new,mode) in contents.items():
  if (R/name).read_bytes()!=old:raise ValueError('drift after backup '+name)
 rec('PRECHECK.json',{'manifest_sha256':sha(raw),'files':len(contents),'original_files':{name:f'{i:02}.bin' for i,name in enumerate(sorted(contents),1)}})
 for name,(old,new,mode) in sorted(contents.items()):
  p=R/name;fd,tmp=tempfile.mkstemp(prefix='.task02-doc-',dir=p.parent)
  try:
   with os.fdopen(fd,'wb') as f:f.write(new);f.flush();os.fsync(f.fileno())
   os.chmod(tmp,mode);os.replace(tmp,p);done.append(name)
  finally:
   if os.path.exists(tmp):os.unlink(tmp)
 for name,(_,new,_) in contents.items():
  if (R/name).read_bytes()!=new:raise ValueError('postwrite drift '+name)
 rec('COMPLETED.json',{'applied':done,'candidate_sha256':{n:sha(v[1]) for n,v in contents.items()},'time_ns':time.time_ns(),'staged':False})
 print('APPLIED',len(done),'TASK02 documentation files; not staged')
except BaseException as e:
 try:rec('FAILED.json',{'error':str(e),'type':type(e).__name__,'applied':done,'time_ns':time.time_ns()})
 except BaseException:pass
 print('STOP',type(e).__name__,str(e),'applied',len(done));raise SystemExit(1)
