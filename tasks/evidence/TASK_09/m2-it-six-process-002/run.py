#!/usr/bin/env python3
"""Run six interleaved processes using the existing timing consumer."""
import fcntl,hashlib,json,os,shlex,subprocess,sys,types
from pathlib import Path
R=Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_09');W=R.parents[3];runtime=W/'.agent-files/task05-integration-002';candidate=W/'.agent-files/task09-direct-gate';out=R/'m2-it-six-process-002';sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
basepath=R.parent/'TASK_05/z3style-runner-001/runner.py';raw=basepath.read_bytes();assert hashlib.sha256(raw).hexdigest()=='5d2ff56af737c5a2b9330f2ff3e7d3ac3b3f695059bd84e291b7daf32ec2a9cb';base=types.ModuleType('m2_owner');base.__file__=str(basepath);sys.modules[base.__name__]=base;exec(compile(raw,str(basepath),'exec'),base.__dict__);base.WORKTREE=runtime
control='47dc8f5d7f0937ccb9a0aafc5c7c564e9b5522d9280ccc9b86409dd80916c8f9';consumer=R/'warm-timing-controller-proposal-001/consumer.py';consumer_sha='541a168a20c5ea9d481c5ba83ac9107bdde18ad5fc16a0e00ae9c9f7bdcae9ef';mount=R/'warm-timing-first-proposal-001/mount.sh';upper=R/'warm-combined-integration-run-002/upper';newupper=R/'it-cache-integration-001/upper';profile='/tmp/task07-profile-candidate-overlay-003/upper';new='/tmp/task09-warm-continuation-run-002/upper';old='/tmp/task09-warm-integration-run-002/upper';source=candidate/'src/AI/machine_learning/mlThmData.sml';private=R/'warm-timing-descriptor-build-001/candidate/module/mlThmData.sml';authpath=R/'warm-combined-integration-freeze-002/AUTHORITY.json';authority=json.loads(authpath.read_bytes());authority['sources'].update(json.loads((R/'it-cache-integration-001/INPUTS.json').read_bytes())['changed_sources']);inputs=json.loads((out/'INPUTS.json').read_bytes());assert sha(consumer)==consumer_sha
bootstrap='import hashlib,pathlib,sys; p=pathlib.Path(sys.argv[1]); b=p.read_bytes();\nif hashlib.sha256(b).hexdigest()!=sys.argv[2]: raise SystemExit("source differs")\nsys.argv=[str(p)]+sys.argv[3:]; exec(compile(b,str(p),"exec"),{"__name__":"__main__","__file__":str(p)})'
def command(slot):
 p=out/(slot+'.json');assert sha(p)==inputs['plans'][slot];plan=json.loads(p.read_bytes());dest=out/slot
 bw=['/usr/bin/bwrap','--die-with-parent','--unshare-pid','--ro-bind','/','/','--ro-bind',str(dest/'merged'),str(runtime),'--bind',str(dest),str(dest),'--bind',str(dest/'tmp'),'/tmp','--proc','/proc','--dev-bind','/dev/null','/dev/null','--dev-bind','/dev/urandom','/dev/urandom']
 if plan['arm']=='candidate':bw+=['--ro-bind',str(source),str(private)]
 guard=[]
 for name in sorted(authority['sources']):guard.append('cmp '+shlex.quote(str(candidate/name))+' '+shlex.quote(str(runtime/name)))
 if plan['arm']=='candidate':guard.append('cmp '+shlex.quote(str(source))+' '+shlex.quote(str(private)))
 runtime_files=json.loads((out/'runtime-descriptors.json').read_bytes())
 for name,digest in runtime_files.items():
  guard.append('test "$(sha256sum '+shlex.quote(str(runtime/name))+' | cut -d \" \" -f1)" = '+shlex.quote(digest))
 for path,digest in ((runtime/'bin/hol.state.min','c840f64bb88981f229abd52fc9bc647798db2ca9304ff25ed5d89d7af6dde524'),(runtime/'bin/hol','12773bb444d383c58f6bb187da58d54c1a65eb7e02f513fb5bb03d611caf1777')):
  guard.append('test "$(sha256sum '+shlex.quote(str(path))+' | cut -d " " -f1)" = '+shlex.quote(digest))
 checks='set -eu; '+'; '.join(guard)+'; "$@"; '+'; '.join(guard)
 bw+=['--chdir',str(runtime),'/bin/sh','-c',checks,'sh','/usr/bin/python3','-B','-c',bootstrap,str(consumer),consumer_sha,str(p),sha(p)]
 cmd=['/usr/bin/unshare','--user','--map-root-user','--mount','--propagation','private','/bin/sh',str(mount),str(runtime),str(newupper)+':'+str(upper)+':'+profile,new,old,str(dest),*bw]
 return {'argv':cmd,'env':plan['env'],'cwd':str(runtime),'timeout':900,'plan_sha256':sha(p)}
if sys.argv[1:] == ['prepare']:
 for slot in inputs['order']:base.write_json(out/slot/'COMMAND.json',command(slot))
 raise SystemExit(0)
if sys.argv[1:] != ['run']:raise SystemExit('usage: run.py prepare|run')
exitpath=R/'it-cache-integration-001/EXIT.json';assert sha(exitpath)==inputs['integration_exit_sha256']
pins=json.loads((out/'PINS.json').read_bytes())
def check_pins():
 for path,digest in pins.items():
  if sha(Path(path))!=digest:raise ValueError('pinned file changed: '+path)
check_pins()
assert subprocess.check_output(['/usr/bin/git','rev-parse','HEAD'],cwd=candidate,text=True).strip()==inputs['candidate_commit']
assert not subprocess.check_output(['/usr/bin/git','status','--porcelain=v1','--untracked-files=all'],cwd=candidate)
fd=os.open(R.parent/'TASK_07/profile-build-candidate-ledger-003/.outer.lock',os.O_RDONLY);fcntl.flock(fd,fcntl.LOCK_EX|fcntl.LOCK_NB)
try:
 for slot in inputs['order']:
  dest=out/slot;cmd=command(slot);assert json.loads((dest/'COMMAND.json').read_bytes())==cmd
  if any((dest/name).exists() for name in ('EXIT.json','output.log')):raise ValueError('slot already consumed')
  oldcwd=os.getcwd()
  try:os.chdir(runtime);base.run_owned(base.owner_module(control),'m2-'+slot,cmd['argv'],cmd['env'],dest,900)
  finally:os.chdir(oldcwd)
  for name,digest in authority['sources'].items():
   if sha(candidate/name)!=digest or sha((newupper/name) if (newupper/name).exists() else (upper/name))!=digest:raise ValueError('candidate source drift')
  plan=json.loads((out/(slot+'.json')).read_bytes());hashes={role:sha(Path(path)) for role,path in plan['outputs'].items()};result=json.loads(Path(plan['outputs']['result']).read_bytes())
  if result['audit_relation']['actual_sha256']!=hashes['audit']:raise ValueError('audit digest differs')
  base.write_json(dest/'SLOT.json',{'slot':slot,'plan_sha256':inputs['plans'][slot],'exit_sha256':sha(dest/'EXIT.json'),'command_sha256':sha(dest/'COMMAND.json'),'output_hashes':hashes})
  check_pins()
  print(slot,'completed',flush=True)
finally:os.close(fd)
base.write_json(out/'COMPLETED.json',{'order':inputs['order'],'slot_sha256':{slot:sha(out/slot/'SLOT.json') for slot in inputs['order']},'pins_sha256':sha(out/'PINS.json'),'scope':'six fresh-process M2 observations; report and noise assessment separate'})
