import hashlib,json,os,stat,subprocess,tempfile,time
from pathlib import Path
R=Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files'); E=Path('/tmp/task01-commit-execution-002'); OLD='3622e117e4eb40e610b066b4f15ea8b047f67815'; REF='refs/heads/task24-v11-closure'; IDX='3da9870ec4b4d39f1c6cb1613ab2c818caabf62d060f6aa28c8d20e2a3883062'; CONFIG='cfe7ba1238c9a78be7535d7c63bcaf5a4d5011d46b07c9b45d3bbf7d6c312dfe'; PLAN='d8b3828b11a8d01a96136d471b9558f181f043fecfe7755593799e8a3bd388ee'
def sha(b): return hashlib.sha256(b).hexdigest()
def put(name,b):
 with (E/name).open('xb') as f: f.write(b); f.flush(); os.fsync(f.fileno())
def rec(name,o): put(name,(json.dumps(o,indent=2,sort_keys=True)+'\n').encode())
def env(index=None,ro=True):
 e={'PATH':'/usr/bin:/bin','HOME':str(E/'home'),'XDG_CONFIG_HOME':str(E/'home'),'GIT_CONFIG_NOSYSTEM':'1','GIT_CONFIG_GLOBAL':'/dev/null','LC_ALL':'C'}
 if ro:e['GIT_OPTIONAL_LOCKS']='0'
 if index:e['GIT_INDEX_FILE']=str(index)
 return e
prefix=['/usr/bin/git','-C',str(R),'-c','core.fsmonitor=false','-c','core.hooksPath=/dev/null','-c','commit.gpgsign=false','-c','user.name=Codex','-c','user.email=codex@openai.com']
def git(args,index=None,ro=True):
 q=subprocess.run(prefix+args,env=env(index,ro),stdout=subprocess.PIPE,stderr=subprocess.PIPE)
 if q.returncode: raise RuntimeError('git exit '+str(q.returncode)+' '+repr(args)+' '+q.stderr.decode(errors='replace')[:1000])
 return q.stdout
def read_regular(name,m):
 fd=os.open(R,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW)
 try:
  parts=name.split('/')
  if any(x in ('','.','..') for x in parts):raise ValueError('invalid path')
  for x in parts[:-1]:
   n=os.open(x,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW,dir_fd=fd);os.close(fd);fd=n
  n=os.open(parts[-1],os.O_RDONLY|os.O_NOFOLLOW,dir_fd=fd)
  try:
   st=os.fstat(n)
   if not stat.S_ISREG(st.st_mode):raise ValueError('file type')
   with os.fdopen(n,'rb',closefd=False) as f:b=f.read()
   if len(b)!=m['size'] or sha(b)!=m['sha256'] or stat.S_IMODE(st.st_mode)!=m['mode']:raise ValueError('source drift '+name)
   return b,'100755' if st.st_mode&0o111 else '100644'
  finally:os.close(n)
 finally:os.close(fd)
def recheck_index():
 if git(['rev-parse','HEAD']).strip().decode()!=OLD or git(['symbolic-ref','HEAD']).strip().decode()!=REF:raise ValueError('HEAD/ref drift')
 if sha((R/'.git/config').read_bytes())!=CONFIG or sha((R/'.git/index').read_bytes())!=IDX:raise ValueError('config/index drift')
 for args,filename in [(['ls-files','--stage','-z'],'index-after-stage.bin'),(['ls-files','--debug','-z'],'index-after-debug.bin'),(['diff','--cached','--name-only','--no-renames','-z'],'staged-paths.nul')]:
  if git(args)!=(R/'tasks/evidence/TASK_01/landing-standard-execution-003'/filename).read_bytes():raise ValueError('staged receipt mismatch '+filename)
def work_baseline(candidates):
 paths=git(['diff','--name-only','--no-renames','-z']).split(b'\0'); out={}
 for raw in paths:
  if not raw:continue
  name=os.fsdecode(raw)
  if name in candidates:continue
  p=R/name
  try: st=p.lstat()
  except FileNotFoundError:out[name]={'type':'absent'};continue
  mode=stat.S_IMODE(st.st_mode)
  if stat.S_ISLNK(st.st_mode):out[name]={'type':'symlink','mode':mode,'target':os.readlink(p)}
  elif stat.S_ISREG(st.st_mode):out[name]={'type':'regular','mode':mode,'sha256':sha(p.read_bytes())}
  else:raise ValueError('unsupported unrelated working file '+name)
 return out
(E/'home').mkdir();rec('STARTED.json',{'source_sha256':sha(Path(__file__).read_bytes()),'plan_sha256':PLAN,'time_ns':time.time_ns()}); launched=False
try:
 if R.resolve(strict=True)!=R or (R/'.git').is_symlink():raise ValueError('repo identity')
 if sha((R/'tasks/evidence/TASK_01/nested-commit-plan-002/PLAN.md').read_bytes())!=PLAN:raise ValueError('plan drift')
 authority=R/'tasks/evidence/TASK_01/landing-plan-002/AUTHORITY.json'; ab=authority.read_bytes()
 if sha(ab)!='c95e98915323d2e4c255deccb5ddf583e934f2a3a63546d047e9cf8a02835126':raise ValueError('authority drift')
 extra=json.loads(ab)['files']; inv=(R/'tasks/evidence/TASK_01/TASK01_LANDING_INVENTORY_005.json').read_bytes()
 if sha(inv)!='825067261091007f3b1fd4dd7fece77e7a04348f08758b87f92242b2b03fd562':raise ValueError('inventory drift')
 candidates=json.loads(inv)['candidate_files']
 if len(candidates)!=1105 or len(extra)!=3 or set(candidates)&set(extra):raise ValueError('scope')
 candidates={**candidates,**extra};recheck_index()
 entries={}
 for x in git(['ls-files','--stage','-z']).split(b'\0'):
  if x:
   h,n=x.split(b'\t',1)
   if n in entries:raise ValueError('duplicate index entry')
   entries[n]=h
 for name,m in candidates.items():
  b,mode=read_regular(name,m);oid=hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest().encode()
  if entries.get(os.fsencode(name))!=mode.encode()+b' '+oid+b' 0':raise ValueError('candidate index mismatch '+name)
 baseline=work_baseline(candidates); untracked=git(['ls-files','--others','--exclude-standard','-z']); put('untracked-before.nul',untracked);rec('unrelated-before.json',baseline)
 status=git(['status','--porcelain=v1','-z','--untracked-files=no']);put('status-before.nul',status)
 data=(R/'.git/index').read_bytes();mode=stat.S_IMODE((R/'.git/index').stat().st_mode)
 with tempfile.TemporaryDirectory(prefix='task01-tree-',dir='/tmp') as td:
  temp=Path(td)/'index';temp.write_bytes(data);os.chmod(temp,mode)
  if sha(temp.read_bytes())!=IDX:raise ValueError('temporary index copy')
  tree=git(['write-tree'],index=temp,ro=False).strip().decode()
  recheck_index()
  for name,m in candidates.items():read_regular(name,m)
  if work_baseline(candidates)!=baseline or git(['ls-files','--others','--exclude-standard','-z'])!=untracked:raise ValueError('working baseline drift')
  receipt={'head':OLD,'ref':REF,'index_sha256':IDX,'tree':tree,'candidates':len(candidates),'unrelated_tracked':len(baseline),'untracked_count':len([x for x in untracked.split(b'\0') if x])}
  rec('PREFLIGHT.json',receipt);recheck_index();rec('COMMIT_STARTED.json',{'time_ns':time.time_ns(),'message':'Preserve TASK01 task and evidence audit'});launched=True
  with (E/'commit.stdout').open('xb') as out,(E/'commit.stderr').open('xb') as err:
   q=subprocess.run(prefix+['commit','-m','Preserve TASK01 task and evidence audit'],env=env(ro=False),stdout=out,stderr=err);out.flush();os.fsync(out.fileno());err.flush();os.fsync(err.fileno())
  rec('COMMIT_EXIT.json',{'exit':q.returncode,'time_ns':time.time_ns()})
  if q.returncode:raise RuntimeError('commit exit '+str(q.returncode))
  head=git(['rev-parse','HEAD']).strip().decode();parents=git(['rev-list','--parents','-n','1','HEAD']).split();actual=git(['rev-parse','HEAD^{tree}']).strip().decode()
  if parents!=[head.encode(),OLD.encode()] or actual!=tree or git(['symbolic-ref','HEAD']).strip().decode()!=REF:raise ValueError('postcommit parent/tree/ref mismatch')
  if git(['diff','--cached','--name-only','-z']):raise ValueError('postcommit staged changes')
  if work_baseline(candidates)!=baseline or git(['ls-files','--others','--exclude-standard','-z'])!=untracked:raise ValueError('postcommit unrelated working drift')
  rec('COMPLETED.json',{'commit':head,'parent':OLD,'tree':tree,'index_sha256':sha((R/'.git/index').read_bytes()),'unrelated_tracked_unchanged':len(baseline),'untracked_path_count':receipt['untracked_count'],'time_ns':time.time_ns()})
  print('COMMITTED',head,'tree',tree)
except BaseException as ex:
 try:rec('FAILED.json',{'type':type(ex).__name__,'error':str(ex),'commit_launched':launched,'commit_may_have_happened':launched,'time_ns':time.time_ns()})
 except BaseException as err:print('receipt failure',repr(err))
 print('STOP',type(ex).__name__,str(ex),'commit launched',launched)
 raise SystemExit(1)
