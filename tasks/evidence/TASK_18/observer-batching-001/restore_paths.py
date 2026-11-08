#!/usr/bin/env python3
"""Verify finite retained inputs; optionally restore only recorded owner paths."""
from pathlib import Path
import argparse, hashlib, json, shutil
root = Path(__file__).resolve().parent
manifest = json.loads((root / 'RELOCATION.json').read_text())
parser = argparse.ArgumentParser()
parser.add_argument('--restore', action='store_true')
args = parser.parse_args()
owner = Path(manifest['retained'])
original = Path(manifest['original_worktree'])
for entry in manifest['files']:
    relative = Path(entry['relative'])
    assert not relative.is_absolute() and '..' not in relative.parts
    source = owner / relative
    assert hashlib.sha256(source.read_bytes()).hexdigest() == entry['sha256']
    if args.restore:
        target = original / relative
        if target.exists():
            assert target.is_file()
            assert hashlib.sha256(target.read_bytes()).hexdigest() == entry['sha256'], target
        else:
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, target)
print('Verified', len(manifest['files']), 'retained files;',
      'restored finite original paths' if args.restore else 'no writes')
