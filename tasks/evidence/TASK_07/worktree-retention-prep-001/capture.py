#!/usr/bin/env python3
"""Capture Git/byte identities of candidate files named by retained authorities.

No worktree removal. Git branches remain the source of reconstructible bytes;
absolute paths, filesystem metadata and runtime outputs are not reproduced.
"""
import hashlib
import json
import os
import stat
import subprocess
import sys
from pathlib import Path

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
E = ROOT / '.agent-files/tasks/evidence/TASK_07'
CASES = {
    'cache-exact': ('task07-cache-exact-worktree', 'task07-cache-exact-fix',
                    '75fb0df9c0ae4e1d3131d61b1e0ceaf43ef2a1b9',
                    (('cache-exact-integration-freeze-003/AUTHORITY.json', '2dbd0060044faf306ad9a5112c0730e401030b1c36f47c8e22349501b9bd0ea4'),
                     ('nonancestor-75fb-freeze-001/AUTHORITY.json', '25c09765b1ba2ab6862f22dcddef9a59a513cc622b77e29ca586838a00d40aa2'),
                     ('public-final-freeze-002/AUTHORITY.json', '8e38d20b85aedf89c11382bb3e34c07f37f43ac6c1a79a09cc53734ae2da9ecf'))),
    'current-direct': ('task07-current-direct-worktree', 'task07-current-direct',
                       'd68dd44f11e321e424774759e428af0f1c49e3f2',
                       (('final-integration-freeze-002/AUTHORITY.json', '290ffb1c7c80d25efd474a6d1f9003ed519a928de3b7a3f98d203cfe956aa33e'),
                        ('nonancestor-freeze-001/AUTHORITY.json', 'dec44c5e7556de3ad75a1c397b3072eeecb61844ca8677addd2069a1e054dcbf'))),
}


def run(cwd, *args):
    env = {'PATH': '/usr/bin:/bin', 'HOME': '/tmp', 'LC_ALL': 'C',
           'GIT_CONFIG_NOSYSTEM': '1', 'GIT_CONFIG_GLOBAL': '/dev/null',
           'GIT_OPTIONAL_LOCKS': '0'}
    return subprocess.run(['/usr/bin/git', *args], cwd=cwd, env=env, check=True,
                          stdout=subprocess.PIPE).stdout


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def capture():
    result = {}
    for name, (tree_name, branch, commit, authorities) in CASES.items():
        tree = ROOT / '.agent-files' / tree_name
        if tree.is_symlink() or tree.resolve(strict=True) != tree:
            raise ValueError('unsafe worktree path')
        if run(tree, 'rev-parse', 'HEAD').decode().strip() != commit:
            raise ValueError('HEAD differs')
        if run(tree, 'symbolic-ref', '--short', 'HEAD').decode().strip() != branch:
            raise ValueError('branch differs')
        if run(tree, 'status', '--porcelain=v1', '--untracked-files=all',
               '--ignored=matching'):
            raise ValueError('worktree is not fully clean')
        flags = run(tree, 'ls-files', '-v', '-z').split(b'\0')
        if any(row and not row.startswith(b'H ') for row in flags):
            raise ValueError('index has skip-worktree or assume-unchanged entries')
        index = {}
        for row in run(tree, 'ls-files', '--stage', '-z').split(b'\0'):
            if not row:
                continue
            meta, path = row.split(b'\t', 1)
            mode, blob, stage = meta.decode().split()
            if stage != '0':
                raise ValueError('unmerged index')
            index[os.fsdecode(path)] = (mode, blob)
        wanted, auth_hashes = {}, {}
        for name_auth, expected_hash in authorities:
            path = E / name_auth
            raw = path.read_bytes()
            if sha(raw) != expected_hash:
                raise ValueError('authority bytes differ: ' + name_auth)
            data = json.loads(raw)
            if data.get('candidate') != commit:
                raise ValueError('authority candidate differs')
            auth_hashes[name_auth] = sha(raw)
            for item in data['files']:
                source = Path(item['path'])
                if not source.is_relative_to(tree):
                    continue
                rel = str(source.relative_to(tree))
                previous = wanted.get(rel)
                key = (item['sha256'], item['mode'], item['realpath'])
                if previous is not None and previous != key:
                    raise ValueError('conflicting authority identity: ' + rel)
                wanted[rel] = key
        if not wanted:
            raise ValueError('authority contains no candidate files')
        files = {}
        for rel, (expected_sha, expected_mode, expected_realpath) in sorted(wanted.items()):
            if rel not in index:
                raise ValueError('authority source is not tracked: ' + rel)
            path = tree / rel
            real = path.resolve(strict=True)
            if not real.is_relative_to(tree) or str(real) != expected_realpath:
                raise ValueError('authority source resolution differs: ' + rel)
            raw = real.read_bytes()
            if sha(raw) != expected_sha or stat.S_IMODE(real.stat().st_mode) != expected_mode:
                raise ValueError('authority source bytes or mode differ: ' + rel)
            mode, blob = index[rel]
            blob_bytes = os.readlink(path).encode() if path.is_symlink() else path.read_bytes()
            git_sha = hashlib.sha1(b'blob ' + str(len(blob_bytes)).encode() + b'\0' + blob_bytes).hexdigest()
            if git_sha != blob:
                raise ValueError('worktree bytes differ from Git blob: ' + rel)
            files[rel] = {'sha256': expected_sha, 'mode': expected_mode,
                          'git_mode': mode, 'git_blob': blob,
                          'realpath': expected_realpath,
                          'symlink': os.readlink(path) if path.is_symlink() else None}
        if (run(tree, 'status', '--porcelain=v1', '--untracked-files=all',
                '--ignored=matching') or
                any(row and not row.startswith(b'H ') for row in run(tree, 'ls-files', '-v', '-z').split(b'\0')) or
                run(tree, 'rev-parse', 'HEAD').decode().strip() != commit):
            raise ValueError('worktree changed during capture')
        result[name] = {'path': str(tree), 'branch': branch, 'commit': commit,
                        'authorities': auth_hashes, 'files': files}
    return result


def main():
    if len(sys.argv) != 2:
        raise SystemExit('usage: capture.py FRESH_TASK07_OUTPUT_DIR')
    output = Path(sys.argv[1])
    if (not output.is_absolute() or output.parent != E or output.parent.resolve(strict=True) != E or
            output.name != 'worktree-retention-manifest-001' or output.exists() or output.is_symlink()):
        raise ValueError('unsafe output')
    value = capture()
    output.mkdir(mode=0o700)
    with (output / 'MANIFEST.json').open('x', encoding='utf-8') as stream:
        json.dump({'schema': 'task07-worktree-source-retention-v1', 'worktrees': value,
                   'scope': 'authority-listed Git source bytes; not runtime or filesystem metadata'},
                  stream, sort_keys=True, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
