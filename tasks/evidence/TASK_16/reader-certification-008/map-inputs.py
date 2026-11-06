#!/usr/bin/env python3
"""Retarget existing reviewed input list and record changed runtime hashes."""
from pathlib import Path
import hashlib
import sys

root = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_16')
here = root / 'reader-certification-008'
base = root / 'public-cold-boundary-001'
old_runtime = '/tmp/task16-corrected-current/'
new_runtime = '/tmp/task16-witness-timing-current/'
replace = {
    str(base / 'stage/PublicMain.sml'): str(here / 'stage/PublicMain.sml'),
    str(base / 'cold-main.sml'): str(here / 'stage/cold-main.sml'),
    str(base / 'launch.sh'): str(here / 'launch.sh'),
    str(base / 'trial.py'): str(here / 'trial.py'),
    str(base / 'pre-exec.py'): str(here / 'pre-exec.py'),
}
entries = {}
differences = []
for line in (base / 'timing-inputs.sha256').read_text().splitlines():
    old_hash, path = line.split('  ', 1)
    if path == old_runtime + 'bin/hol.state':
        continue  # Not used by the kernel-base driver; kernel build removed it.
    target = replace.get(path, path.replace(old_runtime, new_runtime, 1)
                         if path.startswith(old_runtime) else path)
    p = Path(target)
    if not p.is_file():
        raise FileNotFoundError(target)
    h = hashlib.sha256()
    with p.open('rb') as f:
        for part in iter(lambda: f.read(1024 * 1024), b''):
            h.update(part)
    actual = h.hexdigest()
    if actual != old_hash:
        differences.append((path, target, old_hash, actual))
    entries[target] = actual
for p in sorted((here / 'stage').glob('*')):
    if p.is_file():
        entries[str(p)] = hashlib.sha256(p.read_bytes()).hexdigest()
for name in ('map-inputs.py', 'analyze.py', 'analyze-selftest.py'):
    p = here / name
    entries[str(p)] = hashlib.sha256(p.read_bytes()).hexdigest()
(here / 'timing-inputs.sha256').write_text(''.join(
    f'{digest}  {name}\n' for name, digest in sorted(entries.items())))
(here / 'mapped-differences.tsv').write_text(''.join(
    '\t'.join(row) + '\n' for row in differences))
print('mapped entries:', len(entries))
print('changed entries:', len(differences))
