#!/usr/bin/env python3
"""Stage and narrowly qualify a retained neutral-clock runtime; no matrix.

prepare never launches native code. build/qualify are explicit, serialized,
fail-closed steps. An existing started step is never retried.
verify is read-only.
All native commands pass through the epoch's restricted bubblewrap namespace.
"""
import argparse
import difflib
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import tarfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
BASE = ROOT / '.agent-files/artifacts/task31/reference-refresh'
DONOR = Path('/tmp/holyhammer-task18-repair')
REFERENCE = BASE / 'reference-audit-003'
ALIASES = ['task22', 'task20', 'task19', 'task18', 'task17',
           'task13-deps', 'task13-repair', 'task13-performance',
           'task07-repair', 'task15-count-fix', 'task14',
           'task14-restoration', 'task06-support', 'task18-repair',
           'task11-mepo', 'task09-parity']
# An explicit full audited revision is required for each new preparation.
# The sealed preparation, not a mutable branch label, owns this identity.
SOURCE = 'src/holyhammer/hhDeltaContext.sml'
PREFIX = '''local
val refresh_bootstrap = ref 0.0
val refresh_hook_seconds = ref 0.0
val refresh_hook_calls = ref 0
in
structure HHRefreshClock : sig
  val snapshot : unit ->
    {bootstrap_seconds : real, hook_seconds : real, hook_calls : int}
end =
struct
fun snapshot () = {bootstrap_seconds = !refresh_bootstrap,
  hook_seconds = !refresh_hook_seconds, hook_calls = !refresh_hook_calls}
end
'''
PATCHES = [
    ('val originals = ref (List.mapPartial bootstrap',
     'val refresh_bootstrap_clock = Timer.startRealTimer ()\n'
     'val originals = ref (List.mapPartial bootstrap'),
    ('val initial_reader = !TheoryReader.load_thydata_fn',
     'val _ = refresh_bootstrap :=\n'
     '  Time.toReal (Timer.checkRealTimer refresh_bootstrap_clock)\n'
     'val initial_reader = !TheoryReader.load_thydata_fn'),
    ('  val dict = initial_reader args\n',
     '  val dict = initial_reader args\n'
     '  val refresh_hook_clock = Timer.startRealTimer ()\n'),
    ('  in dict end\n',
     '  val _ = refresh_hook_seconds := !refresh_hook_seconds +\n'
     '    Time.toReal (Timer.checkRealTimer refresh_hook_clock)\n'
     '  val _ = refresh_hook_calls := !refresh_hook_calls + 1\n'
     '  in dict end\n')]


def sha(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def put(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open('x') as stream:
        json.dump(value, stream, indent=2, sort_keys=True)
        stream.write('\n')


def patch(data):
    text = data.decode()
    for old, new in PATCHES:
        if text.count(old) != 1:
            raise ValueError('nonunique/missing clock source needle: ' + old)
        text = text.replace(old, new)
    return (PREFIX + text + 'end\n').encode()


def inverse(data):
    text = data.decode()
    if not text.startswith(PREFIX) or not text.endswith('end\n'):
        raise ValueError('clock scope mismatch')
    text = text[len(PREFIX):-4]
    for old, new in reversed(PATCHES):
        if text.count(new) != 1:
            raise ValueError('nonunique/missing inverse clock needle')
        text = text.replace(new, old)
    return text.encode()


def inventory(root):
    result = {}
    for p in sorted(root.rglob('*')):
        name = str(p.relative_to(root))
        if p.is_symlink():
            result[name] = {'link': str(p.readlink())}
        elif p.is_file():
            result[name] = {'sha256': sha(p), 'bytes': p.stat().st_size}
    return result


def run(epoch, label, command, cwd, env=None):
    """Never overwrite first attempt, including a failed/interrupted build."""
    out = epoch / 'qualification' / label
    out.mkdir(parents=True, exist_ok=False)
    argv = [str(epoch / 'run.sh'), '/bin/bash', '--noprofile', '--norc',
            '-c', 'cd ' + shlex.quote(str(cwd)) + ' && exec ' +
            shlex.join([str(x) for x in command])]
    # Whitelist environment additions; no inherited HH18_/HHREF_ controls.
    clean = {k: v for k, v in os.environ.items()
             if not k.startswith(('HH18_', 'HHREF_', 'HH_RUNTIME_'))}
    clean.update(env or {})
    put(out / 'started.json', {'argv': argv,
                              'inner_argv': list(map(str, command)),
                              'cwd': str(cwd), 'environment': env or {}})
    with (out / 'output.log').open('xb') as log:
        measured = ['/usr/bin/time', '-v', '-o', str(out / 'time'),
                    '/usr/bin/timeout', '--signal=KILL', '600'] + argv
        result = subprocess.run(measured, env=clean, stdout=log,
                                stderr=subprocess.STDOUT)
    put(out / 'exit.json', {'returncode': result.returncode,
                           'output_sha256': sha(out / 'output.log')})
    if result.returncode:
        raise RuntimeError('native step failed; retained without retry: ' +
                           label)


def prepare(epoch, candidate_revision):
    if not re.fullmatch(r'[0-9a-f]{40}', candidate_revision or ''):
        raise ValueError('explicit full audited candidate revision required')
    commit = subprocess.check_output(
        ['git', '-C', str(DONOR), 'rev-parse', 'HEAD']).decode().strip()
    if commit != candidate_revision:
        raise ValueError('donor HEAD is not pinned candidate')
    tracked = {}
    tree = subprocess.check_output(['git', '-C', str(DONOR),
        'ls-tree', '-rz', '--full-tree', commit])
    for entry in tree.split(b'\0'):
        if not entry:
            continue
        meta, name = entry.split(b'\t', 1)
        mode, kind, blob = meta.decode().split()
        path = name.decode()
        if kind != 'blob':
            raise ValueError('unsupported source tree entry: ' + path)
        data = subprocess.check_output(['git', '-C', str(DONOR),
            'cat-file', 'blob', blob])
        actual = ((str((DONOR / path).readlink()).encode())
                  if mode == '120000' else (DONOR / path).read_bytes())
        if actual != data:
            raise ValueError('donor tracked source mismatch: ' + path)
        tracked[path] = {'git_blob': blob, 'mode': mode,
                        'sha256': hashlib.sha256(data).hexdigest()}
    epoch.mkdir(parents=True, exist_ok=False)
    put(epoch / 'candidate-source.json', {'commit': commit, 'files': tracked})
    w = epoch / 'work/candidate'
    (epoch / 'runtime').mkdir()
    (epoch / 'driver').mkdir()
    for d in ['scratch', 'state', 'home', 'ordinary', 'tmp',
              'cache/hol4/scratch']:
        (epoch / 'work' / d).mkdir(parents=True)
    # No .git, predecessor receipts, scratch, lock files or compiler outputs
    # named selftest.exe are needed. Keep ordinary object manifests and heaps.
    shutil.copytree(DONOR, w, symlinks=True,
                    ignore=shutil.ignore_patterns('.git', '.agent-files',
                        'scratch', 'state', 'locks', 'selftest.exe',
                        'build-logs'))
    symlinks = []
    for p in sorted(w.rglob('*')):
        if not p.is_symlink():
            continue
        old = str(p.readlink())
        match = re.match(r'/tmp/holyhammer-[^/]+/(.*)', old)
        if match:
            target = w / match.group(1)
            p.unlink()
            p.symlink_to(os.path.relpath(target, p.parent))
        symlinks.append({'path': str(p.relative_to(w)), 'original': old,
                         'staged': str(p.readlink()), 'exists': p.exists()})
    put(epoch / 'symlinks.json', symlinks)
    manifest = json.loads((REFERENCE / 'manifest.json').read_text())
    # Re-verify the retained ordinary attachment before extracting any file.
    archive = REFERENCE / 'archives/public-consumed.tar.gz'
    expected_archive = (
        '1fd21b01c661fef30feb8f32305bd5f9b0239e6ab3750bd7cba894a8ee098b1a')
    if sha(archive) != expected_archive:
        raise ValueError('reference archive hash mismatch')
    expected = {v['member']: v['sha256']
                for v in manifest['locations'].values()
                if v.get('archive', '').endswith('/public-consumed.tar.gz')}
    attachment = []
    prefix = 'tmp/holyhammer-task18-repair-evidence/'
    with tarfile.open(archive) as tar:
        for member in tar.getmembers():
            if not member.name.startswith(prefix + 'fixed-theories/'):
                continue
            suffix = Path(member.name[len(prefix):])
            if not member.isfile() or '..' in suffix.parts:
                raise ValueError('unsafe ordinary attachment')
            target = epoch / 'work/ordinary' / suffix
            target.parent.mkdir(parents=True, exist_ok=True)
            with tar.extractfile(member) as src, target.open('xb') as dst:
                shutil.copyfileobj(src, dst)
            if sha(target) != expected[member.name]:
                raise ValueError('ordinary member hash mismatch')
            attachment.append(member.name)
    if len(attachment) != manifest['ordinary_attachment_files']:
        raise ValueError('incomplete ordinary closure')
    for path, identity in manifest['runtime'].items():
        if sha(w / path) != identity['sha256']:
            raise ValueError('shared ordinary runtime mismatch: ' + path)
    graph = epoch / 'work/reference-graph'
    shutil.copytree(REFERENCE / 'prepared/reference-graph', graph)
    relocations = []
    for p in sorted(graph.iterdir()):
        if p.suffix not in ('.ui', '.uo'):
            continue
        old = p.read_bytes()
        new = old.replace(str(REFERENCE / 'prepared/reference-graph').encode(),
                          str(graph).encode())
        p.write_bytes(new)
        relocations.append({'file': p.name,
                            'before': hashlib.sha256(old).hexdigest(),
                            'after': sha(p)})
    put(epoch / 'reference-relocation.json', relocations)
    # HOLFileSys munges object and generated-theory paths, even for absolute
    # module names. The retained preparation is flat, not a runnable layout.
    for p in sorted(graph.iterdir()):
        if p.suffix in ('.uo', '.ui') or (len(p.stem) > 6 and
                p.stem.endswith('Theory') and
                p.suffix in ('.sml', '.sig', '.dat')):
            objects = graph / '.hol/objs'
            objects.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(p, objects / p.name)
    # Verify exact candidate source bytes against git, not the receiving tree.
    original = (w / SOURCE).read_bytes()
    pinned = subprocess.check_output(['git', '-C', str(DONOR), 'show',
        commit + ':' + SOURCE])
    if original != pinned or original != (DONOR / SOURCE).read_bytes():
        raise ValueError('candidate source differs before replacement')
    changed = patch(original)
    if inverse(changed) != original:
        raise ValueError('instrumentation inverse mismatch')
    (epoch / 'runtime/hhDeltaContext.original.sml').write_bytes(original)
    (epoch / 'runtime/hhDeltaContext.clock.sml').write_bytes(changed)
    (w / SOURCE).write_bytes(changed)
    (epoch / 'runtime/clock.patch').write_text(''.join(difflib.unified_diff(
        original.decode().splitlines(True), changed.decode().splitlines(True),
        fromfile='candidate/' + SOURCE, tofile='clock/' + SOURCE)))
    # Never reuse the donor's child code image as the new clock image.
    (w / 'src/holyhammer/runtime/holyHammer.state').unlink()
    wrapper = (HERE / 'runtime.sh.in').read_text().replace(
        '@EPOCH@', shlex.quote(str(epoch))).replace(
            '@ALIASES@', ' '.join(ALIASES))
    (epoch / 'run.sh').write_text(wrapper)
    (epoch / 'run.sh').chmod(0o755)
    shutil.copyfile(HERE / 'candidate.sml.in', epoch / 'driver/candidate.sml')
    shutil.copyfile(REFERENCE / 'prepared/reference.sml',
                    epoch / 'driver/reference.sml')
    driver_objects = epoch / 'driver/.hol/objs'
    driver_objects.mkdir(parents=True)
    for name in ['candidate', 'reference']:
        (driver_objects / (name + '.ui')).write_text('')
        (driver_objects / (name + '.uo')).write_text(
            str(epoch / 'driver' / (name + '.sml')) + '\n')
    clocktest = epoch / 'qualification-sources/clock'
    clocktest.mkdir(parents=True)
    shutil.copyfile(HERE / 'runtime-selftest.sml', clocktest / 'selftest.sml')
    ref = epoch / 'qualification-sources/reference'
    ref.mkdir()
    for name in ['Reference.sml', 'selftest.sml']:
        shutil.copyfile(REFERENCE / 'drivers/reference' / name,
                        ref / ('checks.sml' if name == 'selftest.sml'
                               else name))
    (ref / 'selftest.sml').write_text(
        'val _ = loadPath := ' + json.dumps(str(graph)) + ' :: !loadPath;\n'
        'val _ = load "mlThmData";\nval _ = load "mlNearestNeighbor";\n'
        'val _ = use "Reference.sml";\nval _ = use "checks.sml";\n')
    for directory in [clocktest, ref]:
        objects = directory / '.hol/objs'
        objects.mkdir(parents=True)
        (objects / 'selftest.ui').write_text('')
        (objects / 'selftest.uo').write_text(str(w / 'sigobj/testutils') +
            '\n' + str(directory / 'selftest.sml') + '\n')
    for name in ['theories.txt', 'goals.tsv', 'E.delta', 'R.delta',
                 'G.delta', 'M.delta']:
        (epoch / 'inputs').mkdir(exist_ok=True)
        shutil.copyfile(REFERENCE / 'inputs' / name, epoch / 'inputs' / name)
    put(epoch / 'preparation.json', {
        'schema': 'TASK18-neutral-clock-runtime-v1', 'epoch': str(epoch),
        'donor': str(DONOR), 'candidate_commit': commit,
        'source_manifest_sha256': sha(epoch / 'candidate-source.json'),
        'reference': str(REFERENCE),
        'reference_manifest_sha256': sha(REFERENCE / 'manifest.json'),
        'clock_original_sha256': hashlib.sha256(original).hexdigest(),
        'clock_instrumented_sha256': sha(w / SOURCE),
        'inverse_checked': True, 'attachment_files': len(attachment),
        'shared_ordinary_runtime': manifest['runtime'], 'aliases': ALIASES,
        'reference_entry_heap': str(w / 'bin/hol.state'),
        'candidate_entry_heap': str(epoch / 'runtime/candidate-clock.state'),
        'tool_identities': {n: sha(HERE / n) for n in
            ['runtime.py', 'runtime.sh.in', 'runtime-selftest.sml']},
        'prepared_files': inventory(epoch), 'launch_ready': False})
    print('prepared', epoch)


def build(epoch, revision=1):
    w = epoch / 'work/candidate'
    run(epoch, 'build-clock-r' + str(revision),
        [w / 'bin/Holmake', '--no_prereqs',
        'holyHammer.state'], w / 'src/holyhammer/runtime')
    shutil.copyfile(w / 'src/holyhammer/runtime/holyHammer.state',
                    epoch / 'runtime/candidate-clock.state')
    # Freeze native outputs separately from preparation's pre-build identities.
    put(epoch / 'runtime/build.json', {
        'clock_sha256': sha(epoch / 'runtime/candidate-clock.state'),
        'tool_identities': {n: sha(HERE / n) for n in
            ['runtime.py', 'runtime.sh.in', 'runtime-selftest.sml']},
        'build_revision': revision,
        'built_files': inventory(w / 'src/holyhammer'),
        'runtime_paths': {'executable': str(w / 'bin/hol'),
            'ordinary_heap': str(w / 'bin/hol.state'),
            'clock_heap': str(epoch / 'runtime/candidate-clock.state')},
        'guards': {n: sha(w / 'src/holyhammer/runtime' / n) for n in
                   ['CodeOnlyStart.sml', 'CodeOnlyEnd.sml', 'Holmakefile']}})
    print('clock runtime built', epoch)


def qualify(epoch, reuse_reference=None):
    w = epoch / 'work/candidate'
    hol = w / 'bin/hol'
    clock = epoch / 'runtime/candidate-clock.state'
    def command(heap, script='selftest'):
        return [hol, 'run', '--holstate=' + str(heap), '--minheap=4096',
                '--maxheap=4096', '--gcthreads=1', script]
    run(epoch, 'neutral-clock-v3', command(clock,
        str(epoch / 'qualification-sources/clock/selftest')),
        epoch / 'qualification-sources/clock')
    runtime_work = epoch / 'work/runtime-test'
    runtime_work.mkdir(exist_ok=True)
    if not (epoch / 'qualification/runtime-selftest/exit.json').exists():
        run(epoch, 'runtime-selftest', command(clock),
            w / 'src/holyhammer/runtime/test',
            {'HH_RUNTIME_ROOT': str(runtime_work)})
    else:
        prior = json.loads((epoch /
            'qualification/runtime-selftest/exit.json').read_text())
        assert prior['returncode'] == 0
        assert prior['output_sha256'] == sha(epoch /
            'qualification/runtime-selftest/output.log')
    if reuse_reference is None:
        run(epoch, 'pinned-reference-selftest-v2', command(w / 'bin/hol.state',
            str(epoch / 'qualification-sources/reference/selftest')),
            epoch / 'qualification-sources/reference')
    else:
        verify(reuse_reference)
        identities = {}
        for name in ['bin/hol', 'bin/hol.state', 'bin/hol.state0',
                     'src/num/termination/numheap']:
            old = reuse_reference / 'work/candidate' / name
            assert sha(old) == sha(w / name), name
            identities[str(old)] = sha(old)
        for old in (reuse_reference / 'work/reference-graph').rglob('*'):
            if old.is_file() and old.suffix not in ('.ui', '.uo'):
                name = old.relative_to(reuse_reference / 'work/reference-graph')
                assert sha(old) == sha(epoch / 'work/reference-graph' / name)
                identities[str(old)] = sha(old)
        receipt = reuse_reference / 'qualification/pinned-reference-selftest-v2'
        end = json.loads((receipt / 'exit.json').read_text())
        assert end['returncode'] == 0
        assert end['output_sha256'] == sha(receipt / 'output.log')
        for name in ['started.json', 'exit.json', 'output.log']:
            identities[str(receipt / name)] = sha(receipt / name)
        put(epoch / 'qualification/reference-reuse.json', {
            'reason': 'identical ordinary runtime and reference sources',
            'identities': identities, 'native_relaunched': False})
    workflow = epoch / 'work/lifecycle'
    workflow.mkdir()
    (workflow / 'work').mkdir()
    os.mkfifo(workflow / 'unread-fifo')
    modes = ['empty-save', 'empty-load', 'prover-save', 'load', 'local',
             'failures', 'reset-unsaved', 'load', 'reset-save',
             'empty-load', 'skip']
    for i, mode in enumerate(modes):
        run(epoch, 'lifecycle-%02d-%s' % (i, mode), command(clock),
            w / 'src/holyhammer/lifecycle', {
                'HH18_MODE': mode, 'HH18_PATH': str(workflow /
                    ('unread-fifo' if mode == 'skip' else 'checkpoint.delta')),
                'HH18_WORK': str(workflow / 'work'), 'HH18_PROVER': 'e'})
    put(epoch / 'qualification/complete.json', {
        'qualified': True, 'timed_matrix_launched': False,
        'reference_heap': str(w / 'bin/hol.state'),
        'candidate_heap': str(clock),
        'receipts': inventory(epoch / 'qualification'),
        'frozen_runtime': inventory(epoch / 'runtime'),
        'frozen_candidate': inventory(w),
        'frozen_reference': inventory(epoch / 'work/reference-graph')})
    print('narrow runtime and public workflow qualified', epoch)


def audit(epoch):
    """Additional missing boundary/closure coverage, then immutable handoff."""
    w = epoch / 'work/candidate'
    graph = epoch / 'work/reference-graph'
    source = epoch / 'qualification-sources/hook-boundary'
    source.mkdir()
    shutil.copyfile(HERE / 'runtime-hook-selftest.sml',
                    source / 'selftest.sml')
    ref = epoch / 'qualification-sources/reference-closure'
    ref.mkdir()
    (ref / 'selftest.sml').write_text('''open HolKernel testutils;
fun check label p = (tprint label; if p then OK () else die label);
val graph = valOf (OS.Process.getEnv "HHREF_MODULE_PATH");
val _ = check "ordinary reference parent contains no product service modules"
  (not (List.exists (String.isPrefix "hh") (Meta.loaded ())));
val _ = List.app (fn path => print ("HHREFPARENT " ^ path ^ "\\n"))
  (PolyML.SaveState.showHierarchy ());
val _ = loadPath := graph :: !loadPath;
val _ = app load ["mlThmData", "mlNearestNeighbor"];
val _ = List.app (fn name => let
  val actual = Binarymap.peek (Meta.fileDirMap (),name ^ ".sml")
  val _ = check ("pinned reference source actually compiled: " ^ name)
    (actual = SOME graph)
  in print ("HHREFSOURCE " ^ name ^ " " ^ valOf actual ^ "\\n") end)
  ["mlThmData", "mlNearestNeighbor", "mlFeature", "smlRedirect"];
val _ = check "reference graph loaded no product service modules"
  (not (List.exists (String.isPrefix "hh") (Meta.loaded ())));
''')
    for directory in [source, ref]:
        objects = directory / '.hol/objs'
        objects.mkdir(parents=True)
        (objects / 'selftest.ui').write_text('')
        (objects / 'selftest.uo').write_text(str(w / 'sigobj/testutils') +
            '\n' + str(directory / 'selftest.sml') + '\n')
    def command(module):
        return [w / 'bin/hol', 'run', '--holstate=' + str(w / 'bin/hol.state'),
                '--minheap=4096', '--maxheap=4096', '--gcthreads=1',
                str(module)]
    run(epoch, 'hook-reader-boundary', command(source / 'selftest'), source,
        {'HHREF_CONTEXT_DIR': str(w / 'src/holyhammer')})
    run(epoch, 'reference-ordinary-closure', command(ref / 'selftest'), ref,
        {'HHREF_MODULE_PATH': str(graph)})
    run(epoch, 'elf-dependencies', ['/usr/bin/ldd', w / 'bin/hol'], epoch)
    manifest = json.loads((REFERENCE / 'manifest.json').read_text())
    for path, identity in manifest['runtime'].items():
        assert sha(w / path) == identity['sha256'], path
    for path, identity in manifest['retained'].items():
        if path.startswith('prepared/reference-graph/') and not path.endswith(
                ('.ui', '.uo')):
            assert sha(graph / Path(path).name) == identity, path
    libraries = {}
    for name in re.findall(r'/[^\s()]+', (epoch /
            'qualification/elf-dependencies/output.log').read_text()):
        path = Path(name)
        if path.is_file():
            libraries[name] = {'resolved': str(path.resolve()),
                               'sha256': sha(path)}
    build_log = w / 'src/holyhammer/runtime/.hol/logs/holyHammer.state'
    parents = re.findall(r'^HHCODERUNTIME parent=(.+)$',
                         build_log.read_text(), re.MULTILINE)
    expected_parents = ['bin/hol.state0', 'src/num/termination/numheap',
                        'bin/hol.state']
    assert parents == ['/tmp/holyhammer-task06-support/' + p
                       for p in expected_parents]
    for n in ['runtime.py', 'runtime.sh.in', 'runtime-selftest.sml',
              'runtime-hook-selftest.sml', 'test_runtime.py']:
        shutil.copyfile(HERE / n, epoch / 'runtime' / ('final-' + n))
    put(epoch / 'runtime/closure.json', {
        'shared_executable': str(w / 'bin/hol'),
        'reference_heap': str(w / 'bin/hol.state'),
        'candidate_heap': str(epoch / 'runtime/candidate-clock.state'),
        'reference_graph': str(graph), 'saved_state_parents': parents,
        'parent_mapping': {old: {'path': str(w / new), 'sha256': sha(w / new)}
                           for old, new in zip(parents, expected_parents)},
        'elf_libraries': libraries, 'build_log_sha256': sha(build_log),
        'code_only_guards_unchanged': all(sha(w /
            'src/holyhammer/runtime' / n) == sha(DONOR /
            'src/holyhammer/runtime' / n) for n in
            ['CodeOnlyStart.sml', 'CodeOnlyEnd.sml', 'Holmakefile']),
        'candidate_template_unchanged': sha(epoch / 'driver/candidate.sml') ==
                                      sha(HERE / 'candidate.sml.in'),
        'generated_reference_unchanged': sha(epoch / 'driver/reference.sml') ==
                           manifest['prepared_source_sha256'],
        'timed_matrix_launched': False})
    put(epoch / 'handoff.json', {'schema': 'TASK18-runtime-handoff-v1',
        'qualified': True, 'timed_matrix_launched': False,
        'files': inventory(epoch)})
    print('runtime closure and reader boundary audited and sealed', epoch)


def verify(epoch):
    prep = json.loads((epoch / 'preparation.json').read_text())
    original = (epoch / 'runtime/hhDeltaContext.original.sml').read_bytes()
    changed = (epoch / 'work/candidate' / SOURCE).read_bytes()
    if inverse(changed) != original or patch(original) != changed:
        raise ValueError('inverse clock audit failed')
    if sha(epoch / 'runtime/hhDeltaContext.original.sml') != prep[
            'clock_original_sha256']:
        raise ValueError('original identity mismatch')
    receipt = json.loads((epoch / 'qualification/complete.json').read_text())
    for path, key in [('qualification', 'receipts'),
                      ('runtime', 'frozen_runtime'),
                      ('work/candidate', 'frozen_candidate'),
                      ('work/reference-graph', 'frozen_reference')]:
        for name, identity in receipt[key].items():
            p = epoch / path / name
            if 'link' in identity:
                good = p.is_symlink() and str(p.readlink()) == identity['link']
            else:
                good = p.is_file() and sha(p) == identity['sha256']
            if not good:
                raise ValueError('frozen runtime mismatch: ' + str(p))
    final_handoff = epoch / 'handoff-v2.json'
    handoff = (final_handoff if final_handoff.exists()
               else epoch / 'handoff.json')
    if handoff.exists():
        sealed = json.loads(handoff.read_text())
        for name, identity in sealed['files'].items():
            p = epoch / name
            if 'link' in identity:
                good = p.is_symlink() and str(p.readlink()) == identity['link']
            else:
                good = p.is_file() and sha(p) == identity['sha256']
            if not good:
                raise ValueError('sealed runtime mismatch: ' + str(p))
    print('qualified runtime readback verified; zero native launches', epoch)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=[
        'prepare', 'build', 'qualify', 'audit', 'verify'])
    parser.add_argument('--epoch', default='engineering-003')
    parser.add_argument('--candidate-revision',
                        help='full audited revision; required for prepare')
    parser.add_argument('--reuse-reference-epoch', type=Path)
    parser.add_argument('--revision', type=int, default=1,
                        help='explicit build revision; no implicit retries')
    args = parser.parse_args()
    if not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_-]*', args.epoch):
        parser.error('epoch must be one safe path component')
    epoch = (BASE / args.epoch).resolve()
    if args.action == 'prepare':
        prepare(epoch, args.candidate_revision)
    elif args.action == 'build':
        build(epoch, args.revision)
    elif args.action == 'qualify':
        qualify(epoch, args.reuse_reference_epoch.resolve()
                if args.reuse_reference_epoch else None)
    else:
        globals()[args.action](epoch)


if __name__ == '__main__':
    main()
