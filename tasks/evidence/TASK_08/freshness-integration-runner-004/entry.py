#!/usr/bin/env python3
"""Execute only hash-verified target source bytes, without importing bytecode."""
import hashlib
import sys
from pathlib import Path


def main():
    if len(sys.argv) < 3 or sys.argv[1] not in ('freeze', 'launch'):
        raise SystemExit('usage: entry.py freeze|launch target-sha256 ...')
    target = Path(__file__).resolve().with_name(
        'authority.py' if sys.argv[1] == 'freeze' else 'launch.py')
    raw = target.read_bytes()
    if hashlib.sha256(raw).hexdigest() != sys.argv[2]:
        raise SystemExit('target source hash differs')
    sys.argv = [str(target), *sys.argv[3:]]
    exec(compile(raw, str(target), 'exec'),
         {'__name__': '__main__', '__file__': str(target)})


if __name__ == '__main__':
    main()
