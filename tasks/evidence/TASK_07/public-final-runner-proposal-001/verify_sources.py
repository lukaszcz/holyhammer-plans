#!/usr/bin/env python3
"""Verify every copied candidate source byte and mode in the built overlay."""
import hashlib
import json
from pathlib import Path
import stat
import sys

OVERRIDES = {
    'hhLearn.sml': 'cf06026a72bf44eac7b371899bd40d3d62866bbec09b6526457803516fb1d491',
    'hhLearnStore.sml': '9c39f016930a6de4f591458fa4b2226770fae9122e03fd292900e57bd9127e9c',
    'hhLearnBase.sml': '6b37c5579f594748d8beb2e922fbf02e5e500753763f3a76568a929aa691050e',
    'hhLearnCache.sml': '12cfb7745dbdf83b39410ba7cb24df482f782f29caa2e91cc0c68132a3f2fbb4',
    'hhPreparation.sml': 'c60bf27551ac3853697a1c8f9576f99b4636f67fffbee0340636ba46a2112c0e',
    'Task07Probe.sml': '9ed3e18e635d8db14fe619ba33d4ded8939a17f328cebe2691045a076818ebfc',
    'hhLearnSession.sml': 'bf93bbbc8c136c08d41d1b0e07c572087d42edd4186d4ffe83a3595668de2b9c',
    'selftest.sml': 'ae1ddcef2cfd1f5e0e8d1ef8f49738b43aa8871e3732b6498d8fabdd0eeee508',
}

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
        overridden = (part.parent == Path('src/holyhammer') and
                      part.name in OVERRIDES)
        if overridden and actual['sha256'] != OVERRIDES[part.name]:
            raise ValueError('instrumented overlay source differs: ' + name)
        if not overridden and expected != actual:
            raise ValueError('overlay source differs: ' + name)
        result[name] = actual
    for name, expected in OVERRIDES.items():
        path = Path('src/holyhammer') / name
        actual = identity(runtime / path)
        if actual['sha256'] != expected:
            raise ValueError('instrumented overlay source differs: ' + name)
        result[str(path)] = actual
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
