import hashlib,json,os,re,subprocess,tempfile,time
from pathlib import Path
R=Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files'); D=R/'tasks/evidence/TASK_01/POST_TASK01_STATUS_DRAFT_005'; E=R/'tasks/evidence/TASK_01/status-application-001'
def sha(b):return hashlib.sha256(b).hexdigest()
def write(p,b):
 with p.open('xb') as f:f.write(b);f.flush();os.fsync(f.fileno())
def rec(n,o):write(E/n,(json.dumps(o,indent=2,sort_keys=True)+'\n').encode())
def head(repo):return subprocess.check_output(['/usr/bin/git','-C',str(repo),'rev-parse','HEAD'],env={'PATH':'/usr/bin:/bin','HOME':'/tmp','GIT_CONFIG_NOSYSTEM':'1','GIT_CONFIG_GLOBAL':'/dev/null','GIT_OPTIONAL_LOCKS':'0'}).strip().decode()
E.mkdir(exist_ok=False);(E/'originals').mkdir(); applied=[]
try:
 manifest=(D/'MANIFEST.json').read_bytes()
 if sha(manifest)!='8c0f6bc393fb6680f204c80b2e59d1d6209dc4e0b69a65d73f386ebd26086f2a':raise ValueError('manifest drift')
 if head(R)!='b78aacfdf2c79844e90f15012b877036f787d572' or head(R.parent)!='eb2bd3087f7179131695989e6956fbb3ee9e3840':raise ValueError('commit drift')
 m=json.loads(manifest);assert len(m['files'])==8
 originals={}; candidates={}
 for i,(name,x) in enumerate(sorted(m['files'].items()),1):
  path=R/name
  if path.is_symlink() or not path.is_file():raise ValueError('target type '+name)
  old=path.read_bytes(); new=(D/x['candidate']).read_bytes()
  if sha(old)!=x['base_sha256'] or sha(new)!=x['candidate_sha256']:raise ValueError('file drift '+name)
  originals[name]=old; candidates[name]=new
  write(E/'originals'/f'{i:02}.bin',old)
 old=originals['tasks/PROGRESS.md'].decode(); new=candidates['tasks/PROGRESS.md'].decode()
 assert re.findall(r'^## .+$',new,re.M)==['## 1. Task status for each task','## 2. Next unblocked task','## 3. Completion log']
 def logs(t):return [x for x in t.split('## 3. Completion log',1)[1].splitlines() if x.startswith('- TASK_')]
 oldlogs=logs(old);newlogs=logs(new);ids=[re.match(r'- (TASK_\d+)',x).group(1) for x in newlogs]
 assert len(ids)==len(set(ids)) and ids.count('TASK_01')==1
 assert [x for x in oldlogs if not x.startswith('- TASK_01 ')]==[x for x in newlogs if not x.startswith('- TASK_01 ')]
 assert '- TASK_01 — done:' in new and '- TASK_02 — unblocked (in progress):' in new
 for name,b in candidates.items():
  text=b.decode(); oldlinks=set(re.findall(r'\]\(([^)]+)\)',originals[name].decode()))
  for link in set(re.findall(r'\]\(([^)]+)\)',text))-oldlinks:
   target=link.split('#',1)[0]
   if target and '://' not in target and not ((R/name).parent/target).exists():raise ValueError('new link missing '+name+' '+link)
 for i,(name,oldbytes) in enumerate(sorted(originals.items()),1):
  if sha((R/name).read_bytes())!=sha(oldbytes):raise ValueError('drift after backup '+name)
 rec('PRECHECK.json',{'manifest_sha256':sha(manifest),'files':len(originals),'original_files':{name:f'{i:02}.bin' for i,name in enumerate(sorted(originals),1)},'other_log_lines_preserved':len(oldlogs)-1,'outer_head':head(R.parent),'nested_head':head(R)})
 for name,b in sorted(candidates.items()):
  p=R/name;fd,tmp=tempfile.mkstemp(prefix='.task01-status-',dir=p.parent)
  try:
   with os.fdopen(fd,'wb') as f:f.write(b);f.flush();os.fsync(f.fileno())
   os.chmod(tmp,p.stat().st_mode&0o7777);os.replace(tmp,p);applied.append(name)
  finally:
   if os.path.exists(tmp):os.unlink(tmp)
 for name,b in candidates.items():
  if (R/name).read_bytes()!=b:raise ValueError('postwrite drift '+name)
 rec('COMPLETED.json',{'applied':applied,'candidate_sha256':{name:sha(b) for name,b in candidates.items()},'time_ns':time.time_ns(),'staged':False})
 print('APPLIED',len(applied),'reviewed status files; not staged')
except BaseException as ex:
 try:rec('FAILED.json',{'error':str(ex),'type':type(ex).__name__,'applied':applied,'time_ns':time.time_ns()})
 except BaseException:pass
 print('STOP',type(ex).__name__,str(ex),'applied',len(applied));raise SystemExit(1)
