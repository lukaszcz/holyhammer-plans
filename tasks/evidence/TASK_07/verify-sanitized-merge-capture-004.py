#!/usr/bin/env python3
"""Independently read back the source-only capture subset."""
import hashlib
import json
import os
from pathlib import Path
import stat
import sys

EXPECTED_ORIGINAL = '0dbaa3cd0859afb72f205ead596d2be8c7a03725045de6a1a2f729e75eb7ad1c'
EXPECTED_PRODUCER = '0c385d9e06faabfcf1ce14f9fef5d92abcfbf96d0cd646b2ca54f9039c4993ad'

def sha(p):
    h = hashlib.sha256()
    with p.open('rb') as f:
        for block in iter(lambda: f.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()

def verify(root):
    if os.path.lexists(root / 'FAILED.json'):
        raise ValueError('failed capture marker present')
    for name in ('STARTED.json', 'COMPLETED.json', 'SANITIZED.json',
                 'ORIGINAL_MANIFEST.json'):
        p = root / name
        if p.is_symlink() or not p.is_file():
            raise ValueError('missing or unsafe receipt: ' + name)
    started = json.loads((root / 'STARTED.json').read_text())
    completed = json.loads((root / 'COMPLETED.json').read_text())
    if (started['original_manifest_sha256'] != EXPECTED_ORIGINAL or
            started['script_sha256'] != EXPECTED_PRODUCER):
        raise ValueError('producer authority mismatch')
    sanitized = json.loads((root / 'SANITIZED.json').read_text())
    original = root / 'ORIGINAL_MANIFEST.json'
    if (sha(original) != EXPECTED_ORIGINAL or
            sanitized['original_manifest_sha256'] != EXPECTED_ORIGINAL or
            completed['sanitized_sha256'] != sha(root / 'SANITIZED.json')):
        raise ValueError('original manifest mismatch')
    expected = json.loads(original.read_text())['files']
    if sanitized['excluded'] != ['git-config.txt']:
        raise ValueError('unexpected exclusion')
    if sanitized['mode_policy'] != 'Git 0644/0755 by capture executable bits; original modes recorded':
        raise ValueError('unexpected mode policy')
    for name in sanitized['members']:
        rel = Path(name)
        if rel.is_absolute() or '..' in rel.parts or str(rel) != name:
            raise ValueError('unsafe member name')
    if set(sanitized['members']) != set(expected) - {'git-config.txt'}:
        raise ValueError('member set mismatch')
    if completed['members'] != len(sanitized['members']):
        raise ValueError('member count mismatch')
    files = root / 'files'
    if files.is_symlink() or not files.is_dir():
        raise ValueError('unsafe files directory')
    actual = set()
    for directory, dirs, names in os.walk(files, followlinks=False):
        for name in dirs:
            p = Path(directory) / name
            if p.is_symlink() or not p.is_dir():
                raise ValueError('unsafe member directory')
        for name in names:
            actual.add(str((Path(directory) / name).relative_to(files)))
    if actual != set(sanitized['members']):
        raise ValueError('extra or missing file')
    for name, row in sanitized['members'].items():
        rel = Path(name)
        p = files / rel; st = p.lstat()
        expected_mode = 0o755 if row['capture_mode'] & 0o111 else 0o644
        if (p.is_symlink() or not stat.S_ISREG(st.st_mode) or
                sha(p) != row['sha256'] or row['sha256'] != expected[name]['sha256'] or
                row['size'] != expected[name]['size'] or
                row['source_mode'] != expected[name].get('source_mode') or
                row['mode'] != expected_mode or
                bool(st.st_mode & 0o111) != bool(row['mode'] & 0o111) or
                st.st_size != row['size']):
            raise ValueError('member mismatch: ' + name)
    return len(actual)

if __name__ == '__main__':
    if len(sys.argv) != 2:
        raise SystemExit('usage: verify-sanitized-merge-capture-001.py DIRECTORY')
    print('verified sanitized members:', verify(Path(sys.argv[1])))
