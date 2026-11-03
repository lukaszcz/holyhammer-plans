#!/usr/bin/env python3
"""Disposable integration probe for merge_checkpoint.py; never uses task07."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile

SCRIPT = Path(__file__).with_name('merge_checkpoint.py').resolve()


def git(repo, *args):
    return subprocess.run(['/usr/bin/git', '-C', str(repo), *args],
        check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE).stdout


def snapshot(repo):
    env = dict(os.environ, GIT_OPTIONAL_LOCKS='0')
    status = subprocess.check_output(['/usr/bin/git', '-C', str(repo), 'status',
        '--porcelain=v1', '-z', '--untracked-files=all', '--no-renames'], env=env)
    index = (repo/'.git/index').read_bytes()
    return (status, index, git(repo, 'rev-parse', 'HEAD'),
            git(repo, 'rev-parse', 'MERGE_HEAD'),
            (repo/'tracked.txt').read_bytes(), (repo/'binary.dat').read_bytes())


def main():
    with tempfile.TemporaryDirectory(prefix='task07-checkpoint-selftest-',
                                     dir='/tmp') as td:
        root = Path(td)
        repo = root/'repo'
        repo.mkdir()
        git(repo, 'init', '-q')
        git(repo, 'config', 'user.name', 'Fixture')
        git(repo, 'config', 'user.email', 'fixture@example.invalid')
        (repo/'tracked.txt').write_text('base\n')
        (repo/'binary.dat').write_bytes(b'\x00base\xff')
        git(repo, 'add', '--', 'tracked.txt', 'binary.dat')
        git(repo, 'commit', '-qm', 'base')
        base = git(repo, 'branch', '--show-current').decode().strip()
        git(repo, 'switch', '-qc', 'other')
        (repo/'other.txt').write_text('other branch\n')
        git(repo, 'add', 'other.txt')
        git(repo, 'commit', '-qm', 'other')
        git(repo, 'switch', '-q', base)
        (repo/'base.txt').write_text('base branch\n')
        git(repo, 'add', 'base.txt')
        git(repo, 'commit', '-qm', 'base branch')
        git(repo, 'merge', '--no-commit', '--no-ff', 'other')
        (repo/'tracked.txt').write_text('staged\n')
        (repo/'binary.dat').write_bytes(b'\x00staged\xfe\xff')
        os.symlink('tracked.txt', repo/'link')
        git(repo, 'add', '--', 'tracked.txt', 'binary.dat', 'link')
        (repo/'tracked.txt').write_text('staged and unstaged\n')
        before = snapshot(repo)
        dest = root/'capture'
        run = subprocess.run(['/usr/bin/python3', str(SCRIPT), '--fixture',
            '--owner-idle', '--repo', str(repo), '--dest', str(dest)],
            text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        if run.returncode:
            raise RuntimeError(f'capture exited {run.returncode}: {run.stderr}')
        after = snapshot(repo)
        assert before == after, 'source or merge state changed'
        manifest_bytes = (dest/'manifest.json').read_bytes()
        manifest = json.loads(manifest_bytes)
        assert (dest/'VERIFIED').read_text().strip() == hashlib.sha256(
            manifest_bytes).hexdigest()
        assert len(manifest['working']) == 1
        assert any((dest/'blobs'/name).read_bytes() == b'tracked.txt'
                   for name in os.listdir(dest/'blobs'))
        assert any((dest/'blobs'/name).read_bytes() == b'\x00staged\xfe\xff'
                   for name in os.listdir(dest/'blobs'))
        print('PASS: staged and unstaged reconstruction, binary, symlink, '
              'seal and unchanged source index/merge')


if __name__ == '__main__':
    main()
