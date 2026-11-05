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
E = ROOT / '.agent-files/tasks/evidence/TASK_08'
CASES = {
    'final': ('task08-explicit-fix', 'task08-final-reviewed',
              '2ba1cc9e685c7b467df62d8f7d7a3e69565b0850',
              (('freshness-integration-freeze-004/AUTHORITY.json',
                '00788ad953c4c24f9ee45d68f47697b9633f3439fc61046789fa37433c238984'),)),
    'initial': ('task08-local-freshness', 'task08-local-freshness',
                '1c0bbc411616c756b0f624fe8506243cb6545e53',
                (('freshness-freeze-004/AUTHORITY.json',
                  'edf6e44c5cadaa1c08bedb0840c00410fe843acc2fba93cf70806e8f3b539762'),)),
    'readiness': ('task08-readiness-race-fix', 'task08-readiness-reviewed',
                  '86fb74c11c5c82e4e0ed7da168c812708e365985',
                  (('readiness-pid-publication-tests-003/receipt.json',
                    'aeb0f170b9097c45cadc5862bbec4ad8686e2ca24e728a061cb2dd9d6ec84e14'),)),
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
        if run(tree, 'rev-parse', '--verify', 'refs/heads/' + branch).decode().strip() != commit:
            raise ValueError('preserving ref differs')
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
            if name_auth.endswith('/receipt.json'):
                if (data.get('exit') != 0 or data.get('timeout') is not False or
                        data.get('before') != data.get('after')):
                    raise ValueError('source test receipt differs')
                items = [{'path': source, 'realpath': source,
                          'sha256': digest,
                          'mode': stat.S_IMODE(Path(source).stat().st_mode)}
                         for source, digest in data['before'].items()
                         if Path(source).is_relative_to(tree)]
            else:
                if data.get('candidate') != commit:
                    raise ValueError('authority candidate differs')
                items = data['files']
            auth_hashes[name_auth] = sha(raw)
            for item in items:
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
                run(tree, 'rev-parse', 'HEAD').decode().strip() != commit or
                run(tree, 'rev-parse', '--verify', 'refs/heads/' + branch).decode().strip() != commit):
            raise ValueError('worktree changed during capture')
        result[name] = {'path': str(tree), 'branch': branch, 'commit': commit,
                        'authorities': auth_hashes, 'files': files}
    return result


def main():
    if len(sys.argv) != 2:
        raise SystemExit('usage: capture.py FRESH_TASK08_OUTPUT_DIR')
    output = Path(sys.argv[1])
    if (not output.is_absolute() or output.parent != E or output.parent.resolve(strict=True) != E or
            output.name != 'worktree-retention-manifest-001' or output.exists() or output.is_symlink()):
        raise ValueError('unsafe output')
    value = capture()
    output.mkdir(mode=0o700)
    with (output / 'MANIFEST.json').open('x', encoding='utf-8') as stream:
        json.dump({'schema': 'task08-worktree-source-retention-v1', 'worktrees': value,
                   'scope': 'authority/receipt-listed Git source bytes; test receipt does not bind modes; not runtime or full filesystem metadata'},
                  stream, sort_keys=True, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
