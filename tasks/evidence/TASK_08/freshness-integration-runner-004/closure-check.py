#!/usr/bin/env python3
"""Fail-closed descriptor/helper inventory; not a dynamic-read trace."""
import hashlib
import json
import subprocess
import sys
from pathlib import Path

HELPERS = ('readiness-process', 'readiness-lifecycle-selftest',
           'readiness-native-selftest', 'learn-base-process', 'base-process',
           'store-process', 'learning-process', 'eval-restart-process')
# Holmakefile links the native readiness helper from readiness-process.uo.
HELPER_ROOTS = {name: name for name in HELPERS}
HELPER_ROOTS['readiness-native-selftest'] = 'readiness-process'
ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
FULL_PROBE = ROOT / '.agent-files/tasks/evidence/TASK_06/heap-loaded-probe-002'
CORE_PROBE = ROOT / '.agent-files/tasks/evidence/TASK_07/state0-loaded-probe-prep-002'
FULL_AUTHORITY = ROOT / '.agent-files/tasks/evidence/TASK_06/full-validation-006/AUTHORITY.json'
PROBE_HASHES = {
    FULL_PROBE / 'before.sha256': '1f77d981aff2d48df3ba537e09ff07f5098cb2934d7a8219a4175fae39db86f5',
    FULL_PROBE / 'after.sha256': '1f77d981aff2d48df3ba537e09ff07f5098cb2934d7a8219a4175fae39db86f5',
    FULL_PROBE / 'run/output.log': 'e017fe0879142ac404bd57ff30399ac224bd77701a4f4881aaca4d0e8c7e4868',
    FULL_PROBE / 'run/EXIT.json': '36683daa089d2bcc47678ab2c5bea91175acefa28d451def637894ab596768de',
    FULL_PROBE / 'run/COMMAND.json': '243243f4e62616870c161a99ea88282ea0f9bece73b6f782872cde83a5e5b377',
    FULL_PROBE / 'stage/selftest.sml': '1724fe9e60d5dcee7d145f22db98fa6a9cf637e6a5e456769639d3ba93a16e11',
    FULL_PROBE / 'stage/selftest.exe': 'f3916e85bef733515cff4ea9fd6e824bdea5c11f46049c5e8329ffe735302ca1',
    FULL_PROBE / 'original-descriptor.uo': 'be7fc5f906029b1e2671b3c5400d412043eacfc245b91fec8aa746c11d5b2d45',
    FULL_AUTHORITY: '04960413f529a2a570365cb199b4fa57b75286b95806b15019582b7f4b2c6a76',
    CORE_PROBE / 'before.sha256': '3604bfb88389dc4f168e47f5a4ca5dd8224c0c6915ad820ed47ad5f3809ed215',
    CORE_PROBE / 'after-check.txt': '367a27a42a54211f730b9b146f5306a86ddffdfab73bdc467386aa5a306d41ac',
    CORE_PROBE / 'capture.sh': 'a210fa48dad491dce3b501686911d5bd7b4f35be9acbaf68fa704ea6a46ba952',
    CORE_PROBE / 'drive.py': 'bc3759b6f0617630d5eee1df25925b3909208b824a095f962e79a4e052723107',
    CORE_PROBE / 'stage/selftest.sml': '1724fe9e60d5dcee7d145f22db98fa6a9cf637e6a5e456769639d3ba93a16e11',
    CORE_PROBE / 'run/output.log': 'ccf99083cdcb1a215ba59b15aaf055c5f35987aafb5f96f982a3c2a318afe60a',
    CORE_PROBE / 'run/EXIT.json': '2c29b6812f24d05bfa5cfd3e3f93d1d12ef8634ab5f38b6fb23dddd85268bedb',
    CORE_PROBE / 'run/COMMAND.json': '360b475a734da5762ba1358e1642d510f00baf0e7e74dee65ee44efa56c67f7e',
    CORE_PROBE / 'exit.txt': '9a271f2a916b0b6ee6cecb2426f0b3206ef074578be55d9bc94f6f3fe3ab86aa',
}
HEAP_HASHES = {
    'bin/hol': '12773bb444d383c58f6bb187da58d54c1a65eb7e02f513fb5bb03d611caf1777',
    'bin/hol.state': 'a554c13e624a19f929c7b5a5330cdbf982d8e0a364afa1932e823d596e92e46f',
    'bin/hol.state0': '2f3a14d6b2dc3d455bbd387cd6516ea6d9c03090750b04b08cc1816e0a2908c9',
    'tools-poly/poly/poly-init2.ML': '8b17ee27bcb422feba249f91e05983e545a4f2f9e43bdeb2a515ad6562bc6d7f',
}
CORE_HELPERS = {'readiness-lifecycle-selftest', 'readiness-native-selftest'}
REQUIRED = ('hhDirectKnn.sml', 'hhDirectKnn.sig',
            'hhReconstruct.sml', 'hhReconstruct.sig',
            'hhSchedule.sml', 'hhSchedule.sig', 'hhScheduleCore.sml',
            'holyHammer.sml', 'selftest.sml')


def native_libs(path, identities):
    output = subprocess.run(['/usr/bin/ldd', str(path)], check=True,
                            text=True, capture_output=True).stdout
    paths = []
    for line in output.splitlines():
        if 'not found' in line:
            raise ValueError('missing native dependency: ' + line)
        words = line.strip().split()
        if '=>' in words:
            value = words[words.index('=>') + 1]
        elif words and words[0].startswith('/'):
            value = words[0]
        else:
            continue
        if not value.startswith('/'):
            raise ValueError('unexpected native dependency: ' + line)
        paths.append(Path(value))
    return identities(paths)


def validate_helper_roots(mapping):
    expected = {
        'readiness-process': 'readiness-process',
        'readiness-lifecycle-selftest': 'readiness-lifecycle-selftest',
        'readiness-native-selftest': 'readiness-process',
        'learn-base-process': 'learn-base-process',
        'base-process': 'base-process',
        'store-process': 'store-process',
        'learning-process': 'learning-process',
        'eval-restart-process': 'eval-restart-process',
    }
    if mapping != expected:
        raise ValueError('helper-to-descriptor mapping differs from Holmakefile')


def sha(path):
    digest = hashlib.sha256()
    with Path(path).open('rb') as inp:
        for block in iter(lambda: inp.read(1024 * 1024), b''):
            digest.update(block)
    return digest.hexdigest()


def safe_loaded(names, synthetic_selftest):
    if len(set(names)) != len(names) or any(not n or '/' in n for n in names):
        raise ValueError('invalid or duplicate preloaded module names')
    if synthetic_selftest:
        if names.count('selftest') != 1:
            raise ValueError('probe selftest module missing or duplicated')
        names = [name for name in names if name != 'selftest']
    prohibited = {'selftest', 'Task07Probe', 'holyHammer', *HELPERS,
                  *HELPER_ROOTS.values()}
    if any(name.startswith('hh') or name in prohibited for name in names):
        raise ValueError('candidate or instrumented module already loaded')
    return names


def checked_probe_receipt(directory):
    result = json.loads((directory / 'run/EXIT.json').read_bytes())
    if (result.get('returncode') != 0 or result.get('timeout') is not False or
            result.get('group_clean') is not True or
            result.get('surviving_group_after_leader') is not False or
            result.get('error') is not None or
            result.get('interrupted_signal') is not None):
        raise ValueError('preloaded-module probe owner not clean')


def probe_names(path):
    return [line.removeprefix('HEAP_LOADED ') for line in
            path.read_text().splitlines() if line.startswith('HEAP_LOADED ')]


def verified_loaded(runtime):
    for path, expected in PROBE_HASHES.items():
        if sha(path) != expected:
            raise ValueError('preloaded probe evidence changed: ' + str(path))
    for path, expected in HEAP_HASHES.items():
        if sha(runtime / path) != expected:
            raise ValueError('heap/startup identity changed: ' + path)
    checked_probe_receipt(FULL_PROBE)
    checked_probe_receipt(CORE_PROBE)
    full = safe_loaded(probe_names(FULL_PROBE / 'run/output.log'), True)
    core = safe_loaded(probe_names(CORE_PROBE / 'run/output.log'), False)
    saved = json.loads(FULL_AUTHORITY.read_bytes())['heap_loaded']
    if full != saved or len(full) != 435 or len(core) != 206:
        raise ValueError('preloaded-module list differs from qualified probe')
    if not set(core).issubset(set(full)):
        raise ValueError('state0 module list is not contained in full heap')
    command = json.loads((CORE_PROBE / 'run/COMMAND.json').read_bytes())['command']
    expected = [str(runtime / 'bin/hol'), '--gcthreads=1', 'run',
                '--holstate=' + str(runtime / 'bin/hol.state0'),
                str(CORE_PROBE / 'stage/selftest.sml')]
    if command[-len(expected):] != expected:
        raise ValueError('state0 probe argv differs')
    return full, core


def verify_graph_sources(entries, runtime, candidate, paths):
    for relative in paths:
        path = str(runtime / relative)
        item = entries.get(path)
        if item is None or item.get('sha256') != sha(candidate / relative):
            raise ValueError('candidate graph source differs: ' + relative)


def fresh_fixture(runtime, work, paths, namespace, full_loaded):
    if 'hh08FreshLoadTheory' in full_loaded:
        raise ValueError('fresh-load fixture already present in initial heap')
    stem = work / 'hh08FreshLoadTheory'
    files = namespace['closure'](
        runtime, work, paths, [str(stem)], preloaded=full_loaded)
    required = [namespace['physical'](Path(str(stem) + suffix))
                for suffix in ('.ui', '.uo', '.sig', '.sml', '.dat')]
    required.append(work / 'hh08FreshLoadScript.sml')
    if required[3] not in files:
        raise ValueError('fresh-load descriptor does not use generated source')
    entries = namespace['identities'](files + required)
    for path in required:
        if not path.resolve(strict=True).is_relative_to(runtime):
            raise ValueError('fresh-load fixture outside runtime: ' + str(path))
    return entries


def build_manifest(runtime, namespace):
    validate_helper_roots(HELPER_ROOTS)
    runtime = Path(runtime).resolve(strict=True)
    work = runtime / 'src/holyhammer'
    paths = [work, work / 'learning-fixtures', runtime / 'sigobj']
    full_loaded, core_loaded = verified_loaded(runtime)
    full_roots = [str(work / 'selftest')] + [str(work / HELPER_ROOTS[helper])
        for helper in HELPERS if helper not in CORE_HELPERS]
    core_roots = [str(work / HELPER_ROOTS[helper]) for helper in HELPERS
                  if helper in CORE_HELPERS]
    full_files = namespace['closure'](runtime, work, paths, full_roots,
                                      preloaded=full_loaded)
    core_files = namespace['closure'](runtime, work, paths, core_roots,
                                      preloaded=core_loaded)
    full_entries = namespace['identities'](full_files)
    core_entries = namespace['identities'](core_files)
    fresh_entries = fresh_fixture(runtime, work, paths, namespace, full_loaded)
    for name in REQUIRED:
        wanted = str(work / name)
        if wanted not in full_entries:
            raise ValueError('candidate source absent from graph: ' + wanted)
    candidate = ROOT / '.agent-files/task08-explicit-fix'
    changed_graph = ['src/holyhammer/' + name for name in REQUIRED]
    changed_graph += ['src/AI/machine_learning/' + name for name in
                      ('mlFeature.sml', 'mlFeature.sig',
                       'mlThmData.sml', 'mlThmData.sig')]
    verify_graph_sources(full_entries, runtime, candidate, changed_graph)
    helpers = {}
    for name in HELPERS:
        path = work / (name + '.exe')
        resolved = path.resolve(strict=True)
        if not resolved.is_relative_to(runtime) or not resolved.is_file():
            raise ValueError('helper outside runtime or nonregular: ' + str(path))
        item = namespace['identities']([path])[str(path)]
        with path.open('rb') as inp:
            magic = inp.read(4)
        if magic == b'\x7fELF':
            item['native_dependencies'] = native_libs(path, namespace['identities'])
        elif magic[:2] == b'#!':
            item['native_dependencies'] = {}
        else:
            raise ValueError('unknown helper executable: ' + str(path))
        helpers[str(path)] = item
    return {'full_heap_graph': full_entries, 'state0_graph': core_entries,
            'fresh_load_graph': fresh_entries, 'helpers': helpers}


def main():
    if len(sys.argv) != 5:
        raise SystemExit('usage: closure-check.py runtime output tool tool-sha')
    runtime, output, module_path = map(Path, sys.argv[1:4])
    module_path = module_path.resolve(strict=True)
    raw = module_path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != sys.argv[4]:
        raise SystemExit('closure tool drift')
    namespace = {'__name__': 'task07_loader_closure', '__file__': str(module_path)}
    exec(compile(raw, str(module_path), 'exec'), namespace)
    result = build_manifest(runtime, namespace)
    with output.open('x', encoding='utf-8') as stream:
        json.dump(result, stream, sort_keys=True, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
