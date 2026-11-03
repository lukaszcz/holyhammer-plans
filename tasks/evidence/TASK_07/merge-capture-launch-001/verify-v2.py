#!/usr/bin/env python3
"""Read-only validation of retained checkpoint after the producer exits."""
import hashlib
import json
import os
from pathlib import Path
import stat
import subprocess

BASE = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
EVIDENCE = BASE/'.agent-files/tasks/evidence/TASK_07'
DEST = EVIDENCE/'merge-capture-001'
WORKTREE = BASE/'.agent-files/task07-main-adapt-worktree'
INDEX = Path('/home/lukasz/work/HOL/repo/.git/worktrees/task07-main-adapt-worktree/index')


def digest(data):
    return hashlib.sha256(data).hexdigest()


def main():
    assert (Path(__file__).parent/'exit.txt').read_text().strip() == '0'
    assert not (DEST/'FAILED').exists()
    payload = (DEST/'manifest.json').read_bytes()
    assert (DEST/'VERIFIED').read_text().strip() == digest(payload)
    manifest = json.loads(payload)
    assert manifest['head'] == '4412c61b667836afeb6402f6be20b03a771a4692'
    assert manifest['merge_head'] == '5652a314a9aa7990eed191f17f77a75bf9ac7ba3'
    assert manifest['branch'] == 'refs/heads/task07-main-adapt'
    listed = set()
    for name, info in manifest['files'].items():
        if info.get('absent'):
            assert not (DEST/name).exists()
            continue
        path = DEST/name
        assert stat.S_ISREG(os.lstat(path).st_mode)
        data = path.read_bytes()
        assert len(data) == info['size'] and digest(data) == info['sha256'], name
        if name.startswith('blobs/'):
            oid = hashlib.sha1(b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest()
            assert name == 'blobs/'+oid
        listed.add(name)
    nodes = list(DEST.rglob('*'))
    assert all(not path.is_symlink() for path in nodes)
    assert {str(path.relative_to(DEST)) for path in nodes if path.is_dir()} == {
        'blobs', 'work'}
    assert all(path.is_file() or path.is_dir() for path in nodes)
    actual = {str(path.relative_to(DEST)) for path in nodes if path.is_file()}
    assert actual == listed | {'manifest.json', 'VERIFIED'}
    assert digest((DEST/'reviewed-working-inventory.json').read_bytes()) == (
        '2aef1ab374c045c5fc0515e22107dc2d11fe87ad0da3e301011a672aa999a31c')
    pinned = json.loads((DEST/'reviewed-working-inventory.json').read_bytes())
    assert len(pinned) == 17 and len(manifest['working']) == 17
    for row in manifest['working']:
        name = bytes.fromhex(row['path_hex']).decode()
        source = WORKTREE/name
        raw = (DEST/row['file']).read_bytes()
        st = os.lstat(source)
        assert stat.S_ISREG(st.st_mode) and stat.S_IMODE(st.st_mode) == row['mode']
        assert source.read_bytes() == raw
        assert pinned[name] == {'mode': row['mode'], 'sha256': digest(raw)}
    assert digest(INDEX.read_bytes()) == digest((DEST/'index').read_bytes()) == (
        'dd7f1c29fc54101d37e654782939e9b11611a0f17f197a61b43099617fd97d4f')
    env = dict(os.environ, GIT_OPTIONAL_LOCKS='0')
    def git(*args):
        return subprocess.check_output(['/usr/bin/git', '-C', str(WORKTREE),
            *args], env=env).strip().decode()
    assert git('rev-parse', '--verify', 'HEAD') == manifest['head']
    assert git('rev-parse', '--verify', 'MERGE_HEAD') == manifest['merge_head']
    assert git('symbolic-ref', 'HEAD') == manifest['branch']
    status = subprocess.check_output(['/usr/bin/git', '-C', str(WORKTREE),
        '-c', 'core.fsmonitor=false', '-c', 'core.autocrlf=false',
        'status', '--porcelain=v1', '-z', '--untracked-files=all', '--no-renames'], env=env)
    assert status == (DEST/'status.z').read_bytes()
    assert digest(status) == '6e0cb6aa1b561585e05fb1132963ba44ba2d4df31d57f07afa7f83cc83bbda7b'
    print('PASS: all manifest payloads and staged blob IDs rehashed; marker, '
          'launcher exit, 17 live files, source index and status verified')


if __name__ == '__main__':
    main()
