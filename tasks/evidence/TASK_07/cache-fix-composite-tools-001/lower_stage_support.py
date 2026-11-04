"""Copy verified qualifier sources and one runtime machine-learning tree."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat


NAMES = {'Reference.sml', 'Qualification.sml', 'TrackedLoad.sml', 'TieWitness.sml',
         'RunSelftest.sml', 'RunEntry.sml', 'Holmakefile'}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def snapshot(root):
    if root.is_symlink() or not root.is_dir():
        raise ValueError('tree root is unsafe: ' + str(root))
    entries = {}
    for path in [root, *sorted(root.rglob('*'))]:
        st = path.lstat()
        row = {'mode': stat.S_IMODE(st.st_mode), 'uid': st.st_uid, 'gid': st.st_gid,
               'mtime_ns': st.st_mtime_ns, 'xattrs': {
                   key: os.getxattr(path, key, follow_symlinks=False).hex()
                   for key in sorted(os.listxattr(path, follow_symlinks=False))}}
        if stat.S_ISREG(st.st_mode):
            row.update({'type': 'file', 'size': st.st_size, 'sha256': digest(path)})
        elif stat.S_ISDIR(st.st_mode):
            row['type'] = 'directory'
        else:
            raise ValueError('non-regular tree entry: ' + str(path))
        entries[str(path.relative_to(root))] = row
    return entries


def prepare(source, expected_manifest, machine, output):
    manifest = source / 'SOURCE.json'
    if manifest.is_symlink() or digest(manifest) != expected_manifest:
        raise ValueError('source stage manifest differs')
    data = json.loads(manifest.read_bytes())
    if (data.get('schema') != 'task07-qualification-source-stage-v1' or
            set(data['files']) != NAMES or
            {path.name for path in source.iterdir()} != NAMES | {'SOURCE.json'}):
        raise ValueError('source stage entries differ')
    for name in NAMES:
        path = source / name
        if path.is_symlink() or not path.is_file() or digest(path) != data['files'][name]:
            raise ValueError('source stage differs: ' + name)
    baseline = snapshot(machine)
    stage = output / 'stage'
    stage.mkdir()
    for name in NAMES:
        shutil.copyfile(source / name, stage / name)
    private_machine = output / 'machine'
    shutil.copytree(machine, private_machine, symlinks=False, copy_function=shutil.copy2)
    if snapshot(machine) != baseline or snapshot(private_machine) != baseline:
        raise ValueError('machine-learning tree changed during copy')
    if digest(manifest) != expected_manifest:
        raise ValueError('source manifest changed')
    for name in NAMES:
        original, copied = source / name, stage / name
        if (original.is_symlink() or not original.is_file() or copied.is_symlink() or
                not copied.is_file() or digest(original) != data['files'][name] or
                digest(copied) != data['files'][name]):
            raise ValueError('source changed during copy: ' + name)
    return baseline, data['files']
