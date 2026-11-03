#!/usr/bin/env python3
"""Disposable integration probe for merge_checkpoint.py; never uses task07."""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile

SCRIPT = Path(__file__).with_name('merge_checkpoint_v2.py').resolve()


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
    spec = importlib.util.spec_from_file_location('task07_checkpoint', SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    expected = {b'a': (b'first', 0o644), b'b': (b'second', 0o755)}
    pin = json.dumps({os.fsdecode(p): {'sha256': hashlib.sha256(data).hexdigest(),
                      'mode': mode} for p, (data, mode) in expected.items()}).encode()
    digest = hashlib.sha256(pin).hexdigest()
    module.check_work_pin(expected, pin, digest)
    for bad in ({b'a': (b'changed', 0o644), b'b': (b'second', 0o755)},
                {b'a': (b'first', 0o600), b'b': (b'second', 0o755)},
                {b'a': (b'first', 0o644)},
                dict(expected, **{'c': (b'extra', 0o644)})):
        try:
            module.check_work_pin(bad, pin, digest)
        except RuntimeError:
            pass
        else:
            raise AssertionError('changed working file inventory was accepted')
    try:
        module.check_work_pin(expected, pin + b' ', digest)
    except RuntimeError:
        pass
    else:
        raise AssertionError('changed reviewed inventory was accepted')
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
        failed = root/'failure-after-marker'
        injected = subprocess.run(['/usr/bin/python3', str(SCRIPT), '--fixture',
            '--owner-idle', '--repo', str(repo), '--dest', str(failed),
            '--inject-after-marker'], text=True, stdout=subprocess.PIPE,
            stderr=subprocess.PIPE)
        assert injected.returncode != 0
        assert (failed/'FAILED').is_file() and not (failed/'VERIFIED').exists()
        assert 'injected post-marker failure' in (failed/'FAILED').read_text()
        assert before == snapshot(repo), 'failure changed source or merge state'
        print('PASS: staged and unstaged reconstruction, binary, symlink, '
              'seal, post-marker failure and unchanged source index/merge')


if __name__ == '__main__':
    main()
