#!/usr/bin/env python3
"""Checked storage-only dedup of NEW qualification/replacement immutable assets.

Never touches benchmark-003, its materials, any tool, log, resource or raw row.
Original materials-004 is a read-only donor. All new frozen asset bytes/modes
are verified before and after replacing directory entries. Local retention is
not an independent backup. Do not write/chmod any shared inode afterwards.
"""
import os
from pathlib import Path
import shutil

import controller as c
import screen

HERE = Path(__file__).resolve().parent
BASE = screen.ROOT / '.agent-files/artifacts/task31/reference-refresh'
REPORT = HERE / 'retained-copy-dedup-004.json'


def main():
    c.require(not REPORT.exists(), 'storage operation already recorded')
    donors = {}
    original = BASE / 'controller-materials-004'
    for name, identity in c.load(original / 'preflight.json')['files'].items():
        path = c.inside(original, name)
        donors[(identity, path.stat().st_mode)] = path
    roots = [(BASE / ('native-driver-qualification-%03d' % i) / 'materials',
              BASE / ('native-driver-qualification-%03d' % i) / 'epoch')
             for i in (2, 3, 4)]
    roots.append((BASE / 'controller-materials-005', BASE / 'benchmark-004'))
    planned = []
    for materials, epoch in roots:
        for name, identity in c.load(materials / 'preflight.json')['files'].items():
            for root in (materials, epoch):
                path = c.inside(root, name)
                c.require(path.is_file() and not path.is_symlink() and
                          c.sha(path) == identity, 'target drift: ' + str(path))
                key = identity, path.stat().st_mode
                donor = donors.setdefault(key, path)
                c.require(not donor.is_symlink() and c.sha(donor) == identity
                    and donor.stat().st_mode == path.stat().st_mode and
                    donor.stat().st_dev == path.stat().st_dev, 'donor drift')
                if not os.path.samefile(donor, path):
                    planned.append((donor, path, identity))
    before = shutil.disk_usage(BASE).free
    for donor, path, identity in planned:
        temporary = path.with_name(path.name + '.dedup-new')
        os.link(donor, temporary)
        os.replace(temporary, path)
        c.sync_dir(path.parent)
        c.require(c.sha(path) == identity, 'post-link drift')
    # Old tools are intentionally not compared to current tools. Read all
    # frozen byte inventories, including failed qualifications, without replay.
    for materials, epoch in roots:
        for name, identity in c.load(epoch / 'manifest.json')['files'].items():
            c.require(c.sha(c.inside(epoch, name)) == identity, 'frozen drift')
    c.put(REPORT, dict(schema='TASK18-immutable-copy-dedup-v2',
        byte_mode_readback=True, linked_entries=len(planned),
        free_disk_before=before, free_disk_after=shutil.disk_usage(BASE).free,
        independently_backed_up=False, benchmark003_modified=False,
        raw_rows_modified=False, tools_modified=False,
        links=[dict(source=str(a), target=str(b), sha256=h)
               for a, b, h in planned]))
    print(c.encode(dict(linked_entries=len(planned),
        free_disk_after=shutil.disk_usage(BASE).free,
        frozen_byte_mode_readback=True)).decode().strip())


if __name__ == '__main__':
    main()
