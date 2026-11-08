"""Verify retained bytes; restore finite paths only after root Git removal."""
from pathlib import Path
import hashlib
import json
import os
import sys

HERE = Path(__file__).resolve().parent
DATA = json.loads((HERE / 'RELOCATION.json').read_text())
OWNER = Path(DATA['retained'])
TARGET = Path(DATA['original_worktree'])


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def verify(root):
    for record in DATA['files']:
        relative = Path(record['relative'])
        assert not relative.is_absolute() and '..' not in relative.parts
        path = root / relative
        if 'symlink' in record:
            assert path.is_symlink()
            assert os.readlink(path) == record['symlink']
        else:
            assert path.is_file() and not path.is_symlink(), path
            assert path.stat().st_size == record['bytes'], path
            assert digest(path) == record['sha256'], path


verify(OWNER)
if sys.argv[1:] == ['--verify-only']:
    print(json.dumps(dict(status='VERIFIED_NO_MUTATION',
        files=len(DATA['files']), bytes=DATA['total_bytes'])))
    raise SystemExit(0)
assert not sys.argv[1:], 'only --verify-only is supported'
assert not os.path.lexists(TARGET / '.git'), 'Git worktree still present'
# Check every existing destination before creating any missing hardlinks.
for record in DATA['files']:
    target = TARGET / record['relative']
    if os.path.lexists(target):
        if 'symlink' in record:
            assert target.is_symlink()
            assert os.readlink(target) == record['symlink']
        else:
            assert target.is_file() and not target.is_symlink(), target
            assert digest(target) == record['sha256'], target
for record in DATA['files']:
    target = TARGET / record['relative']
    if not os.path.lexists(target):
        target.parent.mkdir(parents=True, exist_ok=True)
        if 'symlink' in record:
            os.symlink(record['symlink'], target)
        else:
            os.link(OWNER / record['relative'], target)
verify(TARGET)
print(json.dumps(dict(status='FINITE_PATHS_RESTORED_VERIFIED',
    files=len(DATA['files']), bytes=DATA['total_bytes'],
    git_worktree=False)))
