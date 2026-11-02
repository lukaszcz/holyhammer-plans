"""Small, closed native filesystem; no host-root fallback or process execution.

API (all paths in layout are JSON-serializable strings):

* capture(staging, files, external, mount_targets) -> layout. staging is the
  already materialized RAM copy of the OLD payload; files is the mutable old
  config file map. external is the original path -> SHA map, including Python
  entries (ordinals must not change). Only non-Python entries are exposed.
  Canonical regular files are registered as native-root/<absolute-path[1:]>;
  their sources are strictly within staging. Old host/NNNN-basename snapshots
  are authoritative, not today's live bytes. New pins are copied, hashed, and
  read back, with a current-source hash check. SHA+mode donors are hardlinked
  ONLY within staging, never chmodded. Provenance includes every original path,
  old/new pin status, selected old snapshot, canonical path, SHA and mode.
  No symlinks are installed in staging. On failure discard the partial root.
* Caller adds the returned layout as controls/native-root-layout.json, then
  calls controller.prepare, then install(epoch, layout), then verify(epoch,
  layout). Do not call controller.inside/Path.resolve on installed aliases:
  absolute symlink targets have VIRTUAL-root, not host-root, semantics.
* install creates exactly the recorded directories/modes and symlink strings;
  it never writes/chmods regular files or the original source payload. It is
  restartable, but refuses existing conflicting links or unexpected entries.
* verify inventories only native-root, checking lstat types, exact directory
  and link modes/strings, canonical file SHA/modes, and every entry's device
  against epoch's device. The caller must establish that epoch is on tmpfs;
  same-device checks also permit ordinary temporary filesystems in unit tests.
  No redundant whole-payload hashing or host-root fallback is performed.
* launcher(text, old, epoch, legacy_theory_alias=None) changes only the epoch
  spelling and the exact original bwrap root prefix. An optional absolute alias
  adds one read-only bind of the existing RAM theory tree. Existing args,
  mounts, clocks and native command stay inside the original parent interval.
  No per-file native overlays.

mount_targets must include the original R/Q/tmp aliases AND epoch itself,
plus legacy_theory_alias when supplied to launcher.
/tmp, the HOL scratch directory, /proc, /sys and /dev are added automatically.
These are empty mountpoint directories, not recursively copied host trees.
The existing launcher must create /tmp aliases AFTER its writable /tmp bind.
The caller owns layout freezing, RAM admission (45 GiB effective cap), native
ABI/dependency qualification, and all launches; this module starts no process.

_capture is the same implementation with an injected virtual host and pin
sets, solely to permit small synthetic tests without parsing a legacy config.
"""

from collections import deque
import hashlib
import os
from pathlib import Path, PurePosixPath
import stat


ROOT = 'native-root'
SCHEMA = 'task24-native-root-v1'
RECURSIVE_LIMIT = 256 * 1024 * 1024
PINS = ('/bin/sh', '/usr/bin/stat', '/usr/bin/env')
OS_DATA = tuple('/etc/' + name for name in (
    'ld.so.cache', 'nsswitch.conf', 'passwd', 'group', 'localtime', 'timezone',
    'hosts', 'host.conf', 'gai.conf', 'resolv.conf', 'locale.alias')) + (
        '/usr/share/locale/locale.alias',)
TREES = ('/usr/lib/locale', '/usr/lib/aarch64-linux-gnu/gconv')
ARCH = '/usr/lib/aarch64-linux-gnu'
MOUNTS = ('/tmp', '/home/lukasz/.cache/hol4/scratch', '/proc', '/sys', '/dev')


def _require(ok, message):
    if not ok:
        raise ValueError(message)


def _sha(path):
    h = hashlib.sha256()
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    with os.fdopen(fd, 'rb') as stream:
        _require(stat.S_ISREG(os.fstat(stream.fileno()).st_mode),
                 'hash source is not a regular file')
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def _absolute(path):
    _require(isinstance(path, str) and path.startswith('/') and
             not path.startswith('//') and '\0' not in path,
             'expected absolute virtual path')
    return path


def _relative(name):
    _require(isinstance(name, str) and '\0' not in name and
             str(PurePosixPath(name)) == name and
             not name.startswith('/') and '..' not in name.split('/'),
             'unsafe root-relative path')
    return name


def _plain(base, name):
    """Construct a physical path with NO symlink parents (including base)."""
    path = Path(base)
    _require(path.is_absolute() and '..' not in path.parts,
             'physical base must be absolute/canonical')
    for parent in reversed((path,) + tuple(path.parents)):
        _require(stat.S_ISDIR(parent.lstat().st_mode),
                 'symbolic/non-directory physical parent')
    for part in _relative(name).split('/'):
        path = path / part
        if os.path.lexists(path):
            _require(not stat.S_ISLNK(path.lstat().st_mode),
                     'symbolic physical path')
    return path


def _public(path):
    """Never read private trees, credentials, or pseudofs as native data."""
    parts = PurePosixPath(path).parts
    forbidden = {'shadow', 'shadow-', 'gshadow', 'gshadow-', '.ssh', '.gnupg',
                 'credentials', 'private', 'secrets'}
    _require(not forbidden.intersection(parts), 'private native target')
    allowed = (path == '/' or path in ('/etc', '/run', '/run/systemd',
               '/run/systemd/resolve') or path in OS_DATA or
               path in ('/run/systemd/resolve/resolv.conf',
                        '/run/systemd/resolve/stub-resolv.conf') or
               any(path == prefix or path.startswith(prefix + '/')
                   for prefix in ('/usr', '/lib', '/lib64', '/bin', '/sbin')))
    _require(allowed, 'non-system/private native target: ' + path)


def _walk(path, lookup, link, directory):
    """Resolve componentwise, with absolute links anchored at virtual /."""
    pending = deque(_absolute(path).split('/')[1:])
    current = []
    hops = 0
    while pending:
        part = pending.popleft()
        if part in ('', '.'):
            continue
        if part == '..':
            if current:
                current.pop()
            continue
        candidate = '/' + '/'.join(current + [part])
        kind, value = lookup(candidate)
        if kind == 'link':
            hops += 1
            _require(hops <= 40, 'native symlink loop/chain too long')
            target = link(candidate, value)
            _require(isinstance(target, str) and target and '\0' not in target,
                     'invalid symlink target')
            if target.startswith('/'):
                current = []
            pending.extendleft(reversed(target.split('/')))
        else:
            _require(kind == 'dir' or not pending,
                     'non-directory native path component')
            current.append(part)
            if kind == 'dir':
                directory(candidate, value)
    return '/' + '/'.join(current)


def _key(path):
    return ROOT + (path if path != '/' else '')


def capture(staging, files, external, mount_targets):
    return _capture(staging, files, external, mount_targets)


def _capture(staging, files, external, mount_targets, *, host_root=Path('/'),
             pins=PINS, os_data=OS_DATA, trees=TREES, arch=ARCH,
             recursive_limit=RECURSIVE_LIMIT):
    staging, host_root = Path(staging).absolute(), Path(host_root).absolute()
    root = _plain(staging, ROOT)
    _require(not os.path.lexists(root), 'native root already exists')
    root.mkdir()
    layout = dict(schema=SCHEMA, root=ROOT, dirs={}, links={}, files={},
                  mount_targets=[], absent=[], recursive_bytes=0,
                  recursive_limit=recursive_limit)
    entries = layout['files']
    additions = {}
    recursive_seen = set()
    donors = {}
    device = staging.stat().st_dev
    # Only the small host snapshot set is inspected, never the large payload.
    for name, item in files.items():
        if name.startswith('host/'):
            donor = _plain(staging, name)
            info = donor.lstat()
            _require(stat.S_ISREG(info.st_mode) and info.st_dev == device,
                     'host snapshot is not a local regular file')
            _require(Path(item['source']) == donor,
                     'host snapshot source is not strictly in staging')
            donors.setdefault((item['sha256'], stat.S_IMODE(info.st_mode)),
                              donor)

    def directory(path, info):
        mode = stat.S_IMODE(info.st_mode)
        key = _key(path)
        _require(key not in layout['links'] and key not in entries,
                 'directory topology conflict')
        _require(key not in layout['dirs'] or layout['dirs'][key] == mode,
                 'directory mode drift')
        layout['dirs'][key] = mode

    directory('/', host_root.lstat())

    def lookup(path):
        _public(path)
        info = (host_root / path[1:]).lstat()
        if stat.S_ISLNK(info.st_mode):
            return 'link', info
        if stat.S_ISDIR(info.st_mode):
            return 'dir', info
        _require(stat.S_ISREG(info.st_mode), 'non-regular native source')
        return 'file', info

    def link(path, info):
        key = _key(path)
        target = os.readlink(host_root / path[1:])
        record = dict(target=target, mode=stat.S_IMODE(info.st_mode))
        _require(key not in entries and key not in layout['dirs'] and
                 (key not in layout['links'] or
                  layout['links'][key] == record),
                 'native link drift/conflict')
        layout['links'][key] = record
        return target

    def resolve(path):
        # All physical parent paths traversed here have been resolved already;
        # never let the host interpret an absolute symlink in the fake host.
        return _walk(path, lookup, link, directory)

    def pin(original, expected=None, snapshot=None, recursive=False):
        canonical = resolve(original)
        source = host_root / canonical[1:]
        info = source.lstat()
        if stat.S_ISDIR(info.st_mode):
            _require(expected is None, 'old pin is not a regular file')
            return canonical, True
        _require(stat.S_ISREG(info.st_mode), 'pin is not a regular file')
        mode = stat.S_IMODE(info.st_mode)
        key = _key(canonical)
        retained_size = (entries[key]['size'] if key in entries else
                         _plain(staging, snapshot).lstat().st_size
                         if snapshot is not None else info.st_size)
        if recursive and canonical not in recursive_seen:
            recursive_seen.add(canonical)
            layout['recursive_bytes'] += retained_size
            _require(layout['recursive_bytes'] <= recursive_limit,
                     'recursive native snapshot exceeds byte limit')
        provenance = dict(original=original, old_snapshot=snapshot,
                          pin='old' if expected is not None else 'new')
        if key in entries:
            record = entries[key]
            _require(record['mode'] == mode and
                     (expected is None or record['sha256'] == expected),
                     'conflicting canonical native pin')
            provenance['snapshot'] = record['snapshot']
            record['provenance'].append(provenance)
            return canonical, False
        identity = expected if expected is not None else _sha(source)
        donor = (_plain(staging, snapshot) if snapshot is not None else
                 donors.get((identity, mode)))
        target = _plain(staging, key)
        target.parent.mkdir(parents=True, exist_ok=True)
        if donor is not None:
            _require(stat.S_IMODE(donor.lstat().st_mode) == mode and
                     donor.stat().st_dev == device and _sha(donor) == identity,
                     'old native snapshot hash/mode drift')
            os.link(donor, target)
            chosen = str(donor.relative_to(staging))
        else:
            # New files only: never link live host inodes, even on same device.
            fd = os.open(source, os.O_RDONLY | os.O_NOFOLLOW)
            with os.fdopen(fd, 'rb') as inp, target.open('xb') as out:
                copied = 0
                for block in iter(lambda: inp.read(1024 * 1024), b''):
                    copied += len(block)
                    _require(copied <= info.st_size, 'native source grew')
                    out.write(block)
                _require(copied == info.st_size, 'native source shrank')
                out.flush()
                os.fsync(out.fileno())
            os.chmod(target, mode)
            chosen = None
        _require(_sha(target) == identity, 'native copy readback mismatch')
        if expected is None:
            _require(_sha(source) == identity and
                     stat.S_IMODE(source.lstat().st_mode) == mode,
                     'new native source drift')
        provenance['snapshot'] = chosen
        byte_origin = 'old' if chosen and chosen.startswith('host/') else 'new'
        entries[key] = dict(canonical=canonical, native_root_rel=key,
                            sha256=identity, mode=mode, snapshot=chosen,
                            size=target.stat().st_size,
                            byte_origin=byte_origin,
                            provenance=[provenance])
        additions[key] = dict(source=str(target), sha256=identity)
        donors.setdefault((identity, mode), target)
        return canonical, False

    for ordinal, (original, expected) in enumerate(sorted(external.items())):
        _absolute(original)
        if any(part.startswith('python')
               for part in PurePosixPath(original).parts):
            continue
        snapshot = 'host/%04d-%s' % (ordinal, PurePosixPath(original).name)
        _require(snapshot in files and files[snapshot]['sha256'] == expected,
                 'missing/conflicting old host snapshot')
        pin(original, expected, snapshot)
    for original in pins:
        _, is_dir = pin(original)
        _require(not is_dir, 'required native executable is a directory')

    def optional(original):
        try:
            return resolve(original)
        except FileNotFoundError:
            layout['absent'].append(original)
            return None

    for original in os_data:
        if optional(original) is not None:
            _, is_dir = pin(original)
            _require(not is_dir, 'OS data pin is a directory')

    def tree(original, ancestors=()):
        canonical, is_dir = pin(original, recursive=True)
        if is_dir:
            _require(canonical not in ancestors, 'recursive native link cycle')
            for child in sorted((host_root / canonical[1:]).iterdir()):
                tree(canonical.rstrip('/') + '/' + child.name,
                     ancestors + (canonical,))

    for original in trees:
        if optional(original) is not None:
            tree(original)
    if arch is not None and optional(arch) is not None:
        canonical = resolve(arch)
        for child in sorted((host_root / canonical[1:]).iterdir()):
            if child.match('libnss*.so*'):
                _, is_dir = pin(canonical + '/' + child.name, recursive=True)
                _require(not is_dir, 'NSS library is a directory')

    def mount_lookup(path):
        key = _key(path)
        if key in layout['links']:
            return 'link', layout['links'][key]
        _require(key not in entries, 'mountpoint overlaps native regular file')
        layout['dirs'].setdefault(key, 0o1777 if path == '/tmp' else 0o755)
        return 'dir', None

    for original in sorted(set(map(str, mount_targets)) | set(MOUNTS)):
        _walk(original, mount_lookup, lambda p, r: r['target'],
              lambda p, i: None)
        layout['mount_targets'].append(original)
    _validate(layout)
    # Dirs only: links must wait until AFTER controller.prepare.
    _directories(staging, layout)
    _require(all(_plain(staging, key).stat().st_dev == device
                 for key in entries), 'non-local captured native file')
    _require(not set(additions).intersection(files), 'native config collision')
    files.update(additions)
    return layout


def _validate(layout):
    _require(layout['schema'] == SCHEMA and layout['root'] == ROOT,
             'unknown native layout')
    kinds = {}
    for kind in ('dirs', 'links', 'files'):
        for key in layout[kind]:
            _relative(key)
            _require(key == ROOT or key.startswith(ROOT + '/'),
                     'entry outside native root')
            _require(key not in kinds, 'overlapping native entries')
            kinds[key] = kind
    _require(kinds.get(ROOT) == 'dirs', 'missing native root directory')
    for key in kinds:
        if key != ROOT:
            _require(kinds.get(str(PurePosixPath(key).parent)) == 'dirs',
                     'noncanonical/symbolic native parent')
    for key, record in layout['files'].items():
        _require(record['canonical'] == '/' + key[len(ROOT) + 1:] and
                 record['native_root_rel'] == key,
                 'noncanonical native file registration')

    def lookup(path):
        key = _key(path)
        _require(key in kinds, 'dangling native alias: ' + path)
        return ({'dirs': 'dir', 'links': 'link', 'files': 'file'}[kinds[key]],
                layout['links'].get(key))

    for key in layout['links']:
        _walk('/' + key[len(ROOT) + 1:], lookup,
              lambda p, r: r['target'], lambda p, i: None)


def _directories(epoch, layout, modes=True):
    for key, mode in sorted(layout['dirs'].items(),
                            key=lambda kv: (kv[0].count('/'), kv[0])):
        path = _plain(epoch, key)
        if not path.exists():
            path.mkdir()
        _require(stat.S_ISDIR(path.lstat().st_mode), 'wrong native directory')
    if modes:
        _directory_modes(epoch, layout)


def _directory_modes(epoch, layout):
    # Apply restrictive modes only AFTER populating the tree, deepest first.
    for key in sorted(layout['dirs'], key=lambda k: (-k.count('/'), k)):
        path = _plain(epoch, key)
        mode = layout['dirs'][key]
        if stat.S_IMODE(path.lstat().st_mode) != mode:
            os.chmod(path, mode)


def _inventory(epoch, layout, incomplete=False, hashes=True):
    """Never traverse symlink directories, including absolute aliases."""
    device = Path(epoch).lstat().st_dev
    expected = {key: kind for kind in ('dirs', 'links', 'files')
                for key in layout[kind]}
    seen = set()
    todo = [Path(epoch) / ROOT]
    while todo:
        path = todo.pop()
        key = str(path.relative_to(epoch))
        _require(key in expected, 'unexpected native entry: ' + key)
        info = path.lstat()
        _require(info.st_dev == device, 'non-RAM/root-device native entry')
        kind = expected[key]
        seen.add(key)
        mode = stat.S_IMODE(info.st_mode)
        if kind == 'dirs':
            _require(stat.S_ISDIR(info.st_mode), 'native directory type drift')
            if not incomplete:
                _require(mode == layout['dirs'][key],
                         'native directory mode drift')
            todo.extend(path.iterdir())
        elif kind == 'links':
            record = layout['links'][key]
            _require(stat.S_ISLNK(info.st_mode) and
                     os.readlink(path) == record['target'] and
                     mode == record['mode'], 'native symlink drift')
        else:
            record = layout['files'][key]
            _require(stat.S_ISREG(info.st_mode) and mode == record['mode'],
                     'native regular file type/mode drift')
            _require(info.st_size == record['size'],
                     'native file size/SHA drift')
            if hashes:
                _require(_sha(path) == record['sha256'],
                         'native file SHA drift')
    required = set(layout['files']) if incomplete else set(expected)
    _require(required <= seen, 'missing native entries')


def install(epoch, layout):
    _validate(layout)
    epoch = Path(epoch).absolute()
    # Preflight existing entries before any mutations; prepare already checked
    # regular-file hashes. This inventory deliberately does not rehash them.
    _plain(epoch, ROOT)
    if os.path.lexists(epoch / ROOT):
        _inventory(epoch, layout, incomplete=True, hashes=False)
    else:
        _require(not layout['files'], 'prepare did not install native files')
    _directories(epoch, layout, modes=False)
    for key, record in sorted(layout['links'].items()):
        parent = _plain(epoch, str(PurePosixPath(key).parent))
        path = parent / PurePosixPath(key).name
        if os.path.lexists(path):
            _require(stat.S_ISLNK(path.lstat().st_mode) and
                     os.readlink(path) == record['target'],
                     'conflicting installed native link')
        else:
            os.symlink(record['target'], path)
    _directory_modes(epoch, layout)


def verify(epoch, layout):
    _validate(layout)
    epoch = Path(epoch).absolute()
    _plain(epoch, ROOT)
    _inventory(epoch, layout)
    return True


def launcher(text, old, epoch, *, legacy_theory_alias=None):
    if legacy_theory_alias is not None:
        alias = _absolute(legacy_theory_alias)
        _require(str(PurePosixPath(alias)) == alias and alias != '/' and
                 '..' not in alias.split('/') and
                 not any(c in alias for c in "\"'\\$`") and
                 all(c.isprintable() for c in alias),
                 'unsafe legacy theory alias')
    text = text.replace(str(old), str(epoch))
    original = ('exec /usr/bin/bwrap --die-with-parent '
                '--ro-bind / / --dev /dev ')
    _require(text.count(original) == 1, 'unknown sandbox launcher')
    replacement = ('exec /usr/bin/bwrap --die-with-parent '
                   '--ro-bind "$E/native-root" / --proc /proc '
                   '--ro-bind /sys /sys --dev /dev --ro-bind "$E" "$E" ')
    if legacy_theory_alias is not None:
        replacement += ('--ro-bind "$E/payload/theories" "' +
                        legacy_theory_alias + '" ')
    return text.replace(original, replacement)
