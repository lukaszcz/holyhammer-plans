"""Complete bounded metadata after the two approved candidate phases."""
from pathlib import Path
import hashlib
import json

HERE = Path(__file__).resolve().parent
A = HERE.parent.parent
MAIN = A.parent.parent
C = A / '.agent-files/task18-final-candidate-005'
R = A / '.agent-files/task18-final-reference-005'
OLD_C = A / '.agent-files/task18-final-candidate-004'
OLD_R = A / '.agent-files/task18-final-reference-004'
NORMAL = A / '.agent-files/task18-normal-workflow-014'
REVIEW = MAIN / '.agent-files/tasks/evidence/TASK_18/normal-workflow-014/REVIEW.md'
REV = 'aa4ba062290c9e6f80ebefc92d070f9d6ee6552f'


def read(path):
    return json.loads(path.read_text())


def sha(path):
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def pin(path):
    return dict(source=str(path), sha256=sha(path))


def put(path, value):
    with path.open('x') as stream:
        json.dump(value, stream, sort_keys=True, indent=2)
        stream.write('\n')


closure = pin(NORMAL / 'NORMAL-CLOSURE.json')
review = pin(REVIEW)
assert closure['sha256'] == (
    'e704b5199dd137c193dba6f36bac7066a666076b55874612d542568b1394c9af')
assert review['sha256'] == (
    '474ea6b438a759df751571dbbb502b238b8d65ea512f8b53b578b7898c0a93a7')
assert read(NORMAL / 'NORMAL-CLOSURE.json')['status'] == 'PASS'
records = read(C / 'module-preimages.json')['files']
assert len(records) == 44
phases = {}
for phase in ['build-state', 'export-image']:
    receipt = read(C / 'rows' / (phase + '.json'))
    assert receipt['returncode'] == 0
    assert not any(receipt[k] for k in ['timed_out', 'interrupted', 'oom'])
    phases[phase] = dict(
        primitive_exit=0, receipt=pin(C / 'rows' / (phase + '.json')),
        done=pin(C / 'rows' / (phase + '.done')),
        elapsed_ns=receipt['finished_ns'] - receipt['started_ns'],
        max_rss_kib=receipt['max_rss_kib'], images=receipt['images'])
preloads = [line.split() for line in
            (C / 'rows/build-state.log').read_text().splitlines()
            if line.startswith('HH18_SCREEN_PRELOAD ')]
assert len(preloads) == 1
assert preloads[0][:2] == ['HH18_SCREEN_PRELOAD', '14']
preload_ns = int(preloads[0][2])
assert preload_ns > 0
assert read(C / 'PRIMITIVE-EXITS.json')['all_primitive_exits_zero']
put(C / 'COMPLETED-RESTART-VERIFY.json', dict(
    status='PASS', primitive_exit=0, HOL_children=0,
    all_two_phases_verified=True,
    other_children=[['git', 'rev-parse', 'HEAD'],
                    ['git', 'status', '--porcelain', '--untracked-files=no']]))
put(C / 'POSTRUN.json', dict(
    status='PASS', source_revision=REV,
    frozen_inputs_sha256=sha(C / 'frozen-inputs.json'),
    sealed_inputs=len(read(C / 'frozen-inputs.json')['files']),
    module_binding_files=44,
    reused_preimages=sum(row['reused'] for row in records),
    changed_preimages=sum(not row['reused'] for row in records),
    readback='Completed unchanged run_phase.py verify primitive EXIT0; '
             'all frozen inputs, phase seals and produced images verified.',
    completed_verify=pin(C / 'COMPLETED-RESTART-VERIFY.json'),
    primitive_exits=pin(C / 'PRIMITIVE-EXITS.json'),
    ordinary_preload_calls=14, ordinary_preload_nanoseconds=preload_ns,
    phases=phases, diagnostic_executed=False))
required = ['runtime-binding.json', 'commands.json', 'frozen-inputs.json',
            'module-preimages.json', 'module-declaration.json', 'POSTRUN.json']
required += ['rows/' + phase + suffix
             for phase in ['build-state', 'export-image']
             for suffix in ['.json', '.done']]
put(C / 'runtime-readiness.json', dict(
    schema='task18-two-phase-ready-v4', status='TWO_PHASE_READY',
    source_revision=REV, completed_phases=['build-state', 'export-image'],
    diagnostic_executed=False, module_binding_files=44,
    normal_closure_summary=closure, normal_closure_review=review,
    bindings={name: sha(C / name) for name in required}))
put(C / 'RESULT.json', dict(
    status='PASS_TWO_UNTIMED_PHASES_ONLY', source_revision=REV,
    module_binding_files=44, phases=phases,
    readiness=pin(C / 'runtime-readiness.json'),
    native_timing_started=False, semantic_and_latency_acceptance=False))

# Common candidate inputs reuse its completed readback. Only the existing
# reference-specific dependency set and new metadata require fresh readback.
archive = R / 'prospective-source-001'
archive.mkdir()
for name in ['SOURCE.json', 'PREPARATION.json', 'TRANSPORT.json']:
    (archive / name).write_bytes((R / name).read_bytes())
binding = read(OLD_R / 'runtime-binding.json')
binding.update(source_revision=REV, normal_closure_summary=closure,
               normal_closure_review=review)
put(R / 'runtime-binding.json', binding)
transport = read(R / 'TRANSPORT.json')
transport.update(status='CURRENT_METADATA_ONLY_TRANSPORT',
                 source_revision=REV,
                 current44_module_evidence=pin(C / 'module-preimages.json'),
                 shared_candidate_readback=pin(C / 'POSTRUN.json'))
(R / 'TRANSPORT.json').write_text(
    json.dumps(transport, sort_keys=True, indent=2) + '\n')
preparation = read(R / 'PREPARATION.json')
preparation.update(status='CURRENT_REFERENCE_METADATA_ONLY',
                   source_revision=REV,
                   actual_runtime_binding=pin(R / 'runtime-binding.json'))
(R / 'PREPARATION.json').write_text(
    json.dumps(preparation, sort_keys=True, indent=2) + '\n')
source = read(R / 'SOURCE.json')
source.update(status='FROZEN_CURRENT_REFERENCE_METADATA_ONLY',
              source_revision=REV,
              prospective_source=pin(archive / 'SOURCE.json'))
source['files'] = {str(path.relative_to(R)): sha(path)
                   for path in R.rglob('*') if path.is_file()
                   and path != R / 'SOURCE.json'}
(R / 'SOURCE.json').write_text(
    json.dumps(source, sort_keys=True, indent=2) + '\n')
files = dict(read(C / 'frozen-inputs.json')['files'])
old_common = read(OLD_C / 'frozen-inputs.json')['files']
extras = []
for path, digest in read(OLD_R / 'frozen-inputs.json')['files'].items():
    if path in old_common:
        continue
    current = Path(path.replace(str(OLD_R), str(R)))
    if current != Path(path):
        digest = sha(current)
    else:
        assert sha(current) == digest, 'reference-specific drift: ' + path
    files[str(current)] = digest
    extras.append(str(current))
for path in [C / 'POSTRUN.json', C / 'runtime-readiness.json',
             R / 'BINDING-PENDING.json', R / 'PLAN.txt'] + list(archive.iterdir()):
    files[str(path)] = sha(path)
put(R / 'frozen-inputs.json', dict(files=files))
put(R / 'frozen-inputs-seal.json',
    dict(sha256=sha(R / 'frozen-inputs.json')))
assert sha(R / 'reference.sml') == sha(OLD_R / 'reference.sml')
put(R / 'POSTRUN.json', dict(
    status='PASS_METADATA_TRANSPORT_WITH_SHARED_READBACK_REUSE',
    source_revision=REV, module_binding_files=44,
    frozen_inputs_sha256=sha(R / 'frozen-inputs.json'),
    sealed_inputs=len(files), shared_candidate_readback=pin(C / 'POSTRUN.json'),
    reference_specific_inputs_readback=extras,
    reference_body_byte_identical=True, ordinary_preload_calls=0,
    native_children=0, validator_children=0))
put(R / 'RESULT.json', dict(
    status='PASS_METADATA_ONLY_NO_REFERENCE_TRIAL', source_revision=REV,
    postrun=pin(R / 'POSTRUN.json'), no_reference_image=True))
print(json.dumps(dict(candidate=pin(C / 'runtime-readiness.json'),
                      reference=pin(R / 'POSTRUN.json'),
                      native_timing_started=False)))
