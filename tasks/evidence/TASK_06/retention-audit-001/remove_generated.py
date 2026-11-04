#!/usr/bin/env python3
"""Remove only the independently reviewed TASK06 generated executables."""
import hashlib
import json
import os
from pathlib import Path
import stat

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
HERE = Path(__file__).resolve().parent
CATALOG = HERE / 'large-executables.json'
UPPER = ROOT / '.agent-files/tasks/evidence/TASK_06/overlay-integration-001/UPPER.json'
CATALOG_SHA = 'e45348eaaa884d157f1caaaa32b0897e344043f72e67b10e0041ed7130bbb598'
UPPER_SHA = '31a7db68273e27f66ba8cffefca038523bed6d023e2714e31de357c782a4d447'
NAMES = {'eval-restart-process.exe', 'learn-base-process.exe',
         'phase4-process.exe', 'readiness-lifecycle-selftest.exe',
         'readiness-native-selftest.exe', 'readiness-process.exe'}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def same(st, other):
    return (st.st_dev, st.st_ino, st.st_mode, st.st_size, st.st_mtime_ns,
            st.st_ctime_ns) == (other.st_dev, other.st_ino, other.st_mode,
                                 other.st_size, other.st_mtime_ns,
                                 other.st_ctime_ns)


def main():
    if digest(CATALOG) != CATALOG_SHA or digest(UPPER) != UPPER_SHA:
        raise ValueError('reviewed inventories changed')
    catalog = json.loads(CATALOG.read_bytes())
    upper = json.loads(UPPER.read_bytes())
    if set(catalog) != {f'full-validation-{n:03}' for n in range(1, 7)}:
        raise ValueError('unexpected stage set')
    targets = []
    for name, data in sorted(catalog.items()):
        if set(data['files']) != NAMES:
            raise ValueError('unexpected compiled target set')
        expected_stage = (ROOT / '.agent-files/tasks/evidence/TASK_06' / name /
            ('repo/src/holyhammer' if name.endswith('006') else 'stage'))
        if ROOT / data['stage'] != expected_stage:
            raise ValueError('unexpected stage path')
        for filename, row in sorted(data['files'].items()):
            targets.append((expected_stage / filename, row['size'], row['mode'],
                            row['recorded_sha256']))
    overlay_names = NAMES - {'learn-base-process.exe'}
    overlay_root = Path('/tmp/task06-overlay-integration-001/upper')
    for filename in sorted(overlay_names):
        key = 'src/holyhammer/' + filename
        row = upper[key]
        if row['kind'] != 'file':
            raise ValueError('unexpected overlay target type')
        targets.append((overlay_root / key, row['size'], row['mode'], row['sha256']))
    if len(targets) != 41 or len({str(p) for p, *_ in targets}) != 41:
        raise ValueError('unexpected target count')
    held = []
    try:
        for path, size, mode, expected in targets:
            if path.resolve(strict=True) != path or path.is_symlink():
                raise ValueError('target or parent symlink: ' + str(path))
            fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW)
            st = os.fstat(fd)
            held.append((path, fd, st, expected))
            if not stat.S_ISREG(st.st_mode) or st.st_size != size or stat.S_IMODE(st.st_mode) != mode:
                raise ValueError('target metadata differs: ' + str(path))
            h = hashlib.sha256()
            while True:
                block = os.read(fd, 1024 * 1024)
                if not block:
                    break
                h.update(block)
            if h.hexdigest() != expected or not same(st, os.fstat(fd)):
                raise ValueError('target content changed: ' + str(path))
        verified = [{'path': str(path), 'size': st.st_size, 'mode': stat.S_IMODE(st.st_mode),
                     'sha256': expected, 'device': st.st_dev, 'inode': st.st_ino,
                     'mtime_ns': st.st_mtime_ns, 'ctime_ns': st.st_ctime_ns}
                    for path, _, st, expected in held]
        with (HERE / 'verified-before-removal.json').open('x') as stream:
            json.dump(verified, stream, sort_keys=True, indent=2)
            stream.write('\n')
            stream.flush()
            os.fsync(stream.fileno())
        with (HERE / 'removed.jsonl').open('x') as stream:
            for path, fd, st, expected in held:
                if not same(st, os.fstat(fd)) or not same(st, os.stat(path, follow_symlinks=False)):
                    raise ValueError('target changed before unlink: ' + str(path))
                os.unlink(path)
                stream.write(json.dumps({'path': str(path), 'sha256': expected,
                                         'size': st.st_size}, sort_keys=True) + '\n')
                stream.flush()
                os.fsync(stream.fileno())
        with (HERE / 'REMOVAL-COMPLETE.json').open('x') as stream:
            json.dump({'count': len(held), 'bytes': sum(st.st_size for _, _, st, _ in held),
                       'raw_executable_bytes_retained': False}, stream, indent=2, sort_keys=True)
            stream.write('\n')
            stream.flush()
            os.fsync(stream.fileno())
    finally:
        for _, fd, _, _ in held:
            os.close(fd)


if __name__ == '__main__':
    main()
