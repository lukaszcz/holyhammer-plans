#!/usr/bin/env python3
"""Verify every copied candidate source byte and mode in the built overlay."""
import hashlib
import json
from pathlib import Path
import stat
import sys


def identity(path):
    info = path.lstat()
    if not stat.S_ISREG(info.st_mode):
        raise ValueError('source is not a regular file: ' + str(path))
    return {'mode': stat.S_IMODE(info.st_mode),
            'sha256': hashlib.sha256(path.read_bytes()).hexdigest()}


def verify(candidate, runtime, paths):
    if not paths or len(set(paths)) != len(paths):
        raise ValueError('invalid copied paths')
    result = {}
    for name in paths:
        part = Path(name)
        if part.is_absolute() or '..' in part.parts or str(part) != name:
            raise ValueError('invalid source path')
        expected, actual = identity(candidate / part), identity(runtime / part)
        if expected != actual:
            raise ValueError('overlay source differs: ' + name)
        result[name] = actual
    return result


def main():
    if len(sys.argv) != 5:
        raise SystemExit('usage: verify_sources.py CANDIDATE RUNTIME PATHS OUTPUT')
    candidate, runtime, paths, output = map(Path, sys.argv[1:])
    result = verify(candidate, runtime, paths.read_text().splitlines())
    with output.open('x') as stream:
        json.dump(result, stream, indent=2, sort_keys=True)
        stream.write('\n')


if __name__ == '__main__':
    main()
