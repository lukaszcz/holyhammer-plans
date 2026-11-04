"""Inventory an overlay upper, including zero-device whiteouts."""
import hashlib
import os
from pathlib import Path
import re
import stat


def file_digest(path):
    result = hashlib.sha256()
    with path.open('rb') as stream:
        while True:
            block = stream.read(1024 * 1024)
            if not block:
                break
            result.update(block)
    return result.hexdigest()


def validate_mounts(root, raw):
    for line in raw.splitlines():
        fields = line.split()
        if len(fields) < 6 or ' - ' not in line:
            raise ValueError('invalid mountinfo')
        encoded = fields[4]
        mount = re.sub(r'\\([0-7]{3})', lambda m: chr(int(m.group(1), 8)), encoded)
        if '\\' in mount:
            raise ValueError('unsupported mountinfo escape')
        path = Path(mount)
        if path != root and path.is_relative_to(root):
            raise ValueError('runtime tree contains a nested mount: ' + str(path))


def verify_independence(source, target, entries):
    source_inodes = set()
    for name, row in entries.items():
        if row['type'] == 'file':
            st = (source / name).lstat()
            source_inodes.add((st.st_dev, st.st_ino))
    for name, row in entries.items():
        if row['type'] != 'file':
            continue
        b = (target / name).lstat()
        if (b.st_dev, b.st_ino) in source_inodes:
            raise ValueError('runtime copy shares source inode: ' + name)


def classify_links(source, entries):
    result = {}
    for name, row in entries.items():
        if row['type'] != 'symlink':
            continue
        target = Path(row['target'])
        logical = target if target.is_absolute() else (source / name).parent / target
        logical = Path(os.path.normpath(str(logical)))
        result[name] = {'target': row['target'], 'logical_target': str(logical),
                        'route': 'private-rebound' if logical.is_relative_to(source)
                                 else 'external-readonly'}
    return result


def is_whiteout(st):
    return stat.S_ISCHR(st.st_mode) and os.major(st.st_rdev) == 0 and os.minor(st.st_rdev) == 0


def snapshot(root):
    root = Path(root)
    if (not root.is_absolute() or root.is_symlink() or not root.is_dir() or
            root.resolve(strict=True) != root):
        raise ValueError('runtime tree root is not canonical')
    mountinfo = Path('/proc/self/mountinfo').read_text()
    validate_mounts(root, mountinfo)
    device = root.stat().st_dev
    entries, inodes = {}, {}
    pending = [root]
    while pending:
        path = pending.pop()
        st = path.lstat()
        if st.st_dev != device:
            raise ValueError('runtime tree crosses a mount: ' + str(path))
        name = str(path.relative_to(root))
        row = {'mode': stat.S_IMODE(st.st_mode), 'uid': st.st_uid, 'gid': st.st_gid,
               'mtime_ns': st.st_mtime_ns, 'xattrs': {
                   key: os.getxattr(path, key, follow_symlinks=False).hex()
                   for key in sorted(os.listxattr(path, follow_symlinks=False))}}
        if stat.S_ISREG(st.st_mode):
            row.update({'type': 'file', 'size': st.st_size, 'sha256': file_digest(path)})
            inodes.setdefault((st.st_dev, st.st_ino), []).append(name)
        elif stat.S_ISDIR(st.st_mode):
            row['type'] = 'directory'
            pending.extend(sorted(path.iterdir(), reverse=True))
        elif stat.S_ISLNK(st.st_mode):
            row.update({'type': 'symlink', 'target': os.readlink(path)})
        elif is_whiteout(st):
            row.update({'type': 'whiteout', 'device': [0, 0]})
        else:
            raise ValueError('unsupported runtime entry: ' + str(path))
        entries[name] = row
    for names in inodes.values():
        if len(names) > 1:
            for name in names:
                entries[name]['hardlink_group'] = min(names)
    validate_mounts(root, Path('/proc/self/mountinfo').read_text())
    return entries
