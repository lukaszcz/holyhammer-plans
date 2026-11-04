import hashlib,json,sys,stat
from pathlib import Path
root=Path('/home/lukasz/work/HOL/worktrees/holyhammer')
p=root/'.agent-files/tasks/evidence/TASK_05/current-build-runner-002/runner.py'
b=p.read_bytes(); expected='80ead27b58eaace02c804ac77d0bdf380b8feca106f1fe8faa9cf4bc313ad1d3'
if hashlib.sha256(b).hexdigest()!=expected: raise ValueError('runner drift')
g={'__name__':'frozen_runner','__file__':str(p)}
exec(compile(b,str(p),'exec'),g)
g['COMMIT']='2f108ac52148f48b7815adcc9b9814ee5536e7dd'
g['TREE']='1bcf6fdc6d6e00124f8f83568fda878a8cbe6fc2'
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
provenance['freeze_sha256']=g['digest'](Path(__file__))
provenance['configure_completed']=g['digest'](failed.parent/'configure/COMPLETED.json')
provenance['authority']=g['digest'](root/'.agent-files/tasks/evidence/TASK_05/current-build-authority-002.json')
result={'commit':g['COMMIT'],'tree':g['TREE'],'status':status,
        'untracked':library, 'provenance':provenance, 'source':before,
        'tools':tools,'env':g['execution_env'](),
        'next_env':dict(g['execution_env'](),HOLDIR=str(g['WORKTREE'])),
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
 path=(Path(__file__) if name=='freeze_sha256' else
       root/'.agent-files/tasks/evidence/TASK_05/continuation-authority-001.json' if name=='continuation_authority' else
       continuation/name.removeprefix('continuation_') if name.startswith('continuation_') else
       failed.parent/'configure/COMPLETED.json' if name=='configure_completed' else
       root/'.agent-files/tasks/evidence/TASK_05/current-build-authority-002.json' if name=='authority' else failed/name)
 if g['digest'](path)!=digest: raise ValueError('provenance drift: '+name)
out=Path(__file__).with_name('INPUT.json')
with out.open('x') as f: json.dump(result,f,sort_keys=True,indent=2); f.write('\n')
