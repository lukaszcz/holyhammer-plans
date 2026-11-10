"""Bind the existing 57-slot screen after two untimed runtime builds.

Usage: python3 -B generate-config.py FINAL_CANDIDATE_EPOCH NEW_MATERIALS
The final epoch must already have completed/reviewed runtime receipts. This
script supplies config data only; existing controller owns schedule/checks.
"""
from pathlib import Path
import copy
import hashlib
import json
import re
import sys

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
A = Path(json.loads((HERE / 'FIXED.json').read_text())
         ['expected_candidate_epoch']).parent.parent
TOOLS = A / '.agent-files/task18-reference-accounting-002'
sys.path.insert(0, str(TOOLS))
import checker


def read(path):
    return json.loads(Path(path).read_text())


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def main():
    candidate, target = map(lambda s: Path(s).resolve(), sys.argv[1:])
    assert not target.exists(), 'exclusive new material directory required'
    # Source/runtime acceptance is a root/reviewer gate, not inferred here.
    fixed = read(HERE / 'FIXED.json')
    assert candidate == Path(fixed['expected_candidate_epoch'])
    binding = read(candidate / 'runtime-binding.json')
    revision = binding['source_revision']
    assert re.fullmatch(r'[0-9a-f]{40}', revision), 'final revision missing'
    readiness_path = candidate / 'runtime-readiness.json'
    readiness = read(readiness_path)
    assert readiness['schema'] == 'task18-two-phase-ready-v4'
    assert readiness['status'] == 'TWO_PHASE_READY'
    assert readiness['source_revision'] == revision
    assert readiness['completed_phases'] == ['build-state', 'export-image']
    assert readiness['diagnostic_executed'] is False
    declaration = fixed['module_declaration']
    assert sha(declaration['source']) == declaration['sha256']
    declared = read(declaration['source'])
    modules, suffixes = declared['modules'], declared['suffixes']
    assert len(modules) == len(set(modules))
    assert suffixes == ['sig', 'sml', 'ui', 'uo']
    expected_files = len(modules) * len(suffixes)
    assert readiness['module_binding_files'] == expected_files
    assert binding['modules'] == modules
    assert binding['module_suffixes'] == suffixes
    records = read(candidate / 'module-preimages.json')['files']
    assert len(records) == expected_files
    assert {(entry['module'], entry['suffix']) for entry in records} == {
        (module, suffix) for module in modules for suffix in suffixes}
    required = {'runtime-binding.json', 'commands.json',
                'frozen-inputs.json', 'module-preimages.json',
                'module-declaration.json', 'POSTRUN.json'} | {
        'rows/' + phase + suffix
        for phase in ('build-state', 'export-image')
        for suffix in ('.json', '.done')}
    assert set(readiness['bindings']) == required
    for name, digest in readiness['bindings'].items():
        assert sha(candidate / name) == digest, 'readiness binding drift'
    closure = readiness['normal_closure_summary']
    closure_review = readiness['normal_closure_review']
    for entry in (closure, closure_review):
        assert set(entry) == {'source', 'sha256'}
        assert sha(entry['source']) == entry['sha256'], (
            'normal closure evidence drift')
    summary = read(closure['source'])
    assert summary['status'] == 'PASS'
    assert summary['source_revision'] == revision
    # Actual reused/fresh coverage and independent verdict are reviewed
    # from this pinned summary; no named historical run implies success.
    for suffix in ('.started', '.json', '.done'):
        assert not (candidate / 'rows' / ('M-diagnostic' + suffix)).exists(), (
            'single-M timing is outside the two-phase readiness route')
    assert sha(fixed['old_direct_config']) == fixed['old_direct_config_sha256']
    old = read(fixed['old_direct_config'])
    fixture = read(old['files']['qualification/fixture.json']['source'])
    transported = copy.deepcopy(fixture)
    transported['checkpoint_hashes'] = {
        state: entry['sha256'] for state, entry in fixed['states'].items()}
    assert {k: v for k, v in transported.items() if k != 'checkpoint_hashes'} == {
        k: v for k, v in fixture.items() if k != 'checkpoint_hashes'}
    target.mkdir(parents=True)
    files = {}

    def existing(name, entry):
        retained = fixed.get('external_runtime_retention', {}).get(
            entry['source'])
        if retained is not None:
            assert retained['sha256'] == entry['sha256']
            entry = retained
        files[name] = dict(entry)
        return name

    def generated(name, value):
        path = target / name
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open('x') as stream:
            json.dump(value, stream, sort_keys=True, separators=(',', ':'))
            stream.write('\n')
        return existing(name, dict(source=str(path), sha256=sha(path)))

    # Reuse qualified semantic data and all 17 independent output oracles.
    for name, entry in old['files'].items():
        if name.startswith(('inputs/', 'qualification/', 'controls/')):
            existing(name, entry)
    existing('provenance/original-fixture.json',
             old['files']['qualification/fixture.json'])
    for state, entry in fixed['states'].items():
        existing('inputs/' + state + '.delta', entry)
    existing('inputs/paths.txt', fixed['current_paths'])
    generated('qualification/fixture.json', transported)
    generated('provenance/wire-transport.json', fixed['transport'])
    for name, entry in old['files'].items():
        if not name.startswith('oracles/'):
            continue
        oracle = read(entry['source'])
        derivative = copy.deepcopy(oracle)
        for evidence in oracle['independent_evidence']:
            if evidence != 'qualification/fixture.json':
                existing(evidence, old['files'][evidence])
        derivative['independent_evidence']['qualification/fixture.json'] = (
            files['qualification/fixture.json']['sha256'])
        assert {k: v for k, v in derivative.items()
                if k != 'independent_evidence'} == {
            k: v for k, v in oracle.items() if k != 'independent_evidence'}
        existing('provenance/original-' + Path(name).name, entry)
        generated(name, derivative)
    screen = read(old['files']['controls/screen.json']['source'])
    screen['candidate_revision'] = revision
    generated('controls/screen.json', screen)
    for name, entry in fixed['provenance'].items():
        existing(name, entry)
    existing('provenance/candidate-runtime-readiness.json',
             dict(source=str(readiness_path), sha256=sha(readiness_path)))
    for name, digest in readiness['bindings'].items():
        existing('provenance/candidate-ready-' + name.replace('/', '-'),
                 dict(source=str(candidate / name), sha256=digest))
    existing('provenance/normal-closure-summary.json', closure)
    existing('provenance/normal-closure-review', closure_review)

    roles = {}
    identity = {}
    by_path = {v['source']: k for k, v in files.items()}
    for role, epoch in [('candidate', candidate),
                        ('reference', Path(fixed['reference_epoch']))]:
        commands = read(epoch / 'commands.json')
        command = commands['M-diagnostic' if role == 'candidate'
                           else 'R-diagnostic']
        prefix, zero = fixed['kernel_paths']
        if role == 'reference':
            assert command['argv'][0] == prefix
            assert '--holstate=' + zero in command['argv']
        else:
            for phase in ('build-state', 'export-image'):
                assert commands[phase]['argv'][0] == prefix
            build = commands['build-state']['argv']
            assert build[build.index('-b') + 1] == zero
        roles[role] = command
        names = []
        if role == 'candidate':
            # Produced images postdate frozen-inputs: bind their completed
            # phase receipts and exact bytes, never existence alone.
            for phase, suffix in [('build-state', 'state'),
                                  ('export-image', 'exe')]:
                receipt_path = epoch / 'rows' / (phase + '.json')
                receipt = read(receipt_path)
                marker_path = epoch / 'rows' / (phase + '.done')
                marker = read(marker_path)
                assert marker[str(receipt_path)] == sha(receipt_path)
                assert receipt['returncode'] == 0 and not any(
                    receipt[k] for k in ['timed_out', 'interrupted', 'oom'])
                path = str(epoch / 'materials' / ('hh-role.' + suffix))
                assert set(receipt['images']) == {path}
                digest = receipt['images'][path]
                assert sha(path) == digest, 'produced image byte drift'
                name = 'runtime/candidate-produced-' + suffix
                existing(name, dict(source=path, sha256=digest))
                by_path[path] = name
                names.append(name)
                existing('provenance/candidate-' + phase + '.json',
                         dict(source=str(receipt_path),
                              sha256=sha(receipt_path)))
                existing('provenance/candidate-' + phase + '.done',
                         dict(source=str(marker_path), sha256=sha(marker_path)))
                if suffix == 'exe':
                    assert command['argv'][0] == path
        for index, (path, digest) in enumerate(
                read(epoch / 'frozen-inputs.json')['files'].items()):
            name = by_path.get(path)
            if name is None:
                name = 'runtime/' + role + '-%04d' % index
                existing(name, dict(source=path, sha256=digest))
                by_path[path] = name
            names.append(name)
        identity[role] = names
    kernel = [by_path[path] for path in fixed['kernel_paths']]
    launch = {}
    for index, slot in enumerate(checker.schedule()):
        role = slot['role']
        method = {'kNN': 'knn', 'MePo': 'mepo', 'NB': 'nb',
                  'MeSh': 'mesh'}[slot['method']]
        state = slot['state']
        name = 'slot-%02d' % index
        arm = role + '-' + method + '-' + state
        command = copy.deepcopy(roles[role])
        command['cwd'] = '{root}'
        env = command['env']
        for variable, logical in [('HHREF_PATHS', 'inputs/paths.txt'),
                                  ('HHREF_THEORIES', 'inputs/theories.txt'),
                                  ('HHREF_GOALS', 'inputs/goals.tsv')]:
            env[variable] = files[logical]['source']
        env['HHREF_CHECKPOINT'] = files['inputs/' + state + '.delta']['source']
        env.pop('HHREF_QUALIFY', None)
        env.update(HHREF_EPOCH='{epoch}', HHREF_ROW='{slot_id}',
                   HHREF_METHOD='{method}', HHREF_STATE='{state}',
                   HHREF_ROTATION='{rotation}')
        if role == 'reference':
            env['HHREF_AUDIT'] = '{root}/work/{slot_id}/corpus.jsonl'
        control = ['controls/screen.json', 'controls/external.json',
                   'controls/' + arm + '.json']
        if role == 'candidate' and method in ('nb', 'mesh'):
            control.append(fixture['snapshots'][state]['path'])
        launch[name] = dict(command=command,
            validator=copy.deepcopy(old['launch'][name]['validator']),
            oracle='oracles/' + arm + '.json',
            outputs=['work/' + name + '/corpus.jsonl']
                    if role == 'reference' else [],
            identity_files=dict(source=identity[role], runtime=identity[role],
                kernel=kernel,
                inputs=list(dict.fromkeys(
                    [k for k in files if k.startswith(('inputs/',
                                                      'qualification/'))] +
                    list(read(files['oracles/' + arm + '.json']['source'])
                         ['independent_evidence']))),
                checkpoint=['inputs/' + state + '.delta'], controls=control))
    manifest = copy.deepcopy(old['manifest'])
    manifest.update(schema_version=checker.SCHEMA,
                    candidate_revision=revision, epoch=target.name)
    config = dict(manifest=manifest, files=files,
                  policy=old['policy'], launch=launch, direct_inputs=True)
    assert len(launch) == 57 and len([k for k in launch
        if launch[k]['oracle'].startswith('oracles/reference-')]) == 9
    with (target / 'config.json').open('x') as stream:
        json.dump(config, stream, indent=2, sort_keys=True)
        stream.write('\n')
    print('Prepared config only: 48 candidate + 9 bare reference slots')


if __name__ == '__main__':
    main()
