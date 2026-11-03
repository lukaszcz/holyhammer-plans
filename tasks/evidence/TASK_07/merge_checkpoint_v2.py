#!/usr/bin/env python3
"""Review draft: capture a quiescent merge without changing its repository.

The --fixture flag is for disposable synthetic repositories only. Production
capture requires exact pinned worktree identities and --owner-idle.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
SOURCE = ROOT / '.agent-files/task07-main-adapt-worktree'
DEST_PARENT = ROOT / '.agent-files/tasks/evidence/TASK_07'
GITDIR = Path('/home/lukasz/work/HOL/repo/.git/worktrees/task07-main-adapt-worktree')
COMMON = Path('/home/lukasz/work/HOL/repo/.git')
HEAD = '4412c61b667836afeb6402f6be20b03a771a4692'
MERGE = '5652a314a9aa7990eed191f17f77a75bf9ac7ba3'
BRANCH = 'refs/heads/task07-main-adapt'
STATUS_SHA = '6e0cb6aa1b561585e05fb1132963ba44ba2d4df31d57f07afa7f83cc83bbda7b'
INDEX_SHA = 'dd7f1c29fc54101d37e654782939e9b11611a0f17f197a61b43099617fd97d4f'
STAGE_SHA = '95a144f0ff00d2c5975664496712befc5dbb7a1cd202d76fac9f8d54a437c314'
WORK_PIN = DEST_PARENT / 'merge_checkpoint_worktree_v2.json'
WORK_PIN_SHA = '2aef1ab374c045c5fc0515e22107dc2d11fe87ad0da3e301011a672aa999a31c'
COMMANDS = []


def sha(data):
    return hashlib.sha256(data).hexdigest()


def check_work_pin(work, pin_bytes, pin_sha):
    if sha(pin_bytes) != pin_sha:
        raise RuntimeError('reviewed working-file inventory changed')
    pin = json.loads(pin_bytes)
    actual = {os.fsdecode(path): {'sha256': sha(data), 'mode': mode}
              for path, (data, mode) in work.items()}
    if actual != pin:
        raise RuntimeError('working files differ from reviewed inventory')


def put(path, data, mode=0o600):
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, mode)
    with os.fdopen(fd, 'wb') as stream:
        stream.write(data)
        stream.flush()
        os.fsync(stream.fileno())


def flush_dir(path):
    fd = os.open(path, os.O_RDONLY | os.O_DIRECTORY)
    try:
        os.fsync(fd)
    finally:
        os.close(fd)


def plain(path):
    st = os.lstat(path)
    if not stat.S_ISREG(st.st_mode):
        raise RuntimeError(f'not a regular file: {path}')
    return Path(path).read_bytes(), stat.S_IMODE(st.st_mode)


def run(repo, env, args, stdin=None, timeout=180):
    p = subprocess.run(['/usr/bin/git', '-C', str(repo),
        '-c', 'core.fsmonitor=false', '-c', 'core.autocrlf=false',
        '-c', 'core.safecrlf=false', '-c', 'core.hooksPath=/dev/null',
        '-c', 'commit.gpgsign=false', *args], input=stdin,
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env, timeout=timeout)
    COMMANDS.append({'repo': str(repo), 'args': args, 'exit': p.returncode,
                     'stdout_sha256': sha(p.stdout), 'stdout_size': len(p.stdout),
                     'stderr_sha256': sha(p.stderr), 'stderr_size': len(p.stderr)})
    if p.returncode:
        raise RuntimeError(f'git {args!r}: exit {p.returncode}: '
                           + p.stderr.decode('utf-8', 'replace')[:4000])
    return p.stdout


def status_paths(raw):
    records = raw.split(b'\0')
    paths = []
    for record in records:
        if not record:
            continue
        if len(record) < 4 or record[2:3] != b' ':
            raise RuntimeError('unsupported rename or malformed status')
        xy, path = record[:2], record[3:]
        if b'?' in xy or b'U' in xy or xy in (b'AA', b'DD'):
            raise RuntimeError('untracked or unmerged path')
        if xy[1:2] != b' ':
            paths.append(path)
    return paths


def index_entries(raw):
    result = {}
    for record in raw.split(b'\0'):
        if not record:
            continue
        head, path = record.split(b'\t', 1)
        mode, oid, stage = head.split()
        if stage != b'0' or mode not in (b'100644', b'100755', b'120000'):
            raise RuntimeError('unsupported index mode or stage')
        if len(oid) != 40 or oid == b'0' * 40 or path in result:
            raise RuntimeError('invalid object or duplicate index path')
        result[path] = (mode, oid)
    return result


def safe_path(root, path):
    p = Path(os.fsdecode(path))
    if p.is_absolute() or not p.parts or any(x in ('.', '..') for x in p.parts):
        raise RuntimeError('unsafe path')
    dest = root / p
    if not dest.resolve(strict=True).is_relative_to(root.resolve()):
        raise RuntimeError('path escapes source')
    return dest


def capture(repo, dest, fixture=False, inject_after_marker=False):
    repo = repo.resolve(strict=True)
    if not fixture and repo != SOURCE.resolve(strict=True):
        raise RuntimeError('unexpected production worktree')
    if min(shutil.disk_usage(dest.parent).free, shutil.disk_usage('/tmp').free) < 1024**3:
        raise RuntimeError('less than 1 GiB free on destination or scratch')
    dest.mkdir(mode=0o700)  # exclusive; preserve failed attempts
    try:
        with tempfile.TemporaryDirectory(prefix='task07-capture-') as td:
            temporary = Path(td)
            home = temporary / 'home'
            home.mkdir()
            env = {'PATH': '/usr/bin:/bin', 'HOME': str(home),
                   'LC_ALL': 'C', 'GIT_OPTIONAL_LOCKS': '0',
                   'GIT_CONFIG_NOSYSTEM': '1', 'GIT_CONFIG_GLOBAL': '/dev/null',
                   'GIT_NO_REPLACE_OBJECTS': '1'}
            g = lambda *a, **kw: run(repo, env, list(a), **kw)
            gitdir = Path(os.fsdecode(g('rev-parse', '--absolute-git-dir').strip()))
            common = Path(os.fsdecode(g('rev-parse', '--path-format=absolute',
                                       '--git-common-dir').strip()))
            top = Path(os.fsdecode(g('rev-parse', '--show-toplevel').strip()))
            index = Path(os.fsdecode(g('rev-parse', '--path-format=absolute',
                                      '--git-path', 'index').strip()))
            head = g('rev-parse', '--verify', 'HEAD').strip().decode()
            merge = g('rev-parse', '--verify', 'MERGE_HEAD').strip().decode()
            branch = g('symbolic-ref', 'HEAD').strip().decode()
            if top != repo or (not fixture and
                (gitdir != GITDIR or common != COMMON or index != GITDIR/'index'
                 or head != HEAD or merge != MERGE or branch != BRANCH)):
                raise RuntimeError('repository identity mismatch')
            if g('rev-parse', '--show-object-format').strip() != b'sha1':
                raise RuntimeError('unsupported Git object format')
            g('cat-file', '-e', head + '^{commit}')
            g('cat-file', '-e', merge + '^{commit}')
            config = g('config', '--list', '--show-origin')
            if any(line.split(b'\t', 1)[-1].lower().startswith(b'filter.')
                   for line in config.splitlines()):
                raise RuntimeError('configured Git filters are unsupported')
            index_data, index_mode = plain(index)
            staged = g('ls-files', '--stage', '-z')
            entries = index_entries(staged)
            flags = g('ls-files', '-v', '-z')
            if any(x[:2] != b'H ' for x in flags.split(b'\0') if x):
                raise RuntimeError('unsupported index flags')
            debug = g('ls-files', '--debug', '-z')
            debug_flags = re.findall(rb'\tflags: ([0-9a-f]+)\n', debug)
            if len(debug_flags) != len(entries) or any(f != b'0' for f in debug_flags):
                raise RuntimeError('extended or intent-to-add index flags')
            all_paths = b''.join(path + b'\0' for path in entries)
            for cached in (False, True):
                opts = ['check-attr', '-z'] + (['--cached'] if cached else [])
                attrs = g(*opts, '--stdin', 'filter', stdin=all_paths).split(b'\0')
                if len(attrs) % 3 != 1 or any(
                    attrs[i] not in (b'unspecified', b'unset')
                    for i in range(2, len(attrs) - 1, 3)):
                    raise RuntimeError('active worktree/index filter')
            status = g('status', '--porcelain=v1', '-z', '--untracked-files=all',
                       '--no-renames')
            dirty = status_paths(status)
            if len(set(dirty)) != len(dirty) or any(p not in entries for p in dirty):
                raise RuntimeError('unsupported unstaged paths')
            if not fixture and (sha(index_data) != INDEX_SHA or
                sha(staged) != STAGE_SHA or sha(status) != STATUS_SHA):
                raise RuntimeError('pinned index/status changed')
            work = {}
            for path in dirty:
                data, mode = plain(safe_path(repo, path))
                work[path] = (data, mode)
            if not fixture:
                pin_bytes, _ = plain(WORK_PIN)
                check_work_pin(work, pin_bytes, WORK_PIN_SHA)
            raw_staged = g('diff', '--cached', '--raw', '--no-abbrev',
                           '--no-renames', '-z', 'HEAD')
            raw_work = g('diff', '--raw', '--no-abbrev', '--no-renames', '-z')
            patch_staged = g('diff', '--cached', '--binary', '--full-index',
                             '--no-ext-diff', '--no-textconv', '--no-renames', 'HEAD')
            patch_work = g('diff', '--binary', '--full-index', '--no-ext-diff',
                           '--no-textconv', '--no-renames')
            changed = g('diff', '--cached', '--name-only', '--no-renames', '-z', 'HEAD')
            changed_paths = [p for p in changed.split(b'\0') if p]
            oids = sorted({entries[p][1] for p in changed_paths if p in entries})
            manifest = {'head': head, 'merge_head': merge, 'branch': branch,
                        'gitdir': str(gitdir), 'common': str(common),
                        'index_mode': index_mode, 'files': {}, 'working': []}
            def save(name, data):
                put(dest/name, data)
                manifest['files'][name] = {'sha256': sha(data), 'size': len(data)}
            for name, data in [('index', index_data), ('status.z', status),
                ('stage.z', staged), ('flags.z', flags), ('index-debug.z', debug),
                ('staged-raw.z', raw_staged),
                ('work-raw.z', raw_work), ('staged.patch', patch_staged),
                ('unstaged.patch', patch_work), ('git-config.txt', config),
                ('git-version.txt', g('--version'))]:
                save(name, data)
            if not fixture:
                save('reviewed-working-inventory.json', pin_bytes)
            for name in ('MERGE_HEAD', 'MERGE_MSG', 'MERGE_MODE', 'ORIG_HEAD'):
                p = gitdir/name
                if p.exists():
                    data, mode = plain(p)
                    save(name, data)
                    manifest['files'][name]['source_mode'] = mode
                else:
                    manifest['files'][name] = {'absent': True}
            (dest/'blobs').mkdir()
            for oid in oids:
                data = g('cat-file', 'blob', oid.decode())
                check = hashlib.sha1(b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest()
                if check.encode() != oid:
                    raise RuntimeError('blob object ID mismatch')
                name = 'blobs/' + oid.decode()
                save(name, data)
            (dest/'work').mkdir()
            for path, (data, mode) in work.items():
                name = 'work/' + sha(path)
                save(name, data)
                manifest['working'].append({'path_hex': path.hex(), 'file': name,
                                             'mode': mode})
            # Verify the patches against a scratch index and scratch object store.
            scratch = temporary/'reconstruct'
            scratch.mkdir()
            run(scratch, env, ['init', '--quiet'])
            scratch_env = dict(env, GIT_ALTERNATE_OBJECT_DIRECTORIES=str(common/'objects'))
            s = lambda *a, **kw: run(scratch, scratch_env, list(a), **kw)
            s('read-tree', head)
            if patch_staged:
                s('apply', '--cached', '--binary', '-', stdin=patch_staged)
            if s('ls-files', '--stage', '-z') != staged:
                raise RuntimeError('staged reconstruction mismatch')
            for path, (data, mode) in work.items():
                target = scratch/os.fsdecode(path)
                target.parent.mkdir(parents=True, exist_ok=True)
                blob = g('cat-file', 'blob', entries[path][1].decode())
                target.write_bytes(blob)
                target.chmod(mode)
            if patch_work:
                s('apply', '--binary', '-', stdin=patch_work)
            for path, (data, mode) in work.items():
                if plain(scratch/os.fsdecode(path)) != (data, mode):
                    raise RuntimeError('unstaged reconstruction mismatch')
            if (plain(index) != (index_data, index_mode) or
                g('rev-parse', '--verify', 'HEAD').strip().decode() != head or
                g('rev-parse', '--verify', 'MERGE_HEAD').strip().decode() != merge or
                g('symbolic-ref', 'HEAD').strip().decode() != branch or
                g('ls-files', '--stage', '-z') != staged or
                g('ls-files', '-v', '-z') != flags or
                g('ls-files', '--debug', '-z') != debug or
                g('diff', '--cached', '--raw', '--no-abbrev', '--no-renames',
                  '-z', 'HEAD') != raw_staged or
                g('diff', '--raw', '--no-abbrev', '--no-renames', '-z') != raw_work or
                g('status', '--porcelain=v1', '-z', '--untracked-files=all',
                  '--no-renames') != status):
                raise RuntimeError('source drift during capture')
            for path, expected in work.items():
                if plain(safe_path(repo, path)) != expected:
                    raise RuntimeError('working file drift during capture')
            for name in ('MERGE_HEAD', 'MERGE_MSG', 'MERGE_MODE', 'ORIG_HEAD'):
                info = manifest['files'][name]
                path = gitdir/name
                if info.get('absent'):
                    if path.exists():
                        raise RuntimeError('merge metadata appeared')
                else:
                    data, mode = plain(path)
                    if sha(data) != info['sha256'] or mode != info['source_mode']:
                        raise RuntimeError('merge metadata drift')
            for name, info in manifest['files'].items():
                if not info.get('absent'):
                    data, _ = plain(dest/name)
                    if sha(data) != info['sha256'] or len(data) != info['size']:
                        raise RuntimeError('retained file readback mismatch')
            manifest['scope'] = ('tracked stage changes and unstaged tracked files; '
                                 'ignored data and base commit objects excluded')
            save('commands.json', (json.dumps(COMMANDS, sort_keys=True, indent=2)
                                   + '\n').encode())
            payload = (json.dumps(manifest, sort_keys=True, indent=2) + '\n').encode()
            save('manifest.json', payload)
            if plain(dest/'manifest.json')[0] != payload:
                raise RuntimeError('manifest prepublication readback mismatch')
            for name, info in manifest['files'].items():
                if not info.get('absent'):
                    data, _ = plain(dest/name)
                    if sha(data) != info['sha256'] or len(data) != info['size']:
                        raise RuntimeError('prepublication retained file mismatch')
            for sub in ('blobs', 'work'):
                flush_dir(dest/sub)
            flush_dir(dest)
            put(dest/'VERIFIED', (sha(payload) + '\n').encode())
            if inject_after_marker:
                raise RuntimeError('injected post-marker failure')
            flush_dir(dest)
            flush_dir(dest.parent)
            if (plain(dest/'manifest.json')[0] != payload or
                plain(dest/'VERIFIED')[0] != (sha(payload) + '\n').encode()):
                raise RuntimeError('published seal readback mismatch')
    except BaseException as error:
        try:
            marker = dest/'VERIFIED'
            if marker.exists():
                marker.unlink()
                flush_dir(dest)
            if not (dest/'commands.json').exists():
                put(dest/'commands.json', (json.dumps(COMMANDS, sort_keys=True,
                                                       indent=2) + '\n').encode())
            put(dest/'FAILED', (repr(error) + '\n').encode())
            flush_dir(dest)
            flush_dir(dest.parent)
        except BaseException:
            pass
        raise


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--owner-idle', action='store_true')
    ap.add_argument('--fixture', action='store_true')
    ap.add_argument('--inject-after-marker', action='store_true')
    ap.add_argument('--repo', type=Path, default=SOURCE)
    ap.add_argument('--dest', type=Path, required=True)
    args = ap.parse_args()
    if not args.owner_idle:
        ap.error('source owner must be confirmed idle')
    if args.inject_after_marker and not args.fixture:
        ap.error('injected failure is limited to disposable fixtures')
    if args.fixture:
        if not args.repo.resolve().is_relative_to(Path('/tmp')) or not args.dest.resolve().is_relative_to(Path('/tmp')):
            ap.error('fixtures must remain under /tmp')
    elif args.dest.parent.resolve() != DEST_PARENT.resolve() or args.dest.exists():
        ap.error('production destination must be a new direct TASK_07 evidence directory')
    capture(args.repo, args.dest, args.fixture, args.inject_after_marker)


if __name__ == '__main__':
    main()
