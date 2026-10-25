#!/usr/bin/env python3
"""Link checked identical NEW prepared/material config pairs; never raw rows."""
import os
from pathlib import Path
import shutil
import controller as c
import screen

HERE = Path(__file__).resolve().parent
BASE = screen.ROOT / '.agent-files/artifacts/task31/reference-refresh'
REPORT = HERE / 'retained-config-dedup-004.json'
c.require(not REPORT.exists(), 'already recorded')
pairs = [(BASE / ('native-driver-qualification-%03d' % i) / 'materials',
          BASE / ('native-driver-qualification-%03d' % i) / 'epoch')
         for i in (2, 3, 4)]
pairs.append((BASE / 'controller-materials-005', BASE / 'benchmark-004'))
checked = []
for materials, epoch in pairs:
    source, target = materials / 'config.json', epoch / 'config.json'
    expected = c.load(materials / 'preflight.json')['config_sha256']
    c.require(c.sha(source) == c.sha(target) == expected and
              source.stat().st_mode == target.stat().st_mode and
              source.stat().st_dev == target.stat().st_dev and
              not source.is_symlink() and not target.is_symlink(), 'drift')
    checked.append((source, target, expected))
before = shutil.disk_usage(BASE).free
for source, target, expected in checked:
    temporary = target.with_name(target.name + '.dedup-new')
    os.link(source, temporary)
    os.replace(temporary, target)
    c.sync_dir(target.parent)
    c.require(c.sha(target) == expected, 'readback drift')
c.put(REPORT, dict(linked_pairs=len(checked), free_disk_before=before,
    free_disk_after=shutil.disk_usage(BASE).free, byte_mode_readback=True,
    benchmark003_modified=False, raw_rows_modified=False))
print('checked immutable config links:', len(checked))
