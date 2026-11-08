#!/usr/bin/env python3
"""Verify retention; explicitly restore only immutable declared hardlinks."""
from pathlib import Path
import argparse
import hashlib
import json
import os

here = Path(__file__).resolve().parent
manifest = json.loads((here / 'RELOCATION.json').read_text())
owner = Path(manifest['retained'])
target_root = Path(manifest['original_worktree'])
parser = argparse.ArgumentParser()
parser.add_argument('--restore', action='store_true')
args = parser.parse_args()

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def valid_relative(value):
    path = Path(value)
    assert not path.is_absolute() and '..' not in path.parts
    assert '.git' not in path.parts
    return path

pairs = []
for entry in manifest['files']:
    relative = valid_relative(entry['relative'])
    source = owner / relative
    assert source.is_file() and not source.is_symlink(), source
    assert sha(source) == entry['sha256'], source
    pairs.append((source, target_root / relative, entry['sha256']))

if args.restore:
    # A live Git checkout must never become a mutable alias of retained files.
    git_path = target_root / '.git'
    assert not (git_path.exists() or git_path.is_symlink()), \
        'refuse live .git worktree'
    assert not target_root.is_symlink(), 'refuse symlink target root'
    # Check every destination and ancestor before writing any hardlink.
    for source, target, expected in pairs:
        parent = target.parent
        while parent != target_root.parent:
            assert not parent.is_symlink(), parent
            if parent.exists():
                assert parent.is_dir(), parent
            parent = parent.parent
        if target.exists() or target.is_symlink():
            assert target.is_file() and not target.is_symlink(), target
            assert sha(target) == expected, target
    for source, target, expected in pairs:
        if not target.exists():
            target.parent.mkdir(parents=True, exist_ok=True)
            os.link(source, target)
        assert sha(target) == expected, target

print('Verified', len(pairs), 'files;',
      'restored immutable hardlinks' if args.restore else 'no writes')
