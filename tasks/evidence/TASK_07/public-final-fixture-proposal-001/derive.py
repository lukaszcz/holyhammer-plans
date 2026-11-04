#!/usr/bin/env python3
"""Derive the final-source public boundary and recovery-control selftest.

Input is the output of the independently pinned 75fb instrumentation tool.
The two reused transforms are compiled from checked bytes, without bytecode.
This is test-only source generation; it does not establish runtime coverage.
"""
import hashlib
import json
import sys
import types
from pathlib import Path

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
EVIDENCE = ROOT / '.agent-files/tasks/evidence/TASK_07'
INPUTS = {
    'selftest.sml': '29ef4af113cf411d6a5bb9be9d417ad9a1b1417e1e27bc97760c2d8327d7bbae',
    'hhLearnSession.sml': 'c4109458e8d48c1e0bb5ddde179b9145a1a5e6ed074ecd834395e937c68ae104',
    'Task07Probe.sml': 'e42bd3f2add24155a33628e4ea0fc3c28d6baca5cd9b81e15ac65d450d4534c2',
}
TRANSFORMS = {
    'boundary': ('heap-control-boundary-prep-003/transform.py',
                 '1cf5fcdb0521931f691d6f006973b1326502afd202aa7c3ad70453a41af15995'),
    'recovery': ('fork-recovery-prep-003/transform.py',
                 'ffc33588cc7721283898498369628f6f404386f1959db1f790c01f6ecfc7b3a2'),
}


def read_pinned(path, expected):
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != expected:
        raise ValueError('source digest mismatch: ' + str(path))
    return raw


def module(path, expected):
    raw = read_pinned(path, expected)
    result = types.ModuleType('task07_pinned_transform')
    result.__file__ = str(path)
    exec(compile(raw, str(path), 'exec'), result.__dict__)
    return result


def one(text, old, new):
    if text.count(old) != 1:
        raise ValueError('expected one source anchor')
    return text.replace(old, new, 1)


def derive(source, output):
    raw = {name: read_pinned(source / name, sha).decode('utf-8')
           for name, sha in INPUTS.items()}
    mods = {name: module(EVIDENCE / path, sha)
            for name, (path, sha) in TRANSFORMS.items()}
    boundary, recovery = mods['boundary'], mods['recovery']
    text = raw['selftest.sml']
    for before, after in [(boundary.HANDLER_OLD, boundary.HANDLER_NEW),
                          (boundary.ASSERT_OLD, boundary.ASSERT_NEW),
                          (boundary.GROUP_OLD, boundary.GROUP_NEW),
                          (boundary.CONTROLS_OLD, boundary.CONTROLS_NEW),
                          (boundary.BOUNDARY_OLD, boundary.BOUNDARY_NEW)]:
        text = one(text, before, after)
    text = recovery.selftest(text)
    # Reuse the exact instrumented zero-check body from the ordinary public
    # test call, and invoke it once in the same process before the controls.
    start = '          val _ = Task07Probe.reset ()\n'
    end = '          val _ = test_public_direct_callback_rebind ()\n'
    if text.count(start) != 1 or text.count(end) != 1:
        raise ValueError('public boundary anchors differ')
    snippet = text.split(start, 1)[1].split(end, 1)[0]
    snippet = start + snippet
    invocation = ('val _ = if OS.Process.getEnv "TASK07_PROBE_CONTROLS" = SOME "1"\n'
                  '        then run_extended_task21 task07_controls else ()\n')
    addition = ('val _ = if OS.Process.getEnv "TASK07_PROBE_CONTROLS" = SOME "1"\n'
                '  then run_extended_task21 (fn () =>\n'
                '    let\n' + snippet +
                '    in task07_controls () end) else ()\n')
    text = one(text, invocation, addition)
    probe = one(raw['Task07Probe.sml'], '  fun count name =',
                recovery.PROBE_ADD + '  fun count name =')
    results = {'selftest.sml': text,
               'hhLearnSession.sml': recovery.session(raw['hhLearnSession.sml']),
               'Task07Probe.sml': probe}
    output.mkdir(mode=0o700, parents=False, exist_ok=False)
    manifest = {}
    for name, content in results.items():
        data = content.encode('utf-8')
        with (output / name).open('xb') as stream:
            stream.write(data)
        manifest[name] = hashlib.sha256(data).hexdigest()
    with (output / 'MANIFEST.json').open('x', encoding='utf-8') as stream:
        json.dump({'inputs': INPUTS, 'outputs': manifest}, stream,
                  indent=2, sort_keys=True)
        stream.write('\n')


if __name__ == '__main__':
    if len(sys.argv) != 3:
        raise SystemExit('usage: derive.py INSTRUMENTED_DIR OUTPUT_DIR')
    derive(Path(sys.argv[1]), Path(sys.argv[2]))
