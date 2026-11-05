#!/usr/bin/env python3
"""Conservative, source-bound loader survey for the nonancestor executable."""
import hashlib
import json
import sys
import types
from pathlib import Path


def load(path, digest):
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError('closure source mismatch: ' + str(path))
    mod = types.ModuleType('task07_closure')
    mod.__file__ = str(path)
    exec(compile(raw, str(path), 'exec'), mod.__dict__)
    return mod


def main():
    if len(sys.argv) != 5:
        raise SystemExit('usage: direct-closure runtime output loader loader-sha')
    runtime, output, loader = map(Path, sys.argv[1:4])
    runtime = runtime.resolve(strict=True)
    checker = load(Path(__file__).resolve().with_name('closure-check.py'),
                   'd4fb9b81bdba6f2534b5b404d20b3d0d79b44bc00b2ad54f52e7eac6e0bdd4a8')
    graph = load(loader, sys.argv[4])
    full_loaded, _ = checker.verified_loaded(runtime)
    parent = runtime / 'src/holyhammer'
    work = parent / 'task08_explicit_test'
    paths = [work, parent, runtime / 'sigobj']
    files = graph.closure(runtime, work, paths, [str(work / 'selftest')],
                          preloaded=full_loaded)
    entries = graph.identities(files)
    for path in (work / 'selftest.sml', parent / 'holyHammer.sml',
                 parent / 'hhSchedule.sml', parent / 'hhDirectKnn.sml',
                 parent / 'hhDirectKnn.sig',
                 runtime / 'src/AI/machine_learning/mlFeature.sml',
                 runtime / 'src/AI/machine_learning/mlFeature.sig',
                 runtime / 'src/AI/machine_learning/mlThmData.sml',
                 runtime / 'src/AI/machine_learning/mlThmData.sig'):
        if str(path) not in entries:
            raise ValueError('required direct source missing: ' + str(path))
    staged = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_08/explicit-fixture-stage-003/selftest.sml')
    if entries[str(work / 'selftest.sml')]['sha256'] != hashlib.sha256(staged.read_bytes()).hexdigest():
        raise ValueError('fixture graph source differs')
    with output.open('x', encoding='utf-8') as stream:
        json.dump(entries, stream, sort_keys=True, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
