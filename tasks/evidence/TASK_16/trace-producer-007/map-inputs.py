#!/usr/bin/env python3
"""Pin private runtime inputs as the launcher sees them inside its bind mount."""
from pathlib import Path
import hashlib
import json
import os

here = Path(__file__).resolve().parent
base = here.parent / 'reader-certification-008'
old = '/tmp/task16-witness-timing-current/'
new = '/tmp/task16-trace-runtime-007/'
mounted = '/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task05-integration-002/'
replacements = {
    str(base / 'launch.sh'): str(here / 'launch.sh'),
    str(base / 'trial.py'): str(here / 'trial.py'),
    str(base / 'pre-exec.py'): str(here / 'pre-exec.py'),
    str(base / 'stage/PublicMain.sml'): str(here / 'PublicMain.sml'),
    str(base / 'stage/cold-main.sml'): str(here / 'cold-main.sml'),
}
entries, links, diffs = {}, {}, []
def pin(path, expected=None, origin=None):
    p = Path(path)
    if p.is_symlink():
        target = os.readlink(p)
        links[str(p)] = target
        if target.startswith(mounted):
            p = Path(new + target[len(mounted):])
        elif not os.path.isabs(target):
            p = p.parent / target
        else:
            p = Path(target)
    if not p.is_file():
        raise FileNotFoundError(p)
    h = hashlib.sha256()
    with p.open('rb') as f:
        for block in iter(lambda: f.read(1024 * 1024), b''):
            h.update(block)
    digest = h.hexdigest()
    entries[str(p)] = digest
    if expected is not None and digest != expected:
        diffs.append((origin, str(p), expected, digest))

for row in (base / 'timing-inputs.sha256').read_text().splitlines():
    h, path = row.split('  ', 1)
    target = replacements.get(path, new + path[len(old):]
                              if path.startswith(old) else path)
    if target != str(here / 'trial.py'):
        pin(target, h, path)
for name in ('launch.sh','pre-exec.py','analyze.py',
             'analyze_union.py','test_analyze.py','test_union.py',
             'map-inputs.py','clock.c','clock.so','quse.sml','quse.sig',
             'Context.sml','TheoryReader.sml','TheoryReader.sig','DB.sml',
             'DB.sig','hol.ML','PublicMain.sml','cold-main.sml','PLAN.md',
             'expected-reader-events.txt','entry-run.sml',
             'stage-profile.py','staged-descriptors.log', 'SOURCE_AUDIT.md',
             'expected-heap-trace.json', 'heap-build-2.log',
             'heap-reactivation-2.log', 'real-module-preflight-2.log',
             'callback-selftest.log'):
    pin(here / name)
for name in ('bin/hol','bin/hol.state0','tools-poly/hol.ML',
             'tools-poly/poly/quse.sml','tools-poly/poly/quse.sig',
             'src/prekernel/Context.sml','src/postkernel/TheoryReader.sml',
             'src/postkernel/DB.sml',
             'src/holyhammer/public-consumer-current/entry-run.sml'):
    pin(new + name)
for row in (here / 'staged-descriptors.log').read_text().splitlines():
    digest, path = row.split('  ', 1)
    source, target = path.split(' -> ', 1)
    pin(target, digest, source)
(here / 'symlinks.json').write_text(json.dumps(links, indent=2, sort_keys=True)+'\n')
pin(here / 'symlinks.json')
(here / 'timing-inputs.sha256').write_text(''.join(
    f'{digest}  {path}\n' for path,digest in sorted(entries.items())))
(here / 'mapped-differences.tsv').write_text(''.join(
    '\t'.join(row)+'\n' for row in diffs))
print('pinned files:', len(entries), 'runtime symlinks:', len(links),
      'changed inputs:', len(diffs))
