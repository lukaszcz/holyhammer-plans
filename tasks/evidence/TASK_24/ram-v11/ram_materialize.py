"""Use the existing sealed-materializer input to controller.prepare on tmpfs."""
import os
from pathlib import Path
import shutil
import stat
import shlex

import controller as c


def materialize(source, staging, files):
    """Copy checked bytes once per SHA/mode, then hardlink identical donors.

    No live source is linked across devices or modified. No model/context is
    constructed. The resulting ordinary files contain exactly the old bytes.
    """
    groups = {}
    copied_bytes = 0
    for name, item in files.items():
        src = c.inside(source, name)
        c.require(c.sha(src) == item['sha256'], 'RAM donor source drift')
        mode = stat.S_IMODE(src.stat().st_mode)
        key = (item['sha256'], mode)
        target = c.inside(staging, name)
        target.parent.mkdir(parents=True, exist_ok=True)
        if key in groups:
            os.link(groups[key], target)
        else:
            with src.open('rb') as inp, target.open('xb') as out:
                shutil.copyfileobj(inp, out)
                out.flush()
                os.fsync(out.fileno())
            os.chmod(target, mode)
            groups[key] = target
            copied_bytes += target.stat().st_size
        c.require(c.sha(target) == item['sha256'], 'RAM copy readback mismatch')
        item['source'] = str(target.resolve())
    return dict(copied_bytes=copied_bytes, unique_hash_modes=len(groups),
                files=len(files), copies_verified=True)


def native_bindings(staging, external):
    """Map existing native host snapshots to original canonical paths.

    Python-prefixed files belong to the unmeasured validator/coordinator.
    Preserve the old snapshot numbering even when skipping those files.
    """
    targets = {}
    for index, (source, expected) in enumerate(sorted(external.items())):
        original = Path(source)
        if any(part.startswith('python') for part in original.parts):
            continue
        name = 'host/%04d-%s' % (index, original.name)
        c.require(c.sha(staging/name) == expected, 'native host snapshot drift')
        target = str(original.resolve(strict=True))
        c.require(c.sha(Path(target)) == expected, 'native live host drift')
        if target in targets:
            c.require(targets[target]['sha256'] == expected,
                      'conflicting native canonical target')
        else:
            targets[target] = dict(source=name, target=target, sha256=expected)
    return [targets[name] for name in sorted(targets)]


def launcher(text, old, epoch, bindings=()):
    text = text.replace(str(old), str(epoch))
    old_exec = 'exec /usr/bin/bwrap --die-with-parent --ro-bind / / --dev /dev '
    c.require(text.count(old_exec) == 1, 'unknown sandbox launcher')
    # --dev replaces /dev and hides its original shm tree. Restore the epoch
    # read-only, then the existing per-slot bind reopens only writable scratch.
    mounts = ''.join('--ro-bind ' + shlex.quote(str(epoch/item['source'])) +
                     ' ' + shlex.quote(item['target']) + ' ' for item in bindings)
    return text.replace(old_exec,
                        old_exec + '--ro-bind "$E" "$E" ' + mounts)


def replace_asset(staging, files, name, data):
    path = c.inside(staging, name)
    path.parent.mkdir(parents=True, exist_ok=True)
    mode = stat.S_IMODE(path.stat().st_mode) if path.exists() else 0o644
    # Never overwrite/chmod a deduplicated donor inode shared with another name.
    path.unlink(missing_ok=True)
    with path.open('xb') as stream:
        stream.write(data)
        stream.flush()
        os.fsync(stream.fileno())
    os.chmod(path, mode)
    files[name] = dict(source=str(path.resolve()), sha256=c.sha(path))
