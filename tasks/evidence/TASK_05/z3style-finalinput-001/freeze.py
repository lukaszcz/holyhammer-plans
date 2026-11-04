import hashlib,json,sys,stat,subprocess,re,os
from pathlib import Path
root=Path('/home/lukasz/work/HOL/worktrees/holyhammer')
p=root/'.agent-files/tasks/evidence/TASK_05/current-build-runner-002/runner.py'
b=p.read_bytes(); expected='80ead27b58eaace02c804ac77d0bdf380b8feca106f1fe8faa9cf4bc313ad1d3'
if hashlib.sha256(b).hexdigest()!=expected: raise ValueError('runner drift')
g={'__name__':'frozen_runner','__file__':str(p)}
exec(compile(b,str(p),'exec'),g)
g['COMMIT']='3b5e9f676e8a7be99b7949742cd4ece7497cd873'
g['TREE']='0944212671fb6efda750550bf1fd4a3359f0f323'
status=g['git']('status','--porcelain=v1','--untracked-files=all').decode()
if status != '?? src/holyhammer/hhMonotonic.so\n': raise ValueError(status)
before=g['source_authority'](); tools=g['tool_identities']()
generated=g['generated_inventory']()
untracked=g['WORKTREE']/'src/holyhammer/hhMonotonic.so'
st=untracked.lstat()
if not stat.S_ISREG(st.st_mode) or untracked.is_symlink():
 raise ValueError('untracked library is not a regular file')
library={'sha256':g['digest'](untracked),'mode':stat.S_IMODE(st.st_mode),
         'resolved':str(untracked.resolve(strict=True))}
failed=root/'.agent-files/tasks/evidence/TASK_05/current-build-run-002/integration'
provenance={name:g['digest'](failed/name) for name in
            ('STARTED.json','PREFLIGHT.json','RECHECK.json','PID.json','EXIT.json',
             'FAILED.json','output.log','SAMPLES.json')}
continuation=root/'.agent-files/tasks/evidence/TASK_05/continuation-run-001/integration'
for name in ('STARTED.json','PREFLIGHT.json','RECHECK.json','PID.json',
             'EXIT.json','FAILED.json','output.log','SAMPLES.json'):
 provenance['continuation_'+name]=g['digest'](continuation/name)
provenance['continuation_authority']=g['digest'](root/'.agent-files/tasks/evidence/TASK_05/continuation-authority-001.json')
evidence=root/'.agent-files/tasks/evidence/TASK_05'
for key,path in {'holdir_input':evidence/'holdir-input-001/INPUT.json',
                 'holdir_completed':evidence/'holdir-invalidation-001/COMPLETED.json',
                 'holdir_preserved':evidence/'holdir-invalidation-001/PRESERVED.json'}.items():
 provenance[key]=g['digest'](path)
zombie_run=evidence/'holdir-run-001/integration'
for name in ('STARTED.json','PREFLIGHT.json','RECHECK.json','PID.json',
             'EXIT.json','FAILED.json','output.log','SAMPLES.json'):
 provenance['zombie_'+name]=g['digest'](zombie_run/name)
provenance['zombie_authority']=g['digest'](evidence/'holdir-authority-001.json')
provenance['zombie_input']=g['digest'](evidence/'zombie-input-001/INPUT.json')
provenance['zombie_completed']=g['digest'](evidence/'zombie-invalidation-001/COMPLETED.json')
provenance['zombie_preserved']=g['digest'](evidence/'zombie-invalidation-001/PRESERVED.json')
path_run=evidence/'zombie-run-001/integration'
for name in ('STARTED.json','PREFLIGHT.json','RECHECK.json','PID.json',
             'EXIT.json','FAILED.json','output.log','SAMPLES.json'):
 provenance['path_'+name]=g['digest'](path_run/name)
provenance['path_authority']=g['digest'](evidence/'zombie-authority-001.json')
provenance['path_input']=g['digest'](evidence/'path-input-001/INPUT.json')
provenance['path_completed']=g['digest'](evidence/'path-invalidation-001/COMPLETED.json')
provenance['path_preserved']=g['digest'](evidence/'path-invalidation-001/PRESERVED.json')
e_failure=evidence/'path-run-001/integration'
for name in ('STARTED.json','PREFLIGHT.json','RECHECK.json','PID.json',
             'EXIT.json','FAILED.json','output.log','SAMPLES.json'):
 provenance['efailure_'+name]=g['digest'](e_failure/name)
provenance['efailure_authority']=g['digest'](evidence/'path-authority-001.json')
provenance['e_input']=g['digest'](evidence/'e-input-001/INPUT.json')
provenance['e_completed']=g['digest'](evidence/'e-invalidation-001/COMPLETED.json')
provenance['e_preserved']=g['digest'](evidence/'e-invalidation-001/PRESERVED.json')
z_failure=evidence/'e-run-001/integration'
for name in ('STARTED.json','PREFLIGHT.json','RECHECK.json','PID.json',
             'EXIT.json','FAILED.json','output.log','SAMPLES.json'):
 provenance['zfailure_'+name]=g['digest'](z_failure/name)
provenance['zfailure_authority']=g['digest'](evidence/'e-authority-001.json')
provenance['z3_input']=g['digest'](evidence/'z3-input-001/INPUT.json')
provenance['z3_completed']=g['digest'](evidence/'z3-invalidation-001/COMPLETED.json')
provenance['z3_preserved']=g['digest'](evidence/'z3-invalidation-001/PRESERVED.json')
style_failure=evidence/'z3-run-001/integration'
for name in ('STARTED.json','PREFLIGHT.json','RECHECK.json','PID.json',
             'EXIT.json','FAILED.json','output.log','SAMPLES.json'):
 provenance['stylefailure_'+name]=g['digest'](style_failure/name)
provenance['stylefailure_authority']=g['digest'](evidence/'z3-authority-001.json')
provenance['freeze_sha256']=g['digest'](Path(__file__))
e_path=Path('/home/lukasz/.hol4/hammer/provers/e-3.2/arm64-linux/eprover')
def e_identity():
 st=e_path.lstat(); resolved=e_path.resolve(strict=True)
 if not stat.S_ISREG(st.st_mode) or e_path.is_symlink(): raise ValueError('E file type')
 result=subprocess.run(['/usr/bin/ldd',str(resolved)],
   env={'PATH':'/usr/bin:/bin','LC_ALL':'C'},capture_output=True,text=True,timeout=30)
 if result.returncode or 'not found' in result.stdout+result.stderr:
  raise ValueError('E native dependency resolution')
 deps=sorted(set(re.findall(r'(/[^\s()]+)', result.stdout+result.stderr)))
 return {'path':str(e_path),'resolved':str(resolved),'mode':stat.S_IMODE(st.st_mode),
         'sha256':g['digest'](resolved),
         'dynamic':{str(Path(d).resolve(strict=True)):g['digest'](Path(d).resolve(strict=True)) for d in deps}}
e_before=e_identity()
z_path=Path('/home/lukasz/.local/bin/z3_tptp-4.11.2')
def z_identity():
 st=z_path.lstat(); resolved=z_path.resolve(strict=True)
 if not stat.S_ISREG(st.st_mode) or z_path.is_symlink(): raise ValueError('Z3 file type')
 result=subprocess.run(['/usr/bin/ldd',str(resolved)],
   env={'PATH':'/usr/bin:/bin','LC_ALL':'C'},capture_output=True,text=True,timeout=30)
 if result.returncode or 'not found' in result.stdout+result.stderr:
  raise ValueError('Z3 native dependency resolution')
 deps=sorted(set(re.findall(r'(/[^\s()]+)', result.stdout+result.stderr)))
 return {'path':str(z_path),'resolved':str(resolved),'mode':stat.S_IMODE(st.st_mode),
         'sha256':g['digest'](resolved),
         'dynamic':{str(Path(d).resolve(strict=True)):g['digest'](Path(d).resolve(strict=True)) for d in deps}}
z_before=z_identity()
provenance['configure_completed']=g['digest'](failed.parent/'configure/COMPLETED.json')
provenance['authority']=g['digest'](root/'.agent-files/tasks/evidence/TASK_05/current-build-authority-002.json')
result={'commit':g['COMMIT'],'tree':g['TREE'],'status':status,
        'untracked':library, 'provenance':provenance, 'source':before,
        'tools':tools,'env':g['execution_env'](),
        'next_env':dict(g['execution_env'](),HOLDIR=str(g['WORKTREE']),
                        HOL4_EPROVER_EXECUTABLE=str(e_path), HOL4_Z3_EXECUTABLE=str(z_path)),
        'e_runtime':e_before, 'z_runtime':z_before,
        'bootstrap':g['bootstrap_identities']('integration'),
        'generated':generated}
if g['source_authority']()!=before or g['tool_identities']()!=tools:
 raise ValueError('source/tool drift during freeze')
if g['git']('status','--porcelain=v1','--untracked-files=all').decode()!=status:
 raise ValueError('status drift during freeze')
st2=untracked.lstat()
if (not stat.S_ISREG(st2.st_mode) or untracked.is_symlink() or
    g['digest'](untracked)!=library['sha256'] or
    stat.S_IMODE(st2.st_mode)!=library['mode'] or
    str(untracked.resolve(strict=True))!=library['resolved']):
 raise ValueError('so drift')
for name, digest in provenance.items():
 path=(evidence/'z3-authority-001.json' if name=='stylefailure_authority' else
       style_failure/name.removeprefix('stylefailure_') if name.startswith('stylefailure_') else
       evidence/'z3-input-001/INPUT.json' if name=='z3_input' else
       evidence/'z3-invalidation-001/COMPLETED.json' if name=='z3_completed' else
       evidence/'z3-invalidation-001/PRESERVED.json' if name=='z3_preserved' else
       evidence/'e-authority-001.json' if name=='zfailure_authority' else
       z_failure/name.removeprefix('zfailure_') if name.startswith('zfailure_') else
       evidence/'e-input-001/INPUT.json' if name=='e_input' else
       evidence/'e-invalidation-001/COMPLETED.json' if name=='e_completed' else
       evidence/'e-invalidation-001/PRESERVED.json' if name=='e_preserved' else
       evidence/'path-authority-001.json' if name=='efailure_authority' else
       e_failure/name.removeprefix('efailure_') if name.startswith('efailure_') else
       evidence/'path-input-001/INPUT.json' if name=='path_input' else
       evidence/'path-invalidation-001/COMPLETED.json' if name=='path_completed' else
       evidence/'path-invalidation-001/PRESERVED.json' if name=='path_preserved' else
       evidence/'zombie-authority-001.json' if name=='path_authority' else
       path_run/name.removeprefix('path_') if name.startswith('path_') else
       evidence/'zombie-input-001/INPUT.json' if name=='zombie_input' else
       evidence/'zombie-invalidation-001/COMPLETED.json' if name=='zombie_completed' else
       evidence/'zombie-invalidation-001/PRESERVED.json' if name=='zombie_preserved' else
       evidence/'holdir-authority-001.json' if name=='zombie_authority' else
       zombie_run/name.removeprefix('zombie_') if name.startswith('zombie_') else
       evidence/'holdir-input-001/INPUT.json' if name=='holdir_input' else
       evidence/'holdir-invalidation-001/COMPLETED.json' if name=='holdir_completed' else
       evidence/'holdir-invalidation-001/PRESERVED.json' if name=='holdir_preserved' else
       Path(__file__) if name=='freeze_sha256' else
       root/'.agent-files/tasks/evidence/TASK_05/continuation-authority-001.json' if name=='continuation_authority' else
       continuation/name.removeprefix('continuation_') if name.startswith('continuation_') else
       failed.parent/'configure/COMPLETED.json' if name=='configure_completed' else
       root/'.agent-files/tasks/evidence/TASK_05/current-build-authority-002.json' if name=='authority' else failed/name)
 if g['digest'](path)!=digest: raise ValueError('provenance drift: '+name)
if e_identity()!=e_before: raise ValueError('E runtime drift')
if z_identity()!=z_before: raise ValueError('Z3 runtime drift')
out=Path(__file__).with_name('INPUT.json')
with out.open('x') as f: json.dump(result,f,sort_keys=True,indent=2); f.write('\n')
