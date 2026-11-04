#!/usr/bin/env python3
"""Run reviewed tests and runner from verified bytes, retaining receipts."""
import argparse
import contextlib
import hashlib
import json
import os
from pathlib import Path
import sys
import time
import types

HERE = Path(__file__).resolve().parent
OWNER = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_25/mepo-changed-match-006/process-control.py')


def sha(data):
    return hashlib.sha256(data).hexdigest()


def save(path, value):
    with path.open('x', encoding='utf-8') as stream:
        json.dump(value, stream, sort_keys=True, indent=2)
        stream.write('\n')
        stream.flush()
        os.fsync(stream.fileno())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--runner-sha256', required=True)
    ap.add_argument('--test-sha256', required=True)
    ap.add_argument('--entry-sha256', required=True)
    ap.add_argument('--output', type=Path, required=True)
    args = ap.parse_args()
    paths = {'entry': HERE / 'test_entry.py', 'tests': HERE / 'test_runner.py',
             'runner': HERE / 'runner.py', 'launcher': HERE / 'launch.py',
             'freeze': HERE / 'freeze.py', 'owner': OWNER}
    sources = {key: path.read_bytes() for key, path in paths.items()}
    before = {key: sha(data) for key, data in sources.items()}
    if (before['entry'] != args.entry_sha256 or
            before['tests'] != args.test_sha256 or
            before['runner'] != args.runner_sha256):
        raise ValueError('reviewed test source mismatch')
    args.output.mkdir(mode=0o700)
    save(args.output / 'STARTED.json', {'sources': before, 'argv': sys.argv,
        'python': str(Path(sys.executable).resolve(strict=True)),
        'wall_ns': time.time_ns(), 'monotonic_ns': time.monotonic_ns()})
    code = 1
    try:
        with (args.output / 'stdout').open('x') as stdout, \
             (args.output / 'stderr').open('x') as stderr, \
             contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
            old_argv = sys.argv
            old_main = sys.modules['__main__']
            sys.argv = [str(paths['tests'])]
            try:
                module = types.ModuleType('__main__')
                module.__file__ = str(paths['tests'])
                module.VERIFIED_RUNNER_BYTES = sources['runner']
                sys.modules['__main__'] = module
                try:
                    exec(compile(sources['tests'], str(paths['tests']), 'exec'),
                         module.__dict__)
                    code = 0
                except SystemExit as exc:
                    code = exc.code if isinstance(exc.code, int) else 1
            finally:
                sys.modules['__main__'] = old_main
                sys.argv = old_argv
        after = {key: sha(path.read_bytes()) for key, path in paths.items()}
        if after != before:
            raise ValueError('test source drift during execution')
        save(args.output / 'RESULT.json', {'exit': code, 'sources_after': after,
             'stdout_sha256': sha((args.output / 'stdout').read_bytes()),
             'stderr_sha256': sha((args.output / 'stderr').read_bytes()),
             'wall_ns': time.time_ns(), 'monotonic_ns': time.monotonic_ns()})
    except BaseException as exc:
        save(args.output / 'FAILED.json', {'error': repr(exc)})
        raise
    if code:
        raise SystemExit(code)

if __name__ == '__main__':
    main()
