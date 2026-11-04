#!/usr/bin/env python3
"""Prepare fixed per-arm consumer plans from independently reviewed evidence."""
import hashlib
import json
import os
from pathlib import Path
import stat
import sys
import types

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07')
RUNTIME = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task05-integration-002')
HERE = Path(__file__).resolve().parent
PINS = {
    ROOT / 'cache-fix-loader-authority-001/MANIFEST.json': '868caf99b61875d24beb4f6385f80b220eaedc5c0312b189fe353a902f373028',
    ROOT / 'cache-fix-preload-bindings-001/MANIFEST.json': '5b4e01364a8f44f4c75990ae8f90cb273db4b9320b9edd32c1cd430f4add496a',
    ROOT / 'cache-fix-dynamic-map-001/MANIFEST.json': 'e9c658e55c282c95ba067ed3412d4f1ee8ab9f4e5ffdc0f42c7134e551f81206',
    ROOT / 'cache-fix-reference-entry-002/MANIFEST.json': '6f99d1a956a425b4d07a125d22fa8ad4ee2862e32905ef4f01cc892fc9e35204',
    ROOT / 'cache-fix-profile-stage-003/MANIFEST.json': '13abad1fafe3f8a8305621b7fa00523721689f0caa1ec134877cbbc1e39a40c9',
    ROOT / 'profile-graph-candidate-001/graph.json': '0ce0d1352bdcceff544f4cada1ce8ff20a2b991b50f2d07d7dbe7bd17580e376',
    ROOT / 'population-work-current-candidate-001/qualification/theories.txt': 'bc5b5ff4408d60e51295f07102e0f11dda9114d059bc57544caf30818272354c',
    ROOT / 'population-work-current-candidate-001/qualification/goals.tsv': 'c50180dd6b54efc52aa343a137ae945db0e68344551c84227dde6feb254fe4ec',
    ROOT / 'population-work-current-candidate-001/qualification/providers.tsv': '4208ce98e34b1e6924e8d7730d59dfdeff6808c38eea9cba67c821728d5f2fbe',
    ROOT / 'profile-current-inputs-001/counts.txt': '725d04c333e885289ebc76554bcdbad7d9849c7795dcde0cdf1ca521b897547d',
    ROOT / 'cache-fix-profile-reservations-002/RESULT.json': 'eb201a2e4681c156f83debdfeb5b2dd7fefb5222a58eb908cae8aba3b74cb38a',
    HERE / 'outputs.py': '987ce2814a4062b7f18db44dbd20ea22e8ddb5b43ecc90cacf7200512b1ff0e8',
}


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def checked(path, expected, snapshots):
    if path.is_symlink() or path.resolve(strict=True) != path or not path.is_file():
        raise ValueError('unsafe input: ' + str(path))
    raw = path.read_bytes()
    if sha(raw) != expected:
        raise ValueError('input differs: ' + str(path))
    snapshots[path] = raw
    return raw


def add_input(inputs, path, expected):
    key = str(path)
    if not Path(key).is_absolute() or key in inputs and inputs[key] != expected:
        raise ValueError('conflicting input: ' + key)
    inputs[key] = expected


def main():
    if len(sys.argv) != 2:
        raise SystemExit('usage: prepare_profile_plans.py FRESH_OUTPUT_DIR')
    output = Path(sys.argv[1])
    if (not output.is_absolute() or output.parent != ROOT or output.parent.resolve(strict=True) != ROOT or
            not output.name.startswith('cache-fix-full-profile-plans-') or
            output.exists() or output.is_symlink()):
        raise ValueError('unsafe output')
    snapshots = {}
    data = {path: checked(path, expected, snapshots) for path, expected in PINS.items()}
    loader = json.loads(data[ROOT / 'cache-fix-loader-authority-001/MANIFEST.json'])
    bindings = json.loads(data[ROOT / 'cache-fix-preload-bindings-001/MANIFEST.json'])
    dynamic = json.loads(data[ROOT / 'cache-fix-dynamic-map-001/MANIFEST.json'])
    ref_entry = json.loads(data[ROOT / 'cache-fix-reference-entry-002/MANIFEST.json'])
    cand_entry = json.loads(data[ROOT / 'cache-fix-profile-stage-003/MANIFEST.json'])
    reservation = json.loads(data[ROOT / 'cache-fix-profile-reservations-002/RESULT.json'])
    outputs = types.ModuleType('task07_outputs')
    exec(compile(data[HERE / 'outputs.py'], str(HERE / 'outputs.py'), 'exec'), outputs.__dict__)
    graph = ROOT / 'profile-graph-candidate-001/graph.json'
    common = {'TASK07_THEORIES': ROOT / 'population-work-current-candidate-001/qualification/theories.txt',
              'TASK07_GOALS': ROOT / 'population-work-current-candidate-001/qualification/goals.tsv',
              'TASK07_PROVIDERS': ROOT / 'population-work-current-candidate-001/qualification/providers.tsv',
              'TASK07_COUNTS': ROOT / 'profile-current-inputs-001/counts.txt',
              'TASK07_PROVIDER_GRAPH': graph}
    plans = {}
    for arm in ('reference', 'candidate'):
        role = 'develop' if arm == 'reference' else 'candidate'
        result = ROOT / ('direct-comparison-develop-003' if arm == 'reference' else 'direct-comparison-candidate-006')
        work = ROOT / ('cache-fix-full-profile-work-' + arm + '-002')
        plan_output = reservation['plans'][arm]
        if (plan_output['directory'] != str(result) or plan_output['arm'] != role or
                str(work) not in reservation['work'] or work.is_symlink() or
                work.resolve(strict=True) != work or work.stat().st_uid != os.getuid() or
                stat.S_IMODE(work.stat().st_mode) != 0o700 or any(work.iterdir())):
            raise ValueError('reservation differs')
        reserved = outputs.verify(ROOT, plan_output)
        authority_dir = ROOT / 'cache-fix-loader-authority-001' / arm
        source_files = {}
        for name, expected in loader['arms'][arm].items():
            path = authority_dir / name
            source_files[name] = checked(path, expected, snapshots)
        binding_path = ROOT / 'cache-fix-preload-bindings-001' / (arm + '.json')
        binding_raw = checked(binding_path, bindings['arms'][arm], snapshots)
        binding = json.loads(binding_raw)
        if binding['variant'] != arm:
            raise ValueError('binding arm differs')
        closure = json.loads(source_files['closure.json'])
        maps = [closure]
        dynamic_path = ROOT / 'cache-fix-dynamic-map-001/MAP.json'
        if arm == 'candidate':
            maps.append(json.loads(checked(dynamic_path, dynamic['map_sha256'], snapshots)))
        inputs = {}
        def add(path, expected):
            add_input(inputs, path, expected)
        for path in common.values():
            add(path, PINS[path])
        for name, expected in loader['arms'][arm].items():
            add(authority_dir / name, expected)
        add(binding_path, bindings['arms'][arm])
        if arm == 'candidate':
            add(dynamic_path, dynamic['map_sha256'])
        for mapping in maps:
            if set(mapping) != {'sources'} or not isinstance(mapping['sources'], dict):
                raise ValueError('closure schema differs')
            for item in mapping['sources'].values():
                path = Path(item['path'])
                built = ROOT / ('cache-fix-module-build-' + arm + '-001')
                if (not path.is_absolute() or not (path.is_relative_to(RUNTIME) or path.is_relative_to(built)) or
                        set(item) != {'path', 'sha256'}):
                    raise ValueError('closure path outside approved roots')
                add(path, item['sha256'])
        entry = (ROOT / 'cache-fix-reference-entry-002/reference.sml' if arm == 'reference' else
                 ROOT / 'cache-fix-profile-stage-003/candidate.sml')
        entry_sha = ref_entry['reference_sha256'] if arm == 'reference' else cand_entry['outputs']['candidate.sml']
        checked(entry, entry_sha, snapshots)
        add(entry, entry_sha)
        env = {'PATH': '/usr/bin:/bin', 'HOLDIR': str(RUNTIME), 'HOME': str(work), 'TMPDIR': '/tmp',
               'HHQUAL_ENTRY': str(entry), 'HHQUAL_PATHS': str(authority_dir / 'load-paths.txt'),
               'TASK07_PATHS': str(authority_dir / 'load-paths.txt'),
               'TASK07_STARTUP_SNAPSHOT': str(authority_dir / 'startup.json'),
               'TASK07_PRELOAD_INITIAL': str(authority_dir / 'preload-initial.json'),
               'TASK07_PRELOAD_CLOSURE': str(authority_dir / 'closure.json'),
               'TASK07_BOOTSTRAP_CLOSURE': str(authority_dir / 'closure.json'),
               'TASK07_PRELOAD_BINDINGS': str(binding_path)}
        env.update({key: str(path) for key, path in common.items()})
        for key, item in binding['modules'].items():
            env['TASK07_BOOT_MODULE' if key == 'BOOT' else 'TASK07_' + key + '_STEM'] = item['stem']
            env['TASK07_' + key + '_SOURCE'] = item['source']
            add(item['source'], item['sha256'])
        mapping = {'TASK07_GOAL_IDENTITIES': 'goal-identities.jsonl', 'TASK07_MATRIX': 'matrix.jsonl',
                   'TASK07_PROVIDER_LOADS': 'provider-loads.jsonl', 'TASK07_BOOTSTRAP': 'bootstrap.json',
                   'TASK07_PRELOAD_TRACE': 'preload.jsonl', 'TASK07_REFERENCE_METRICS': 'reference-metrics.jsonl'}
        if arm == 'reference':
            mapping.update({'TASK07_REFERENCE_AUDIT': 'reference-audit.jsonl',
                            'TASK07_REFERENCE_ROWS': 'reference-rows.tsv'})
        else:
            mapping.update({'TASK07_NATURAL_AUDIT': 'natural-audit.jsonl',
                            'TASK07_DIRECT_AUDIT': 'direct-audit.jsonl',
                            'TASK07_DIRECT_RANKINGS': 'direct-rankings.jsonl',
                            'TASK07_MODULE_LOADS': 'module-loads.jsonl',
                            'TASK07_DIRECT_METRICS': 'direct-metrics.jsonl'})
            env['TASK07_MODULE_CLOSURE'] = str(dynamic_path)
            for key, relative in (('SLICE', 'src/holyhammer/hhSlice'),
                                  ('DIRECT', 'src/holyhammer/hhDirectKnn'),
                                  ('ADAPTER', 'src/holyhammer/reference-direct/DirectReference')):
                stem = str(RUNTIME / relative)
                env['TASK07_' + key + '_MODULE'] = stem
                env['TASK07_' + key + '_SOURCE'] = stem + '.sml'
                if stem + '.sml' not in inputs:
                    raise ValueError('dynamic source not in approved map: ' + key)
        env.update({key: reserved[name] for key, name in mapping.items()})
        plans[arm] = {'arm': role, 'runtime': str(RUNTIME),
                      'cwd': str(RUNTIME / 'src/AI/machine_learning/reference'), 'maxheap_mib': 4096,
                      'environment': env, 'inputs': inputs, 'output_plan': plan_output}
    if any(path.read_bytes() != raw for path, raw in snapshots.items()):
        raise ValueError('predecessor changed')
    output.mkdir(mode=0o700)
    manifest = {'predecessors': {str(path): sha(raw) for path, raw in snapshots.items()}, 'plans': {},
                'scope': 'fixed input plans only; actual composite and loader require owned execution'}
    for arm, plan in plans.items():
        raw = (json.dumps(plan, sort_keys=True, indent=2) + '\n').encode()
        with (output / (arm + '.json')).open('xb') as stream:
            stream.write(raw)
        manifest['plans'][arm] = sha(raw)
    with (output / 'MANIFEST.json').open('x', encoding='utf-8') as stream:
        json.dump(manifest, stream, sort_keys=True, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
