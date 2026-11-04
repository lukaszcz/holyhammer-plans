#!/usr/bin/env python3
"""Freeze exact per-arm preload stems and sources; no HOL execution."""
import hashlib
import json
from pathlib import Path
import sys
import types

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07')
HERE = Path(__file__).resolve().parent
PRELOAD_SHA = '74bbc1439445b36d14a2b57671d214c70b911fa8a9cb2a546c93515fada54d59'
DESCRIPTORS = {'reference': '59148de921b6225c64b22184e597b1bda5c78bb21638d46c692a9f17cd738af8',
               'candidate': '0a827eb9f3667aba551baee34dd527a8a8cd0a0586033032df55cab8a9f9b4b6'}
COMPLETIONS = {'reference': '4ab02448acb067dee6b62ed76bd13e02d6ec790fe33c2dc774060be8bc38afba',
               'candidate': '3101e4498cf8e65687d793596171c42129d7cdfeef2091b4936f8a3e7f49de13'}
OWNERS = {'reference': '7b4880a4493f1c86a404f1fb14fe46e0efa33fea84538072fdf68d0ed057c393',
          'candidate': '540291d1f7f1f93f0753edb515601bb8fffa3ad71b40bc4c722e764d2ab84383'}


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def read(path, expected, snapshots):
    if path.is_symlink() or path.resolve(strict=True) != path or not path.is_file():
        raise ValueError('unsafe input: ' + str(path))
    raw = path.read_bytes()
    if sha(raw) != expected:
        raise ValueError('input differs: ' + str(path))
    snapshots[path] = raw
    return raw


def clean(owner):
    return (owner.get('returncode') == 0 and owner.get('timeout') is False and
            owner.get('interrupted_signal') is None and owner.get('error') is None and
            owner.get('group_clean') is True and owner.get('surviving_group_after_leader') is False and
            owner.get('observed_live_or_unknown_descendants') == [] and
            owner.get('clock_monitor', {}).get('stable') is True)


def main():
    if len(sys.argv) != 2:
        raise SystemExit('usage: prepare_preload_bindings.py FRESH_OUTPUT_DIR')
    output = Path(sys.argv[1])
    if (not output.is_absolute() or output.parent != ROOT or output.parent.resolve(strict=True) != ROOT or
            not output.name.startswith('cache-fix-preload-bindings-') or output.exists() or output.is_symlink()):
        raise ValueError('unsafe output')
    snapshots = {}
    source = read(HERE / 'preload.py', PRELOAD_SHA, snapshots)
    preload = types.ModuleType('task07_pinned_preload')
    exec(compile(source, str(HERE / 'preload.py'), 'exec'), preload.__dict__)
    variants = {}
    for arm in ('reference', 'candidate'):
        built = ROOT / ('cache-fix-module-build-' + arm + '-001')
        manifest = json.loads(read(built / 'DESCRIPTORS.json', DESCRIPTORS[arm], snapshots))
        completion = json.loads(read(built / 'COMPLETED.json', COMPLETIONS[arm], snapshots))
        owner = json.loads(read(built / 'EXIT.json', OWNERS[arm], snapshots))
        if (manifest.get('arm') != arm or completion.get('descriptors_sha256') != DESCRIPTORS[arm] or
                not clean(owner)):
            raise ValueError('descriptor predecessor differs')
        entries, env, inputs = {}, {}, {}
        for key, directory, name in (('FEATURE', 'module', 'mlFeature'),
                                     ('THMDATA', 'module', 'mlThmData'),
                                     ('KNN', 'module', 'mlNearestNeighbor'),
                                     ('BOOT', 'module', 'boot'),
                                     ('SELFTEST', 'qualifier', 'RunSelftest')):
            stem = built / directory / name
            source_path = stem.with_suffix('.sml')
            info = manifest[directory][name + '.sml']
            raw = read(source_path, info['sha256'], snapshots)
            inputs[str(source_path)] = raw
            entries[key] = {'stem': str(stem), 'source': str(source_path), 'sha256': sha(raw)}
            env['TASK07_BOOT_MODULE' if key == 'BOOT' else 'TASK07_' + key + '_STEM'] = str(stem)
            env['TASK07_' + key + '_SOURCE'] = str(source_path)
        binding = {'variant': arm, 'modules': entries}
        if preload.validate_bindings(binding, env, inputs) != arm:
            raise ValueError('preload variant differs')
        variants[arm] = binding
    if any(path.read_bytes() != raw for path, raw in snapshots.items()):
        raise ValueError('predecessor changed')
    output.mkdir(mode=0o700)
    manifest = {'predecessors': {str(path): sha(raw) for path, raw in snapshots.items()}, 'arms': {},
                'scope': 'pinned source and stem maps; actual callback checks remain required'}
    for arm, binding in variants.items():
        raw = (json.dumps(binding, sort_keys=True, indent=2) + '\n').encode()
        with (output / (arm + '.json')).open('xb') as stream:
            stream.write(raw)
        manifest['arms'][arm] = sha(raw)
    with (output / 'MANIFEST.json').open('x', encoding='utf-8') as stream:
        json.dump(manifest, stream, sort_keys=True, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
