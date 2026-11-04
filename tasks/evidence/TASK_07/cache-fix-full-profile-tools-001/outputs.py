#!/usr/bin/env python3
"""Reserve a fresh owned output directory and check no destination exists."""
import json
import os
import re
import stat
import sys
from pathlib import Path

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07')
NAMES = {
    'develop': ('reference-audit.jsonl', 'reference-rows.tsv', 'goal-identities.jsonl',
                'matrix.jsonl', 'provider-loads.jsonl', 'bootstrap.json', 'preload.jsonl',
                'reference-metrics.jsonl'),
    'candidate': ('natural-audit.jsonl', 'direct-audit.jsonl', 'direct-rankings.jsonl',
                  'goal-identities.jsonl', 'matrix.jsonl', 'provider-loads.jsonl', 'bootstrap.json',
                  'module-loads.jsonl', 'preload.jsonl',
                  'reference-metrics.jsonl', 'direct-metrics.jsonl'),
}


def checked_root(root):
    root = Path(root)
    if not root.is_absolute():
        raise ValueError('root is not absolute')
    for part in (root, *root.parents):
        info = part.lstat()
        if stat.S_ISLNK(info.st_mode) or not stat.S_ISDIR(info.st_mode):
            raise ValueError('unsafe root ancestor: ' + str(part))
    return root.resolve(strict=True)


def reserve(root, name, arm):
    root = checked_root(root)
    if arm not in NAMES or not re.fullmatch(r'direct-comparison-(develop|candidate)-[0-9]{3}', name):
        raise ValueError('invalid output directory')
    if not name.startswith('direct-comparison-' + arm + '-'):
        raise ValueError('arm and output directory differ')
    if len(set(NAMES[arm])) != len(NAMES[arm]):
        raise ValueError('output destinations overlap')
    target = root / name
    target.mkdir(mode=0o700, exist_ok=False)
    destinations = {leaf: str(target / leaf) for leaf in NAMES[arm]}
    if any(os.path.lexists(value) for value in destinations.values()):
        raise ValueError('output destination exists')
    plan = {'arm': arm, 'directory': str(target), 'outputs': destinations}
    with (target / 'OUTPUTS.json').open('x', encoding='utf-8') as stream:
        json.dump(plan, stream, sort_keys=True, indent=2)
        stream.write('\n')
        stream.flush()
        os.fsync(stream.fileno())
    return plan


def verify(root, plan):
    root = checked_root(root)
    if not isinstance(plan, dict) or set(plan) != {'arm', 'directory', 'outputs'}:
        raise ValueError('output plan schema differs')
    if plan['arm'] not in NAMES or not isinstance(plan['directory'], str):
        raise ValueError('invalid output arm or directory')
    target = Path(plan['directory'])
    if (target.parent != root or not re.fullmatch(
            r'direct-comparison-' + plan['arm'] + r'-[0-9]{3}', target.name)):
        raise ValueError('output directory mismatch')
    if target.is_symlink() or not target.is_dir() or target.stat().st_uid != os.getuid():
        raise ValueError('output directory is not task-owned')
    if stat.S_IMODE(target.stat().st_mode) != 0o700:
        raise ValueError('output directory mode differs')
    descriptor = os.open(target / 'OUTPUTS.json', os.O_RDONLY | os.O_NOFOLLOW)
    try:
        if not stat.S_ISREG(os.fstat(descriptor).st_mode):
            raise ValueError('output plan is not regular')
        with os.fdopen(descriptor, 'r', encoding='utf-8') as stream:
            descriptor = -1
            if json.load(stream) != plan:
                raise ValueError('output plan content differs')
    finally:
        if descriptor >= 0:
            os.close(descriptor)
    expected = {name: str(target / name) for name in NAMES[plan['arm']]}
    if plan['outputs'] != expected or sorted(p.name for p in target.iterdir()) != ['OUTPUTS.json']:
        raise ValueError('output paths or contents differ')
    if any(os.path.lexists(value) for value in expected.values()):
        raise ValueError('output destination exists')
    return expected


def main():
    if len(sys.argv) != 3:
        raise SystemExit('usage: outputs.py develop|candidate direct-comparison-ARM-NNN')
    reserve(ROOT, sys.argv[2], sys.argv[1])


if __name__ == '__main__':
    main()
