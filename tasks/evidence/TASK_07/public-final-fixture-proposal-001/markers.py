#!/usr/bin/env python3
"""Fail closed unless the public check and every real positive ran once."""
import re
import sys
from pathlib import Path

KEYS = ('nb-legacy', 'nb-integer', 'restore', 'service', 'capture',
        'worker', 'preparation', 'store-regular-read',
        'store-nonblocking-read', 'store-text-read', 'base-text-read',
        'cache-binary-read', 'learning-fork-1', 'learning-fork-2',
        'learning-fork-3', 'learning-fork-4', 'learning-fork-5',
        'learning-fork-6')
ZERO = 'TASK07 boundary zero checks passed'
DONE = 'TASK07 all per-site positive controls passed'


def validate(text):
    lines = text.splitlines()
    if lines.count(ZERO) != 1 or lines.count(DONE) != 1:
        raise ValueError('missing or duplicated boundary/control marker')
    matches = [re.fullmatch(r'TASK07 positive [^:\n]+: ([^\s]+)', line)
               for line in lines]
    positives = [m.group(1) for m in matches if m]
    if len(positives) != len(KEYS) or set(positives) != set(KEYS):
        raise ValueError('positive control sites differ')
    first = next(i for i, match in enumerate(matches) if match)
    last = max(i for i, match in enumerate(matches) if match)
    if not lines.index(ZERO) < first <= last < lines.index(DONE):
        raise ValueError('boundary and positive control order differs')


if __name__ == '__main__':
    if len(sys.argv) != 2:
        raise SystemExit('usage: markers.py OUTPUT_LOG')
    validate(Path(sys.argv[1]).read_text(encoding='utf-8', errors='strict'))
