"""Exercise only the documented zero-new-row completed-plan workflow."""
import hashlib,json,os,sys,types
from pathlib import Path
R=Path('/home/lukasz/work/HOL/worktrees/holyhammer');T=R/'.agent-files/tasks/evidence/TASK_04';W=R/'.agent-files/task03-provider-build-001';D=W/'src/AI/machine_learning/task04_baseline';F=T/'baseline-plan-freeze-run-003';OBS=T/'baseline-observations-001';SUP=T/'baseline-row-supervisor-006/run.py';OWNER=R/'.agent-files/tasks/evidence/TASK_25/mepo-changed-match-006/process-control.py';OUT=None
SUP_SHA='a8c341df70b56f672b0ef96823976635cc1861ead91ab91e7092798c86f507c4';OWNER_SHA='47dc8f5d7f0937ccb9a0aafc5c7c564e9b5522d9280ccc9b86409dd80916c8f9';AUTH_SHA='9e301a15947a3c3198249ef3afcc29ed02f8bb4062be1c00ea6fdb285b078e0b';PLANS={'natural':'0a32b3aff19f7188f8bcc460e71c709e7f0bef89e9382c02334926eaf39d40ff','matched':'d4d9039ecfadb28a7f86c6bcb4b596b1bbb19291aad3820831ff505d1cf26979'}
def sha(p):
 h=hashlib.sha256()
 with Path(p).open('rb') as f:
  for b in iter(lambda:f.read(1048576),b''):h.update(b)
 return h.hexdigest()
def load(p,pin,name):
 raw=Path(p).read_bytes()
 if hashlib.sha256(raw).hexdigest()!=pin:raise ValueError('source identity mismatch')
 m=types.ModuleType(name);m.__file__=str(p);sys.modules[name]=m;exec(compile(raw,str(p),'exec'),m.__dict__);return m
def load_pinned_driver(plan_path,expected_plan,driver_path):
 if sha(plan_path)!=expected_plan:raise ValueError('natural plan changed before driver load')
 plan=json.loads(Path(plan_path).read_text())
 return load(driver_path,plan['files'][str(driver_path)],'resume_driver')

def save(path,obj):
 with Path(path).open('x') as f:json.dump(obj,f,sort_keys=True,indent=2);f.write('\n');f.flush();os.fsync(f.fileno())
def record_capacity(supervisor,controller,runtime,out,label,start):
 snapshot=controller.resources(runtime,out)
 supervisor.check_capacity(snapshot,start)
 save(Path(out)/('RESOURCES.'+label+'.json'),snapshot)
 return snapshot

def snapshot():
 files={}
 for directory in (OBS/'control',OBS/'rows/natural',OBS/'rows/matched'):
  if directory.is_symlink() or not directory.is_dir():raise ValueError('unsafe retained directory')
  for p in directory.iterdir():
   if p.is_symlink() or not p.is_file():raise ValueError('unsafe retained artifact')
   files[str(p)]={'sha256':sha(p),'size':p.stat().st_size}
 return files
def verify(supervisor,driver,rankings):
 supervisor.verify_proofs()
 expected={f'{arm}-{n:03d}{suffix}' for arm in ('natural','matched')
           for n in range(3) for suffix in ('.started.json','.json','.log','.seal')}
 actual=list((OBS/'control').iterdir())
 if {p.name for p in actual}!=expected or any(p.is_symlink() or not p.is_file() for p in actual):
  raise ValueError('incomplete or unexpected control files')
 for arm in ('natural','matched'):
  planpath=F/arm/'plan.json'
  if sha(planpath)!=PLANS[arm]:raise ValueError('plan changed')
  plan=json.loads(planpath.read_text());directory=OBS/'rows'/arm
  if (directory/'plan.sha256').read_text().strip()!=PLANS[arm]:raise ValueError('row plan binding changed')
  if driver.prescan(plan,directory,PLANS[arm])!={(n,plan['arms'][0]) for n in range(3)}:raise ValueError('not exactly three complete rows')
  for n in range(3):
   token=f'{arm}-{n:03d}';prefix=OBS/'control'/token
   started=Path(str(prefix)+'.started.json');control=Path(str(prefix)+'.json');log=Path(str(prefix)+'.log');seal=Path(str(prefix)+'.seal')
   _,receipt=supervisor.check_seal(started,control,log,seal,SUP_SHA,PLANS[arm],AUTH_SHA)
   row=directory/(f'{n:03d}-'+plan['arms'][0]);record=Path(str(row)+'.json');audit=Path(str(row)+'.audit.jsonl')
   if sha(record)!=receipt['row_receipt_sha256'] or sha(audit)!=receipt['audit_sha256']:raise ValueError('control output binding changed')
   supervisor.validate_semantics(json.loads(record.read_text()),audit,rankings)
def main():
 global OUT
 if len(sys.argv)!=4 or sys.argv[1]!='--zero-new-rows' or sys.argv[2]!='--output':raise ValueError('zero-new-rows and a fresh output required')
 target=Path(sys.argv[3])
 if not target.is_absolute() or os.path.lexists(target):raise ValueError('output must be a new absolute path')
 OUT=target.resolve(strict=False)
 if OUT.is_relative_to(W) or W.is_relative_to(OUT) or OUT.is_relative_to(OBS) or OBS.is_relative_to(OUT):raise ValueError('output overlaps retained runtime or observations')
 OUT.mkdir(mode=0o700);save(OUT/'STARTED.json',{'runner_sha256':sha(__file__),'scope':'revalidate completed rows; no timing child'})
 try:
  supervisor=load(SUP,SUP_SHA,'resume_supervisor');owner=load(OWNER,OWNER_SHA,'resume_owner')
  driver_path=D/'driver.py';driver=load_pinned_driver(F/'natural/plan.json',PLANS['natural'],driver_path)
  qpath=R/'.agent-files/task04-qualification-worktree/tools/task04-qualification/controller.py'
  qauth=T/'reference-entry-production-authority-001/AUTHORITY.json';qpin='e0b3aa50f613ecc4430c1da09432f3f3d819456954b880752de668dadc35d422'
  c=load(qpath,supervisor.controller_pin(qauth,qpin,qpath),'resume_qualifier');a=c.read_authority(qauth,qpin)
  record_capacity(supervisor,c,W,OUT,'before',True)
  rankings=supervisor.expected_rankings(T/'reference-entry-production-freeze-001/natural.natural.jsonl')
  verify(supervisor,driver,rankings);before=snapshot();save(OUT/'BEFORE.json',before)
  env={'PATH':'/usr/bin:/bin','HOLDIR':str(W),'PYTHONDONTWRITEBYTECODE':'1','GIT_CONFIG_NOSYSTEM':'1','GIT_CONFIG_GLOBAL':'/dev/null','GIT_OPTIONAL_LOCKS':'0'}
  os.chdir(D)
  for arm in ('natural','matched'):
   cmd=['/usr/bin/python3.12','-B','driver.py','run','--plan',str(F/arm/'plan.json'),'--output',str(OBS/'rows'/arm),'--max-rows','0']
   save(OUT/(arm+'.started.json'),{'argv':cmd,'cwd':str(D),'env':env})
   with (OUT/(arm+'.log')).open('x') as log:
    result=owner.run(cmd,env,str(D),log,300,lambda pid:None);log.flush();os.fsync(log.fileno())
   save(OUT/(arm+'.json'),result)
   if result['returncode']!=0 or result['timeout'] or result['interrupted_signal'] is not None or result['error'] is not None or not result['group_clean'] or result['surviving_group_after_leader']:raise ValueError(arm+' resume failed or unclean')
  record_capacity(supervisor,c,W,OUT,'after',False)
  verify(supervisor,driver,rankings);after=snapshot();save(OUT/'AFTER.json',after)
  if before!=after:raise ValueError('retained row artifacts changed')
  save(OUT/'COMPLETED.json',{'status':'passed','scope':'both complete plans revalidated; zero new rows','before_sha256':sha(OUT/'BEFORE.json'),'after_sha256':sha(OUT/'AFTER.json')})
 except BaseException as e:
  save(OUT/'FAILED.json',{'type':type(e).__name__,'detail':str(e),'scope':'retain failure'});raise
if __name__=='__main__':main()
