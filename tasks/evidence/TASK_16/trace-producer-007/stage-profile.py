#!/usr/bin/env python3
"""Copy whole absent fixed-profile descriptor groups; preserve existing files."""
import hashlib
from pathlib import Path
import shutil

root = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
configured = root / '.agent-files/task05-integration-002'
source = Path('/tmp/task16-startup-current')
target = Path('/tmp/task16-trace-runtime-007')
paths = root / '.agent-files/tasks/evidence/TASK_07/population-work-current-candidate-001/qualification/load-paths.txt'
records = []
for path in paths.read_text().splitlines():
    try:
        rel = Path(path).relative_to(configured)
    except ValueError:
        continue
    src = source / rel / '.hol/objs'
    dest = target / rel / '.hol/objs'
    if not src.is_dir():
        continue
    dest.mkdir(parents=True, exist_ok=True)
    for ui in sorted(src.glob('*.ui')):
        stem = ui.name[:-3]
        group = [p for p in sorted(src.glob(stem + '.*')) if p.is_file()]
        if not any(p.name == stem + '.uo' for p in group):
            continue
        # A partial group is retained intact; the preflight will detect gaps.
        if any((dest / p.name).exists() or (dest / p.name).is_symlink()
               for p in group):
            continue
        for p in group:
            out = dest / p.name
            shutil.copy2(p, out)
            records.append(f'{hashlib.sha256(out.read_bytes()).hexdigest()}  {p} -> {out}')
print('\n'.join(records))
