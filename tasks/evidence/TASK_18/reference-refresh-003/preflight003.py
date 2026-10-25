#!/usr/bin/env python3
"""New-source qualification only; never launch a benchmark matrix."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess

import controller as c
import runtime as r
import screen
import semantics as s

HERE = Path(__file__).resolve().parent
BASE = r.BASE
EPOCH = BASE / 'engineering-003'
PREP = BASE / 'semantics-native-011'
REVISION = '003065a55e249324f1242a52619dfbb8cf31ee66'
OLD = BASE / 'engineering-002'
FIX = BASE / 'warm-allocation-fix-001'


def source_check():
    source = c.load(EPOCH / 'candidate-source.json')
    c.require(source['commit'] == REVISION, 'audited source revision')
    w = EPOCH / 'work/candidate'
    checked, manifests, roots = {}, {}, set()
    for name, row in source['files'].items():
        if name.startswith('.agent-files/'):
            continue
        path = w / name
        data = (str(path.readlink()).encode() if path.is_symlink()
                else path.read_bytes())
        if name == r.SOURCE:
            data = r.inverse(data)
        c.require(hashlib.sha256(data).hexdigest() == row['sha256'],
                  'audited source drift: ' + name)
        if not path.is_symlink():
            c.require(path.stat().st_nlink == 1, 'writable source hardlinked')
        checked[name] = row['sha256']
    for path in sorted(w.rglob('*')):
        if path.is_file() and not path.is_symlink() and path.suffix in (
                '.uo', '.ui'):
            for line in path.read_text().splitlines():
                if line.startswith('/') and not line.startswith(str(w) + '/'):
                    match = re.match(r'/tmp/holyhammer-([^/]+)/(.*)', line)
                    c.require(match is not None and
                              match[1] in r.ALIASES,
                              'unmapped external object edge: ' + line)
                    roots.add(match[1])
            manifests[str(path.relative_to(w))] = c.sha(path)
    return dict(commit=source['commit'], checked_sources=checked,
                object_manifests=manifests, mapped_aliases=sorted(roots),
                inverse_clock_checked=True, no_writable_hardlinks=True,
                no_old_candidate_source_escape=True)


def resources():
    free = c.preflight(EPOCH, screen.POLICY)
    # Fixed reservations, chosen before any new runtime/semantic observation.
    reserves = dict(additional_runtime_and_semantics=2 * screen.GIB,
                    new_materials=screen.GIB,
                    matrix_outputs=4620054625,
                    future_archive=screen.GIB)
    projected = free['free_disk_bytes'] - sum(reserves.values())
    c.require(projected >= screen.POLICY['min_free_disk_bytes'],
              'projected resource/archival headroom')
    c.put(EPOCH / 'resource-plan.json', dict(
        resources=free, reservations_bytes=reserves,
        projected_free_bytes=projected,
        archive_note='1 GiB extra reserve; all original raw bytes retained. '
                     'No compression while native processes are active.',
        budget_seconds=4200, previous_complete_seconds=2611.458941106,
        cost_estimate_seconds=3651, matrix_launched=False))
    c.put(EPOCH / 'source-path-audit-prebuild.json', source_check())


def extra():
    """Affected R4 on code image and literal documented normal-heap workflow."""
    w = EPOCH / 'work/candidate'
    clock = EPOCH / 'runtime/candidate-clock.state'
    code = [w / 'bin/hol', 'run', '--holstate=' + str(clock),
            '--minheap=4096', '--maxheap=4096', '--gcthreads=1', 'selftest']
    work = EPOCH / 'work/r4-current'
    work.mkdir()
    for case in ['absent', 'existing']:
        path = work / (case + '.delta')
        if case == 'existing':
            path.write_bytes(b'R4 original existing file: must not mutate\n')
        r.run(EPOCH, 'r4-volatile-provenance-' + case, code,
              w / 'src/holyhammer/lifecycle',
              {'HH18_MODE': 'volatile-provenance', 'HH18_PATH': str(path)})
    workflow = EPOCH / 'work/documented-workflow'
    workflow.mkdir()
    (workflow / 'work').mkdir()
    # The README's normal heap/bootstrap route, not piped interactive SML.
    r.run(EPOCH, 'documented-workflow-holmake',
          [w / 'bin/Holmake', '--maxheap=2048', '-j1'],
          w / 'src/holyhammer/lifecycle')
    for i, mode in enumerate(['save', 'load', 'reset-unsaved', 'load',
                              'reset-save', 'empty-load']):
        r.run(EPOCH, 'documented-workflow-%02d-%s' % (i, mode),
              [w / 'bin/hol', '--gcthreads=1', '--maxheap=4096',
               'run', 'selftest'], w / 'src/holyhammer/lifecycle',
              {'HH18_MODE': mode,
               'HH18_PATH': str(workflow / 'checkpoint.delta'),
               'HH18_WORK': str(workflow / 'work')})
    c.put(EPOCH / 'documented-workflow.json', dict(
        documentation_sha256=c.sha(w / 'src/holyhammer/README-persistence.md'),
        source_revision=REVISION, normal_heap=True, fresh_processes=6,
        source_compiled_from_new_candidate=True, piped_sml=False,
        r4_code_image=str(clock), r4_code_image_sha256=c.sha(clock),
        paths=['absent', 'existing'], matrix_launched=False))


def audit():
    r.audit(EPOCH)
    c.put(EPOCH / 'source-path-audit-final.json', source_check())


def seal():
    r.verify(EPOCH)
    manifest = s.verify_preparation(PREP)
    controls = manifest['native']
    s.check_native_receipts(PREP, Path(controls['oracle']),
                            Path(controls['candidate']), EPOCH)
    fixture = EPOCH / 'qualified-fixture.json'
    value = c.load(fixture)
    c.require(value['native_qualified'] and value['comparisons'] == 128,
              'full independent all16 fixture')
    c.require(value['checker_sha256'] == c.sha(HERE / 'semantics.py'),
              'unchanged semantic checker')
    source_check()
    main = c.load(FIX / 'readback.json')
    c.require(main['main_exit'] == 0 and main['main_OK'] == 13716,
              'retained main semantic evidence')
    for name, row in main['actual_loader_sources'].items():
        path = EPOCH / 'work/candidate/src/holyhammer' / (name + '.sml')
        c.require(c.sha(path) == row['source_sha256'],
                  'main consumed source differs: ' + name)
    c.put(EPOCH / 'main-semantics-reuse.json', dict(
        original=str(FIX), readback_sha256=c.sha(FIX / 'readback.json'),
        main_OK=13716, native_relaunched=False,
        actual_loader_sources=main['actual_loader_sources'],
        fixed_public_source_limitation_preserved=True))
    counts = {}
    for path in sorted((EPOCH / 'qualification').glob('*/output.log')):
        text = re.sub(r'\x1b\[[0-9;]*m', '', path.read_text())
        counts[path.parent.name] = len(re.findall(r'\bOK\b', text))
        c.require(not re.search(r'\bFAIL\b', text),
                  'native assertion failure: ' + path.parent.name)
    core = ['runtime-selftest', 'neutral-clock-v3', 'hook-reader-boundary',
            'reference-ordinary-closure']
    core += [name for name in counts if name.startswith('lifecycle-')]
    c.require(sum(counts[name] for name in core) == 143,
              'new code-only/runtime/lifecycle coverage')
    c.require(counts['r4-volatile-provenance-absent'] == 11 and
              counts['r4-volatile-provenance-existing'] == 11,
              'new current-image R4 provenance controls')
    c.require(sum(n for name, n in counts.items() if name.startswith(
        'documented-workflow-')) == 60, 'literal final workflow coverage')
    c.require(all(counts['public-operations-' + state] == 6
                  for state in s.STATES), 'bounded real public operations')
    c.put(EPOCH / 'lifecycle-counters.json', dict(
        per_process_OK=counts, core_runtime_lifecycle_OK=143,
        actual_current_image_R4_OK=22, documented_workflow_OK=60,
        public_real_fixture_operations_OK=24, failed_assertions=0))
    retained = EPOCH / 'retained-sources-v2'
    retained.mkdir()
    # New qualification used the current driver/controller exactly. The
    # supersession slots can therefore retain those bytes without inversion.
    tools = sorted(p for p in HERE.iterdir() if p.is_file() and
                   p.suffix in ('.py', '.sml', '.in'))
    for path in tools:
        shutil.copyfile(path, retained / path.name)
    evidence = {str(path): c.sha(path) for path in tools}
    evidence[str(PREP / 'manifest.json')] = c.sha(PREP / 'manifest.json')
    for root, names in [(FIX, ['REPORT.md', 'readback.json', 'seal.json']),
                        (BASE / 'namespace-fix-001',
                         ['REPORT.md', 'readback.json', 'seal.json'])]:
        for name in names:
            evidence[str(root / name)] = c.sha(root / name)
    # Reuse full main semantic run by actual consumed-source identities.
    for path in sorted((FIX / 'logs/main-semantic').iterdir()):
        if path.is_file():
            evidence[str(path)] = c.sha(path)
    c.put(EPOCH / 'qualification-seal-v2.json', dict(
        schema='TASK18-fixed-qualification-v1', candidate_commit=REVISION,
        native_qualified=True, comparisons=128, public_processes=16,
        timed_matrix_launched=False, fixture_sha256=c.sha(fixture),
        files=r.inventory(EPOCH), external_evidence=evidence,
        independent_oracle=controls['oracle_reuse'],
        main_semantics_reused=str(FIX / 'REPORT.md'),
        current_runtime_r4_regenerated=True,
        documented_user_workflow_regenerated=True))


def materialize():
    screen.materialize(EPOCH, EPOCH / 'handoff.json', PREP,
        EPOCH / 'qualified-fixture.json', BASE / 'controller-materials-006',
        BASE / 'benchmark-005', EPOCH / 'qualification-seal-v2.json',
        reuse_assets=BASE / 'controller-materials-005',
        candidate_revision=REVISION)
    c.prepare(BASE / 'controller-materials-006/config.json',
              BASE / 'benchmark-005')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('phase', choices=['resources', 'extra', 'audit',
                                         'seal', 'materialize'])
    globals()[parser.parse_args().phase]()
