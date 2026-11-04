#!/usr/bin/env python3
"""Create a review candidate authority, without starting a build."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import types


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--runner-sha256', required=True)
    ap.add_argument('--output', type=Path, required=True)
    args = ap.parse_args()
    path = Path(__file__).resolve().with_name('runner.py')
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != args.runner_sha256:
        raise ValueError('runner differs from reviewed bytes')
    runner = types.ModuleType('task05_build_runner')
    runner.__file__ = str(path)
    exec(compile(raw, str(path), 'exec'), runner.__dict__)
    runner.source_state(False)
    runner.capacity('authority', True)
    runner.owner_module(runner.OWNER_SHA)
    result = {'commit': runner.COMMIT, 'tree': runner.TREE,
              'owner_sha256': runner.OWNER_SHA, 'runner_sha256': args.runner_sha256,
              'launcher_sha256': runner.digest(path.with_name('launch.py')),
              'env': runner.execution_env(), 'tools': runner.tool_identities()}
    with args.output.open('x', encoding='utf-8') as stream:
        json.dump(result, stream, sort_keys=True, indent=2)
        stream.write('\n')
        stream.flush()
        os.fsync(stream.fileno())

if __name__ == '__main__':
    main()
