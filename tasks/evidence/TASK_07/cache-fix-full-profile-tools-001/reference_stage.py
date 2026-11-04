#!/usr/bin/env python3
"""Prepare immutable original TASK03 reference source inputs, no build."""
import hashlib
import json
from pathlib import Path
import sys

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07')
SOURCE = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task03-provider-build-001/src/AI/machine_learning')
PINS = {'mlThmData.sml': 'dfaa91e286febf2ce786f1259dd635d6593dd59bc15b60db4c87ccb077a6ac12',
        'mlThmData.sig': '7fb5a5d383484e7693b319e3e1c7eea052766c3fce533a222419fd29c1f9a8c8',
        'mlNearestNeighbor.sml': 'c5686f634e4179e0f2c3da98576f5f9355341fde6e0fe71edea040e8bf895d46',
        'mlNearestNeighbor.sig': 'fb55a628cbb559dd0acef71f2b0af2d823c2cbfea4680cd9222eb215ebc033ec',
        'reference/Reference.sml': '148ad16df78b2b60c0f74b4093a8479322bc05dc7b689604195564bd0f892b6a'}


def prepare(source):
    if source.is_symlink() or source.resolve(strict=True) != source:
        raise ValueError('reference source path differs')
    snapshots = {}
    for name, expected in PINS.items():
        path = source / name
        if path.is_symlink() or not path.is_file() or not path.resolve(strict=True).is_relative_to(source):
            raise ValueError('unsafe reference file: ' + name)
        raw = path.read_bytes()
        if hashlib.sha256(raw).hexdigest() != expected:
            raise ValueError('reference source differs: ' + name)
        snapshots[name] = raw
    return snapshots


def main():
    if len(sys.argv) != 2:
        raise SystemExit('usage: reference_stage.py FRESH_OUTPUT_DIR')
    out = Path(sys.argv[1])
    if (not out.is_absolute() or out.parent != ROOT or out.parent.resolve(strict=True) != out.parent or
            not out.name.startswith('cache-fix-original-reference-') or out.exists() or out.is_symlink()):
        raise ValueError('unsafe output')
    snapshots = prepare(SOURCE)
    out.mkdir(mode=0o700)
    (out / 'reference').mkdir(mode=0o700)
    for name, raw in snapshots.items():
        with (out / name).open('xb') as stream:
            stream.write(raw)
    with (out / 'MANIFEST.json').open('x') as stream:
        json.dump({'files': PINS, 'scope': 'original source bytes only; no descriptor or loader evidence'},
                  stream, sort_keys=True, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
