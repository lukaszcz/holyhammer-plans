#!/usr/bin/env python3
"""Deduplicate immutable final material/prepared copies, never external files.

Exclusive one-time storage operation after preparation, before any launch.
All names/modes/bytes stay identical. Shared copies are read-only to the native
sandbox; no failure log, historical attempt or live tool/source is touched.
This is local retention, not an independent/off-host backup.
"""
import os
from pathlib import Path
import shutil

import controller as c
import screen

HERE = Path(__file__).resolve().parent
BASE = screen.ROOT / '.agent-files/artifacts/task31/reference-refresh'
MATERIALS = BASE / 'controller-materials-004'
EPOCH = BASE / 'benchmark-003'
REPORT = HERE / 'retained-copy-dedup-003.json'


def main():
    c.require(not REPORT.exists(), 'deduplication receipt already exists')
    c.require(not list((EPOCH / 'rows').iterdir()) and
              not (EPOCH / 'execution.json').exists(), 'epoch already started')
    receipt = c.load(MATERIALS / 'preflight.json')
    pairs = []
    # Validate EVERY pair before replacing the first directory entry.
    for name, identity in receipt['files'].items():
        source, target = c.inside(MATERIALS, name), c.inside(EPOCH, name)
        c.require(source.is_file() and target.is_file() and
                  not source.is_symlink() and not target.is_symlink() and
                  source.stat().st_mode == target.stat().st_mode and
                  source.stat().st_dev == target.stat().st_dev and
                  c.sha(source) == c.sha(target) == identity,
                  'immutable pair drift: ' + name)
        pairs.append((name, source, target))
    before = shutil.disk_usage(BASE).free
    changed, logical_bytes = 0, 0
    for name, source, target in pairs:
        if os.path.samefile(source, target):
            continue
        temporary = target.with_name(target.name + '.dedup-new')
        os.link(source, temporary)
        os.replace(temporary, target)
        c.sync_dir(target.parent)
        changed += 1
        logical_bytes += source.stat().st_size
    c.verify_frozen(EPOCH)
    screen.verify(MATERIALS)
    c.put(REPORT, dict(schema='TASK18-immutable-copy-dedup-v1',
        native_launched=False, material_root=str(MATERIALS), epoch=str(EPOCH),
        linked_files=changed, deduplicated_logical_bytes=logical_bytes,
        free_disk_before=before, free_disk_after=shutil.disk_usage(BASE).free,
        tool_sha256=c.sha(Path(__file__)), files=receipt['files'],
        external_sources_linked=False, historical_attempts_modified=False,
        independently_backed_up=False))
    print(c.encode(dict(linked_files=changed,
        free_disk_after=shutil.disk_usage(BASE).free,
        native_launched=False, byte_readback=True)).decode().strip())


if __name__ == '__main__':
    main()
