from pathlib import Path
from hashlib import sha256
import sys, shutil, json
source=Path(sys.argv[1]);target=Path(sys.argv[2])
if source.parent!=Path('/tmp') or not source.name.startswith('hh-delta-codec-test.'):
    raise RuntimeError('unexpected task stage path')
if target.exists():
    raise RuntimeError('retained stage already exists')
shutil.copytree(source,target,symlinks=True)
def manifest(root):
    records=[]
    for p in sorted(root.rglob('*')):
        if p.is_symlink():
            records.append({'path':str(p.relative_to(root)),'symlink':str(p.readlink())})
        elif p.is_file():
            data=p.read_bytes();records.append({'path':str(p.relative_to(root)),
                'bytes':len(data),'sha256':sha256(data).hexdigest()})
    return records
before=manifest(source);after=manifest(target)
if before!=after:
    raise RuntimeError('retained stage hash mismatch; original preserved')
(target.parent/'stage-manifest.json').write_text(json.dumps({'original':str(source),
    'retained':str(target),'verified':True,'bytes':sum(r.get('bytes',0) for r in after),
    'files':after},indent=2)+'\n')
