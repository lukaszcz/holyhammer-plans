"""Verify retained bytes; restore finite paths after root Git removal."""
from pathlib import Path
import hashlib
import json
import os
import sys

HERE = Path(__file__).resolve().parent
DATA = json.loads((HERE / 'RELOCATION.json').read_text())
TARGET = Path(DATA['original_worktree'])


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def relative(value):
    path = Path(value)
    assert not path.is_absolute() and '..' not in path.parts
    return path


def verify(path, record):
    if 'symlink' in record:
        assert path.is_symlink()
        assert os.readlink(path) == record['symlink']
    else:
        assert path.is_file() and not path.is_symlink(), path
        assert path.stat().st_size == record['bytes'], path
        assert digest(path) == record['sha256'], path


for record in DATA['files']:
    verify(HERE / relative(record['retained_relative']), record)
if sys.argv[1:] == ['--verify-only']:
    print(json.dumps(dict(status='VERIFIED_NO_MUTATION',
        files=DATA['file_count'], bytes=DATA['total_bytes'])))
    raise SystemExit(0)
assert not sys.argv[1:], 'only --verify-only is supported'
assert not os.path.lexists(TARGET / '.git'), 'Git worktree still present'
# Check existing paths before creating any hardlinks. Never replace a file.
for record in DATA['files']:
    target = TARGET / relative(record['worktree_relative'])
    parent = target.parent
    while parent != TARGET.parent:
        assert not parent.is_symlink(), parent
        parent = parent.parent
    if os.path.lexists(target):
        verify(target, record)
for record in DATA['files']:
    target = TARGET / relative(record['worktree_relative'])
    if not os.path.lexists(target):
        target.parent.mkdir(parents=True, exist_ok=True)
        if 'symlink' in record:
            os.symlink(record['symlink'], target)
        else:
            os.link(HERE / record['retained_relative'], target)
for record in DATA['files']:
    verify(TARGET / record['worktree_relative'], record)
assert not os.path.lexists(TARGET / '.git')
print(json.dumps(dict(status='FINITE_PATHS_RESTORED_VERIFIED',
    files=DATA['file_count'], bytes=DATA['total_bytes'],
    git_worktree=False)))
