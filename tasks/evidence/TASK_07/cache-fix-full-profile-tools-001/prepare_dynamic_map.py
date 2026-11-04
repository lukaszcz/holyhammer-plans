#!/usr/bin/env python3
"""Freeze the audited candidate dynamic-root source map, without HOL."""
import hashlib
import json
from pathlib import Path
import sys

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07')
SOURCE = ROOT / 'cache-fix-loader-dynamic-survey-candidate-002'
PINS = {'COMPLETED.json': '3de518945844334aec5fdb8ddbed32533d7edb095b06ff50d394e158a3b8e75f',
        'EXIT.json': 'c7db268435cb8e6c57fa0b464f17fc29a4021b81ecd63869696c4d044d9e6d8e',
        'STARTED.json': '522a3e2ad72ae0f6b80349541dd8ee813169971bacb067f387217bb4305f1c22'}
GUARD_SHA = '6e6778a8477bc6a347bf254e82093dc1d42a224543402ce5a6b7f3c3273d5c98'


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def read(name, expected, snapshots):
    path = SOURCE / name
    if path.is_symlink() or path.resolve(strict=True) != path or not path.is_file():
        raise ValueError('unsafe predecessor')
    raw = path.read_bytes()
    if sha(raw) != expected:
        raise ValueError('predecessor differs: ' + name)
    snapshots[path] = raw
    return raw


def main():
    if len(sys.argv) != 2:
        raise SystemExit('usage: prepare_dynamic_map.py FRESH_OUTPUT_DIR')
    out = Path(sys.argv[1])
    if (not out.is_absolute() or out.parent != ROOT or out.parent.resolve(strict=True) != ROOT or
            not out.name.startswith('cache-fix-dynamic-map-') or out.exists() or out.is_symlink()):
        raise ValueError('unsafe output')
    snapshots = {}
    raw = {name: read(name, digest, snapshots) for name, digest in PINS.items()}
    complete, owner, started = (json.loads(raw[name]) for name in ('COMPLETED.json', 'EXIT.json', 'STARTED.json'))
    if (owner.get('returncode') != 0 or owner.get('timeout') is not False or
            owner.get('interrupted_signal') is not None or owner.get('error') is not None or
            owner.get('group_clean') is not True or owner.get('surviving_group_after_leader') is not False or
            owner.get('observed_live_or_unknown_descendants') != [] or
            owner.get('clock_monitor', {}).get('stable') is not True or
            complete['before_graph_sha256'] != complete['after_graph_sha256']):
        raise ValueError('survey owner or graph differs')
    argv = started['argv']
    if (argv.count('--guard-entry-sha256') != 1 or
            argv[argv.index('--guard-entry-sha256') + 1] != GUARD_SHA):
        raise ValueError('survey guard identity differs')
    survey = json.loads(read('SURVEY.json', complete['survey_sha256'], snapshots))
    if (survey.get('schema') != 'task07-private-static-closure-candidate-v3' or
            not isinstance(survey.get('sources'), dict) or not survey['sources']):
        raise ValueError('survey schema differs')
    result = (json.dumps({'sources': survey['sources']}, sort_keys=True, indent=2) + '\n').encode()
    if any(path.read_bytes() != data for path, data in snapshots.items()):
        raise ValueError('predecessor changed')
    out.mkdir(mode=0o700)
    with (out / 'MAP.json').open('xb') as stream:
        stream.write(result)
    with (out / 'MANIFEST.json').open('x', encoding='utf-8') as stream:
        json.dump({'map_sha256': sha(result), 'guard_entry_sha256': GUARD_SHA,
                   'predecessors': {str(path): sha(data) for path, data in snapshots.items()},
                   'scope': 'static candidate dynamic map; actual callbacks require validation'},
                  stream, sort_keys=True, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
