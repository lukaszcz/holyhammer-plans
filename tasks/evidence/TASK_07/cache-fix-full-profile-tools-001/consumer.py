#!/usr/bin/env python3
"""Inner consumer: output safety, fixed inputs, HOL and matrix validation.

Run only inside the separately reviewed resource/descendant owner and qualified
runtime view. This file does not implement a process-group or resource bound.
"""
import hashlib
import json
import os
import subprocess
import sys
import types
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = {
    'outputs': '987ce2814a4062b7f18db44dbd20ea22e8ddb5b43ecc90cacf7200512b1ff0e8',
    'matrix': '77fd99da5956d0409d0038b5e3a233a4bde6511cfc6b6af80c230dfd07c7b835',
    'identities': '62bc11572863f45e0ea9513d41e04ebdd3dd07805e9fdba640aed0db76df0907',
    'metrics': '86d4434fce98e162099d60631f73dad477f4a422fd196fd0269da649f60c203c',
    'preload': '74bbc1439445b36d14a2b57671d214c70b911fa8a9cb2a546c93515fada54d59',
}


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def module(name):
    path = HERE / (name + '.py')
    raw = path.read_bytes()
    if sha(raw) != TOOLS[name]:
        raise ValueError('tool source mismatch: ' + name)
    result = types.ModuleType('task07_' + name)
    result.__file__ = str(path)
    exec(compile(raw, str(path), 'exec'), result.__dict__)
    return result


def pairs(items):
    result = {}
    for key, value in items:
        if key in result:
            raise ValueError('duplicate JSON key: ' + key)
        result[key] = value
    return result


def input_bytes(plan):
    result = {}
    for name, info in plan['inputs'].items():
        if not Path(name).is_absolute() or not isinstance(info, str):
            raise ValueError('invalid input identity')
        raw = Path(name).read_bytes()
        if sha(raw) != info:
            raise ValueError('input identity differs: ' + name)
        result[name] = raw
    return result


def provider_loads(raw, providers, graph, preload_sources, bootstrap_sources, heap_initial):
    if not raw.endswith(b'\n'):
        raise ValueError('incomplete provider load trace')
    rows = [json.loads(x, object_pairs_hook=pairs) for x in raw.decode().splitlines()]
    declared = [line.split('\t') for line in providers.decode().splitlines()]
    if len(rows) != 279 or len(declared) != 279:
        raise ValueError('provider load count differs')
    if not isinstance(graph, dict) or not isinstance(graph.get('files'), dict):
        raise ValueError('invalid provider source graph')
    files = graph['files']
    seen = set(preload_sources) | set(bootstrap_sources)
    for row, original in zip(rows, declared):
        if (not isinstance(row, dict) or set(row) != {'theory', 'descriptor',
                'source', 'already', 'used'} or len(original) != 4 or
                row['theory'] != original[0] or type(row['already']) is not bool or
                not isinstance(row['used'], list) or
                any(not isinstance(x, str) for x in row['used'])):
            raise ValueError('provider load schema/order differs')
        if (Path(row['descriptor']).resolve(strict=True) != Path(original[1]).resolve(strict=True)
                or Path(row['source']).resolve(strict=True) != Path(original[2]).resolve(strict=True)):
            raise ValueError('provider load identity differs')
        for used in row['used']:
            path = Path(used)
            expected = files.get(used)
            if (not path.is_absolute() or str(path.resolve(strict=True)) != used or
                    not path.is_file() or not isinstance(expected, str) or
                    sha(path.read_bytes()) != expected):
                raise ValueError('provider callback source differs: ' + used)
            seen.add(used)
        source = row['source']
        source_path = Path(source)
        if (row['theory'] + 'Theory' in heap_initial or source not in seen or
                source not in files or str(source_path.resolve(strict=True)) != source or
                not source_path.is_file() or
                sha(source_path.read_bytes()) != files[source]):
            raise ValueError('provider source unobserved or initially loaded: ' + row['theory'])
    return {'count': len(rows)}


def verify_callbacks(sources, canonical, closure, inputs):
    if len(canonical) != len(sources):
        raise ValueError('callback mapping count differs')
    for source, actual in zip(sources, canonical):
        item = closure['sources'].get(source)
        if not isinstance(item, dict) or set(item) != {'path', 'sha256'}:
            raise ValueError('source outside approved closure: ' + source)
        path, digest = item['path'], item['sha256']
        if (not isinstance(path, str) or actual != path or not Path(path).is_absolute() or
                str(Path(path).resolve(strict=True)) != path or
                not isinstance(digest, str) or inputs.get(path) is None or
                sha(inputs[path]) != digest):
            raise ValueError('source identity differs: ' + source)


def module_records(raw, closure, inputs):
    if not raw.endswith(b'\n'):
        raise ValueError('incomplete module callback records')
    rows = [json.loads(line, object_pairs_hook=pairs) for line in raw.splitlines()]
    if len(rows) != 3 or [row.get('module') for row in rows] != [
            'hhSlice', 'hhDirectKnn', 'DirectReference']:
        raise ValueError('module callback order differs')
    if not isinstance(closure, dict) or set(closure) != {'sources'} or not isinstance(closure['sources'], dict):
        raise ValueError('invalid module closure')
    for row in rows:
        if set(row) != {'module', 'sources', 'canonical_sources'}:
            raise ValueError('module callback schema differs')
        for key in ('sources', 'canonical_sources'):
            if not isinstance(row[key], list) or any(not isinstance(x, str) or not x for x in row[key]):
                raise ValueError('module callback list differs')
        if not row['sources']:
            raise ValueError('empty module callbacks')
        protected = {'mlFeature', 'mlThmData', 'mlNearestNeighbor', 'Reference',
                     'TrackedLoad', 'TieWitness', 'Qualification', 'RunSelftest', 'numLib'}
        if any(Path(path).stem in protected and Path(path).suffix in ('.sml', '.sig')
               for path in row['canonical_sources']):
            raise ValueError('previously loaded module source reappeared')
        verify_callbacks(row['sources'], row['canonical_sources'], closure, inputs)
    return {'count': len(rows), 'sha256': sha(raw)}


def bootstrap_record(raw, snapshot, closure, inputs, theories, heap_initial):
    if not raw.endswith(b'\n') or len(raw.splitlines()) != 1:
        raise ValueError('bootstrap record is incomplete')
    row = json.loads(raw, object_pairs_hook=pairs)
    if not isinstance(row, dict) or set(row) != {
            'initial_loaded', 'sources', 'canonical_sources', 'before_theories'}:
        raise ValueError('bootstrap schema differs')
    for name in ('initial_loaded', 'sources', 'canonical_sources', 'before_theories'):
        value = row[name]
        if not isinstance(value, list) or any(not isinstance(x, str) or not x for x in value):
            raise ValueError('bootstrap list differs: ' + name)
    initial, sources, before = row['initial_loaded'], row['sources'], row['before_theories']
    if len(set(initial)) != len(initial) or len(set(before)) != len(before):
        raise ValueError('duplicate loaded-module identity')
    if (not isinstance(snapshot, dict) or not isinstance(snapshot.get('modules'), list)
            or any(not isinstance(x, str) for x in snapshot['modules'])):
        raise ValueError('invalid startup snapshot')
    if set(initial) - {'RunSelftest'} != set(snapshot['modules']) - {'selftest'}:
        raise ValueError('initial loaded-module snapshot differs')
    selected = {name + 'Theory' for name in theories}
    if selected & set(heap_initial):
        raise ValueError('selected theory initially loaded')
    if not isinstance(closure, dict) or set(closure) != {'sources'} or not isinstance(closure['sources'], dict):
        raise ValueError('invalid bootstrap closure')
    verify_callbacks(sources, row['canonical_sources'], closure, inputs)
    if not set(initial) <= set(before):
        raise ValueError('initial loaded modules disappeared')
    if ('numLib' in initial or 'Qualification' in initial or
            not {'numLib', 'Qualification', 'testutils', 'Reference',
                 'TrackedLoad', 'TieWitness'} <= set(before)):
        raise ValueError('bootstrap module state differs')
    if not any(x.endswith('/numLib.sml') for x in sources):
        raise ValueError('numLib bootstrap source not observed')
    return {'initial_count': len(initial), 'source_count': len(sources),
            'before_count': len(before), 'sha256': sha(raw)}


def execute(plan, run=subprocess.run):
    if set(plan) != {'arm', 'runtime', 'cwd', 'maxheap_mib', 'environment',
                     'inputs', 'output_plan'}:
        raise ValueError('consumer plan schema differs')
    arm, runtime, env = plan['arm'], Path(plan['runtime']), plan['environment']
    if arm not in ('develop', 'candidate') or not runtime.is_absolute():
        raise ValueError('invalid arm or runtime')
    if type(plan['maxheap_mib']) is not int or plan['maxheap_mib'] <= 0:
        raise ValueError('invalid heap')
    if not isinstance(env, dict) or any(not isinstance(k, str) or not isinstance(v, str)
                                       for k, v in env.items()):
        raise ValueError('invalid environment')
    outputs, matrix, identities = module('outputs'), module('matrix'), module('identities')
    reserved = outputs.verify(outputs.ROOT, plan['output_plan'])
    if plan['output_plan']['arm'] != arm or env.get('HOLDIR') != str(runtime):
        raise ValueError('output arm or runtime differs')
    mapping = {'TASK07_GOAL_IDENTITIES': 'goal-identities.jsonl',
               'TASK07_MATRIX': 'matrix.jsonl',
               'TASK07_PROVIDER_LOADS': 'provider-loads.jsonl',
               'TASK07_BOOTSTRAP': 'bootstrap.json'}
    if arm == 'develop':
        mapping.update({'TASK07_REFERENCE_AUDIT': 'reference-audit.jsonl',
                        'TASK07_REFERENCE_ROWS': 'reference-rows.tsv',
                        'TASK07_PRELOAD_TRACE': 'preload.jsonl',
                        'TASK07_REFERENCE_METRICS': 'reference-metrics.jsonl'})
        audit_names = ['reference-audit.jsonl']
    else:
        mapping.update({'TASK07_NATURAL_AUDIT': 'natural-audit.jsonl',
                        'TASK07_DIRECT_AUDIT': 'direct-audit.jsonl',
                        'TASK07_DIRECT_RANKINGS': 'direct-rankings.jsonl',
                        'TASK07_MODULE_LOADS': 'module-loads.jsonl',
                        'TASK07_PRELOAD_TRACE': 'preload.jsonl',
                        'TASK07_REFERENCE_METRICS': 'reference-metrics.jsonl',
                        'TASK07_DIRECT_METRICS': 'direct-metrics.jsonl'})
        audit_names = ['natural-audit.jsonl', 'direct-audit.jsonl']
    if any(env.get(key) != reserved[leaf] for key, leaf in mapping.items()):
        raise ValueError('SML output path differs from reservation')
    inputs = input_bytes(plan)
    for key in ('HHQUAL_ENTRY', 'HHQUAL_PATHS', 'TASK07_PATHS', 'TASK07_THEORIES',
                'TASK07_PROVIDERS', 'TASK07_GOALS', 'TASK07_COUNTS',
                'TASK07_STARTUP_SNAPSHOT', 'TASK07_BOOTSTRAP_CLOSURE',
                'TASK07_PROVIDER_GRAPH'):
        if env.get(key) not in inputs:
            raise ValueError('unbound input: ' + key)
    if env['HHQUAL_PATHS'] != env['TASK07_PATHS']:
        raise ValueError('bootstrap and profile search paths differ')
    for key in ('TASK07_PRELOAD_INITIAL', 'TASK07_PRELOAD_CLOSURE',
                'TASK07_BOOT_SOURCE', 'TASK07_PRELOAD_BINDINGS'):
        if env.get(key) not in inputs:
            raise ValueError('unbound preload input: ' + key)
    if not Path(env.get('TASK07_BOOT_MODULE', '')).is_absolute():
        raise ValueError('bootstrap module stem is not absolute')
    bindings = json.loads(inputs[env['TASK07_PRELOAD_BINDINGS']], object_pairs_hook=pairs)
    variant = module('preload').validate_bindings(bindings, env, inputs)
    if variant != ('reference' if arm == 'develop' else 'candidate'):
        raise ValueError('arm variant differs')
    if arm == 'candidate':
        for key in ('TASK07_SLICE_SOURCE', 'TASK07_DIRECT_SOURCE',
                    'TASK07_ADAPTER_SOURCE', 'TASK07_MODULE_CLOSURE'):
            if env.get(key) not in inputs:
                raise ValueError('unbound candidate input: ' + key)
        for key in ('TASK07_SLICE_MODULE', 'TASK07_DIRECT_MODULE', 'TASK07_ADAPTER_MODULE'):
            if not Path(env.get(key, '')).is_absolute():
                raise ValueError('candidate module stem is not absolute')
    cwd = Path(plan['cwd']).resolve(strict=True)
    if not cwd.is_relative_to(runtime.resolve(strict=True)):
        raise ValueError('working directory outside runtime')
    argv = [str(runtime / 'bin/hol'), '--gcthreads=1', '--maxheap',
            str(plan['maxheap_mib']), 'run',
            '--holstate=' + str(runtime / 'bin/hol.state.min'),
            env['TASK07_BOOT_MODULE']]
    result = run(argv, cwd=str(cwd), env=env, check=False)
    if result.returncode != 0:
        raise ValueError('HOL consumer failed: ' + str(result.returncode))
    # Verify pinned inputs again before using output. Actual runtime/loader
    # authority, owner and stderr are handled by the reviewed outer wrapper.
    if input_bytes(plan) != inputs:
        raise ValueError('consumer inputs drifted')
    goal_lines = inputs[env['TASK07_GOALS']].decode().splitlines()
    count_lines = inputs[env['TASK07_COUNTS']].decode().splitlines()
    matrix_raw = Path(reserved['matrix.jsonl']).read_bytes()
    if not matrix_raw or not matrix_raw.endswith(b'\n'):
        raise ValueError('matrix output incomplete')
    matrix_lines = matrix_raw.decode().splitlines()
    checks = {}
    for name in audit_names:
        raw = Path(reserved[name]).read_bytes()
        if not raw or not raw.endswith(b'\n'):
            raise ValueError('audit output incomplete: ' + name)
        checks[name] = matrix.validate(goal_lines, count_lines, matrix_lines,
                                       raw.decode().splitlines())
    goal_ids = [line.split('\t')[0] for line in goal_lines]
    metric = module('metrics')
    if arm == 'develop':
        checks['reference-metrics'] = metric.validate(
            reserved['reference-metrics.jsonl'], reserved['reference-audit.jsonl'], goal_ids)
    else:
        raw = Path(reserved['direct-rankings.jsonl']).read_bytes()
        if not raw or not raw.endswith(b'\n'):
            raise ValueError('direct ranking output incomplete')
        checks['direct-rankings.jsonl'] = matrix.validate_direct(matrix_lines,
                                                                  raw.decode().splitlines())
        checks['reference-metrics'] = metric.validate(
            reserved['reference-metrics.jsonl'], reserved['natural-audit.jsonl'], goal_ids)
        checks['direct-metrics'] = metric.validate(
            reserved['direct-metrics.jsonl'], reserved['direct-audit.jsonl'], goal_ids)
        if checks['reference-metrics']['sha256'] != checks['direct-metrics']['sha256']:
            raise ValueError('reference/direct exact metrics differ')
    bootstrap_raw = Path(reserved['bootstrap.json']).read_bytes()
    heap_initial = json.loads(inputs[env['TASK07_PRELOAD_INITIAL']], object_pairs_hook=pairs)['modules']
    checks['bootstrap'] = bootstrap_record(
        bootstrap_raw,
        json.loads(inputs[env['TASK07_STARTUP_SNAPSHOT']], object_pairs_hook=pairs),
        json.loads(inputs[env['TASK07_BOOTSTRAP_CLOSURE']], object_pairs_hook=pairs),
        inputs, inputs[env['TASK07_THEORIES']].decode().splitlines(), heap_initial)
    checks['preload'] = module('preload').validate(
            Path(reserved['preload.jsonl']).read_bytes(),
            json.loads(inputs[env['TASK07_PRELOAD_INITIAL']], object_pairs_hook=pairs),
            json.loads(inputs[env['TASK07_PRELOAD_CLOSURE']], object_pairs_hook=pairs),
            inputs, json.loads(bootstrap_raw, object_pairs_hook=pairs), bindings)
    checks['preload']['variant'] = variant
    if arm == 'candidate':
        checks['module-loads'] = module_records(
            Path(reserved['module-loads.jsonl']).read_bytes(),
            json.loads(inputs[env['TASK07_MODULE_CLOSURE']], object_pairs_hook=pairs), inputs)
    provider_raw = Path(reserved['provider-loads.jsonl']).read_bytes()
    preload_rows = [json.loads(line, object_pairs_hook=pairs)
                    for line in Path(reserved['preload.jsonl']).read_bytes().splitlines()]
    preload_sources = [path for i in (1, 2, 3, 5) for path in preload_rows[i]['canonical_sources']]
    bootstrap_sources = json.loads(bootstrap_raw, object_pairs_hook=pairs)['canonical_sources']
    checks['provider-loads'] = provider_loads(
        provider_raw, inputs[env['TASK07_PROVIDERS']],
        json.loads(inputs[env['TASK07_PROVIDER_GRAPH']], object_pairs_hook=pairs),
        preload_sources, bootstrap_sources, heap_initial)
    identity = identities.identity(runtime, inputs[env['TASK07_THEORIES']],
        inputs[env['TASK07_PROVIDERS']], inputs[env['TASK07_GOALS']],
        Path(reserved['goal-identities.jsonl']).read_bytes())
    target = Path(plan['output_plan']['directory'])
    with (target / 'IDENTITIES.json').open('x', encoding='utf-8') as stream:
        json.dump(identity, stream, sort_keys=True, indent=2); stream.write('\n')
    checks['output_sha256'] = {name: sha(Path(path).read_bytes())
                               for name, path in reserved.items()}
    checks['identities_sha256'] = sha((target / 'IDENTITIES.json').read_bytes())
    with (target / 'MATRIX-CHECKS.json').open('x', encoding='utf-8') as stream:
        json.dump(checks, stream, sort_keys=True, indent=2); stream.write('\n')
    return checks


def main():
    if len(sys.argv) != 3:
        raise SystemExit('usage: consumer.py plan.json sha256')
    raw = Path(sys.argv[1]).read_bytes()
    if sha(raw) != sys.argv[2]:
        raise ValueError('consumer plan hash differs')
    execute(json.loads(raw, object_pairs_hook=pairs))


if __name__ == '__main__':
    main()
