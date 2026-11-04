import hashlib,json,sys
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
result={'commit':g['COMMIT'],'tree':g['TREE'],'status':status,
        'untracked_sha256':g['digest'](untracked), 'source':before,
        'tools':tools,'env':g['execution_env'](),
        'bootstrap':g['bootstrap_identities']('integration'),
        'generated':generated}
if g['source_authority']()!=before or g['tool_identities']()!=tools:
 raise ValueError('source/tool drift during freeze')
if g['git']('status','--porcelain=v1','--untracked-files=all').decode()!=status:
 raise ValueError('status drift during freeze')
if g['digest'](untracked)!=result['untracked_sha256']: raise ValueError('so drift')
out=Path(__file__).with_name('INPUT.json')
with out.open('x') as f: json.dump(result,f,sort_keys=True,indent=2); f.write('\n')
