#!/usr/bin/env python3
"""Create a verified local source-only copy without unrelated Git config."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import sys

BASE = Path(__file__).resolve().parent
SOURCE = BASE / 'merge-capture-001'
OUT = BASE / 'merge-capture-sanitized-002'
MANIFEST_HASH = '0dbaa3cd0859afb72f205ead596d2be8c7a03725045de6a1a2f729e75eb7ad1c'
EXCLUDED = {'git-config.txt'}

def sha(p):
    h = hashlib.sha256()
    with p.open('rb') as f:
        for block in iter(lambda: f.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()

def save(name, data):
    with (OUT / name).open('x') as f:
        json.dump(data, f, sort_keys=True, indent=2); f.write('\n')
        f.flush(); os.fsync(f.fileno())

def main():
    if sys.argv != [sys.argv[0], '--lane-allocated']:
        raise SystemExit('serial lane required')
    OUT.mkdir(mode=0o700)
    save('STARTED.json', {'script_sha256': sha(Path(__file__)),
                          'original_manifest_sha256': MANIFEST_HASH})
    try:
        if sha(SOURCE / 'manifest.json') != MANIFEST_HASH:
            raise RuntimeError('capture manifest drift')
        manifest = json.loads((SOURCE / 'manifest.json').read_text())
        if len(manifest['files']) != 926 or not EXCLUDED <= manifest['files'].keys():
            raise RuntimeError('unexpected original capture membership')
        v = os.statvfs(OUT)
        if v.f_bavail * v.f_frsize < 1024 ** 3:
            raise RuntimeError('insufficient disk headroom')
        records = {}
        for name, data in sorted(manifest['files'].items()):
            if name in EXCLUDED:
                continue
            rel = Path(name)
            if rel.is_absolute() or '..' in rel.parts:
                raise RuntimeError('unsafe source path: ' + name)
            source = SOURCE / rel; st = source.lstat()
            if not stat.S_ISREG(st.st_mode) or source.is_symlink():
                raise RuntimeError('nonregular source: ' + name)
            if sha(source) != data['sha256']:
                raise RuntimeError('source digest drift: ' + name)
            dest = OUT / 'files' / rel; dest.parent.mkdir(parents=True, exist_ok=True)
            with source.open('rb') as src, dest.open('xb') as dst:
                shutil.copyfileobj(src, dst, 1024 * 1024)
                dst.flush(); os.fsync(dst.fileno())
            capture_mode = stat.S_IMODE(st.st_mode)
            git_mode = 0o755 if capture_mode & 0o111 else 0o644
            os.chmod(dest, git_mode)
            if sha(dest) != data['sha256'] or sha(source) != data['sha256']:
                raise RuntimeError('copy/source drift: ' + name)
            records[name] = {'sha256': data['sha256'], 'mode': git_mode,
                             'capture_mode': capture_mode,
                             'source_mode': data.get('source_mode'), 'size': st.st_size}
        if sha(SOURCE / 'manifest.json') != MANIFEST_HASH:
            raise RuntimeError('capture manifest changed during copy')
        with (OUT / 'ORIGINAL_MANIFEST.json').open('xb') as dst:
            dst.write((SOURCE / 'manifest.json').read_bytes())
            dst.flush(); os.fsync(dst.fileno())
        if sha(OUT / 'ORIGINAL_MANIFEST.json') != MANIFEST_HASH:
            raise RuntimeError('manifest copy mismatch')
        save('SANITIZED.json', {'members': records, 'excluded': sorted(EXCLUDED),
             'original_manifest_sha256': MANIFEST_HASH,
             'mode_policy': 'Git 0644/0755 by capture executable bits; original modes recorded',
             'scope': 'local source capture; not full original capture, runtime or off-host backup'})
        save('COMPLETED.json', {'members': len(records),
             'sanitized_sha256': sha(OUT / 'SANITIZED.json')})
    except BaseException as exc:
        save('FAILED.json', {'error': repr(exc)})
        raise

if __name__ == '__main__':
    main()
