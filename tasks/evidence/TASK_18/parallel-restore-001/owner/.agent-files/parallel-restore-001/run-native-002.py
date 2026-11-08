from pathlib import Path
import datetime
import hashlib
import json
import os
import shutil
import subprocess
import tempfile

WORK = Path(__file__).resolve().parents[2]
EVIDENCE = Path(__file__).resolve().parent / 'native-002'
BASE = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/'
            'task18-lifecycle')
EVIDENCE.mkdir(exist_ok=False)
PREP = json.loads((EVIDENCE.parent / 'PREPARATION.json').read_text())


def digest(path):
    result = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            result.update(block)
    return result.hexdigest()


def write_json(name, value):
    (EVIDENCE / name).write_text(json.dumps(value, indent=2) + '\n')


for name, expected in PREP['files'].items():
    assert digest(WORK / name) == expected, name
assert subprocess.check_output(
    ['git', 'rev-parse', 'HEAD'], cwd=BASE, text=True).strip().startswith(
        'bf5745860d')
stage = Path(tempfile.mkdtemp(prefix='task18-parallel-nb-002-', dir='/tmp'))
(EVIDENCE / 'stage.path').write_text(str(stage) + '\n')
sources = {
    'hhNBData.sig': WORK / 'src/holyhammer/hhNBData.sig',
    'hhNBData.sml': WORK / 'src/holyhammer/hhNBData.sml',
    'holyHammer.sig': WORK / 'src/holyhammer/holyHammer.sig',
    'holyHammer.sml': WORK / 'src/holyhammer/holyHammer.sml',
    'selftest.sml': WORK / 'src/holyhammer/nb-test/selftest.sml',
}
for name, source in sources.items():
    shutil.copy2(source, stage / name)
    assert digest(source) == digest(stage / name)
(stage / 'Holmakefile').write_text(
    f'INCLUDES = {BASE}/src/holyhammer '
    f'{BASE}/src/holyhammer/learning-fixtures\n\n'
    'holyHammer.uo: holyHammer.sml hhNBData.uo\n'
    'selftest.uo: selftest.sml hhNBData.uo holyHammer.uo '
    f'{BASE}/src/holyhammer/hhNBSelftest.uo '
    f'{BASE}/src/holyhammer/hhMeshSelftest.uo\n')
entry_files = [BASE / name for name in [
    'bin/Holmake', 'bin/hol', 'bin/hol.state',
    'src/AI/sml_inspection/smlParallel.sml',
    'sigobj/smlParallel.uo',
    'src/holyhammer/hhNB.sml', 'src/holyhammer/.hol/objs/hhNB.uo',
    'src/holyhammer/hhLearnDelta.sml',
    'src/holyhammer/.hol/objs/hhLearnDelta.uo',
]]
guards = {str(path): digest(path) for path in entry_files}
inputs = {str(stage / name): digest(stage / name) for name in sources}
inputs[str(stage / 'Holmakefile')] = digest(stage / 'Holmakefile')
env = dict(os.environ, HOLDIR=str(BASE), TMPDIR='/tmp', PWD=str(stage))
build = ['/usr/bin/time', '-v', '-o', str(EVIDENCE / 'build.resources'),
         'timeout', '-k', '1s', '120s', str(BASE / 'bin/Holmake'),
         f'--holdir={BASE}', f'--holstate={BASE}/bin/hol.state',
         '--heap-size=4096', '--no_prereqs', 'selftest.uo']
run = ['/usr/bin/time', '-v', '-o', str(EVIDENCE / 'run.resources'),
       'timeout', '-k', '1s', '120s', str(BASE / 'bin/hol'),
       '--gcthreads=1', '--maxheap=4096', 'run',
       f'--holstate={BASE}/bin/hol.state', 'selftest']
write_json('INPUTS.json', {
    'cwd': str(stage), 'environment': {'HOLDIR': str(BASE), 'TMPDIR': '/tmp'},
    'reviewed_source_files': PREP['files'], 'staged_inputs': inputs,
    'entry_and_direct_dependency_readbacks': guards,
    'commands': {'build': build, 'run': run},
    'scope': 'Focused test only; no runtime copy or qualification inventory.',
})


def phase(label, command):
    (EVIDENCE / f'{label}.started').write_text(
        datetime.datetime.now(datetime.timezone.utc).isoformat() + '\n')
    with (EVIDENCE / f'{label}.log').open('w') as output:
        result = subprocess.run(command, cwd=stage, env=env,
                                stdout=output, stderr=subprocess.STDOUT)
    (EVIDENCE / f'{label}.exit').write_text(str(result.returncode) + '\n')
    return result.returncode


build_exit = phase('build', build)
run_exit = None
metadata = {}
if build_exit == 0:
    objects = stage / '.hol/objs'
    for module in ['hhNBData', 'holyHammer', 'selftest']:
        for suffix in ['ui', 'uo']:
            path = objects / f'{module}.{suffix}'
            shutil.copy2(path, EVIDENCE / f'{module}.{suffix}.before')
    for module, dependencies in [
            ('holyHammer', ['hhNBData']),
            ('selftest', ['hhNBData', 'holyHammer'])]:
        path = objects / f'{module}.uo'
        original = path.read_text()
        assert str(stage / f'{module}.sml') in original, module
        prefix = ''.join(str(stage / name) + '\n' for name in dependencies)
        path.write_text(prefix + original)
        shutil.copy2(path, EVIDENCE / f'{module}.uo.loaded')
        metadata[module] = {
            'first_dependencies': dependencies,
            'before_sha256': digest(EVIDENCE / f'{module}.uo.before'),
            'loaded_sha256': digest(path),
            'source': str(stage / f'{module}.sml'),
            'source_sha256': digest(stage / f'{module}.sml'),
        }
    assert str(stage / 'hhNBData.sml') in (
        objects / 'hhNBData.uo').read_text()
    metadata['hhNBData'] = {
        'normal_metadata_sha256': digest(objects / 'hhNBData.uo'),
        'source': str(stage / 'hhNBData.sml'),
        'source_sha256': digest(stage / 'hhNBData.sml'),
    }
    write_json('LOAD_ORDER.json', {
        'modules': metadata,
        'rule': 'Captured004 normal metadata plus first-load prefixes; '
                'Meta caches module basenames. Stage hhNBData and holyHammer '
                'therefore precede all A consumers.',
    })
    for name, expected in inputs.items():
        assert digest(name) == expected, name
    run_exit = phase('run', run)

print(json.dumps({'native_commands_finished': True, 'build_exit': build_exit, 'run_exit': run_exit}), flush=True)

after = {name: digest(name) for name in guards}
assert after == guards, 'A runtime/direct inputs changed'
for name, expected in inputs.items():
    assert digest(name) == expected, name
for name, expected in PREP['files'].items():
    assert digest(WORK / name) == expected, name
retained = EVIDENCE / 'stage'
shutil.copytree(stage, retained, symlinks=True)
retained_files = {}
for path in stage.rglob('*'):
    if path.is_file() and not path.is_symlink():
        relative = path.relative_to(stage)
        expected = digest(path)
        assert digest(retained / relative) == expected, str(relative)
        retained_files[str(relative)] = expected
write_json('STAGE_READBACK.json', retained_files)
result = {'build_exit': build_exit, 'run_exit': run_exit,
          'entry_and_direct_inputs_unchanged': True,
          'reviewed_sources_unchanged': True, 'retained_stage': str(retained),
          'temporary_stage': str(stage), 'native_lane': 'released on exit',
          'scope': 'Focused functional evidence; no timing/acceptance claim.'}
write_json('RESULT.json', result)
assert stage.parent == Path('/tmp')
assert stage.name.startswith('task18-parallel-nb-002-')
shutil.rmtree(stage)
result['cleanup'] = 'Task-owned /tmp stage removed after exact retained readback'
write_json('RESULT.json', result)
print(json.dumps(result, indent=2), flush=True)
raise SystemExit(build_exit if build_exit != 0 else run_exit)
