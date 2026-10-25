#!/usr/bin/env python3
"""Read-only zero-launch preflight for NEW SOURCE epoch benchmark-005.

No matrix, timing comparison, subprocess or expensive semantic replay.
--output accepts only an exclusive NEW receipt pathname.
"""
import argparse
from datetime import datetime, timezone
from pathlib import Path
import shlex
import sys
from unittest import mock

import checker
import controller as c
import runtime as r
import screen
import semantics as s
import validator as v

HERE = Path(__file__).resolve().parent
BASE = screen.ROOT / '.agent-files/artifacts/task31/reference-refresh'
RUNTIME = BASE / 'engineering-003'
QUALIFICATION = BASE / 'semantics-native-011'
MATERIALS = BASE / 'controller-materials-006'
EPOCH = BASE / 'benchmark-005'
REVISION = '003065a55e249324f1242a52619dfbb8cf31ee66'
PYTHON = str(Path(sys.executable).resolve())


def preserve(root, status):
    # Hash original manifests, frozen files, raw receipts and analysis bytes.
    # Do NOT parse analysis or any ratios, normalize or rerun the old epoch.
    frozen = c.load(root / 'manifest.json')
    c.require(c.sha(root / 'manifest.json') ==
              c.load(root / 'frozen.json')['sha256'], 'old manifest drift')
    for name, digest in frozen['files'].items():
        c.require(c.sha(c.inside(root, name)) == digest,
                  'old frozen file drift: ' + name)
    complete = c.load(root / 'complete.json')
    c.require(complete['status'] == status, 'old epoch status drift')
    for name, digest in complete['hashes'].items():
        c.require(c.sha(c.inside(root, name)) == digest,
                  'old retained receipt drift: ' + name)
    return dict(status=status, manifest_sha256=c.sha(root / 'manifest.json'),
                complete_sha256=c.sha(root / 'complete.json'),
                all_frozen_and_completion_hashes_verified=True,
                ratios_inspected=False)


def inspect():
    with mock.patch.object(c.subprocess, 'Popen',
                           side_effect=AssertionError('launch forbidden')):
        material = screen.verify(MATERIALS)
        frozen = c.verify_frozen(EPOCH)
        r.verify(RUNTIME)
        screen.inventory_seal(RUNTIME, RUNTIME / 'handoff.json')
        seal_path = RUNTIME / 'qualification-seal-v2.json'
        screen.qualification_seal(RUNTIME, seal_path, QUALIFICATION,
                                  RUNTIME / 'qualified-fixture.json')
        prepared = s.verify_preparation(QUALIFICATION)
        controls = prepared['native']
        s.check_native_receipts(QUALIFICATION, Path(controls['oracle']),
                                Path(controls['candidate']), RUNTIME)
        c.require(screen.revision(RUNTIME) == REVISION and
                  frozen['manifest']['candidate_revision'] == REVISION,
                  'new source revision seal')
        c.require(frozen['policy'] == screen.POLICY and
                  frozen['manifest']['resources'] == screen.RESOURCES,
                  'unchanged budget/heap/resource rules')
        c.require(not list((EPOCH / 'rows').iterdir()) and
                  not (EPOCH / 'execution.json').exists() and
                  not (EPOCH / 'complete.json').exists() and
                  not list((EPOCH / 'work').rglob('launched')),
                  'matrix already started')
        source_audit = c.load(RUNTIME / 'source-path-audit-final.json')
        c.require(source_audit['commit'] == REVISION and
                  source_audit['no_old_candidate_source_escape'] and
                  source_audit['no_writable_hardlinks'], 'source/path audit')
        reuse = c.load(RUNTIME / 'native-driver-reuse.json')
        c.require(reuse['qualified'] and reuse['new_semantic_arms'] == 16 and
                  reuse['new_independent_comparisons'] == 128 and
                  reuse['new_image_code_only_guard_passed'] and
                  reuse['full_raw_validator_replayed'] and
                  not reuse['native_relaunched'], 'driver smoke reuse guard')
        for path, digest in reuse['identities'].items():
            c.require(c.sha(path) == digest, 'driver reuse evidence drift')
        for left, right, digest in reuse['equalities']:
            c.require(c.sha(left) == digest == c.sha(right),
                      'exact native driver/guard bytes changed')
        fixture = c.load(RUNTIME / 'qualified-fixture.json')
        c.require(fixture['comparisons'] == 128 and
                  fixture['native_qualified'] is True and
                  c.sha(EPOCH / 'qualification/fixture.json') ==
                  c.sha(RUNTIME / 'qualified-fixture.json'),
                  'actual new independent semantic fixture')
        counts = c.load(RUNTIME / 'lifecycle-counters.json')
        c.require(counts['core_runtime_lifecycle_OK'] == 143 and
                  counts['actual_current_image_R4_OK'] == 22 and
                  counts['documented_workflow_OK'] == 60 and
                  counts['public_real_fixture_operations_OK'] == 24 and
                  counts['failed_assertions'] == 0, 'affected native coverage')
        wrapper = (HERE / 'screen.sh.in').read_text()
        prep = c.load(RUNTIME / 'preparation.json')
        for key, value in dict(EPOCH=shlex.quote(str(EPOCH)),
                RUNTIME=shlex.quote(str(RUNTIME)),
                QUALIFICATION=shlex.quote(str(QUALIFICATION)),
                ALIASES=' '.join(shlex.quote(x) for x in prep['aliases'])).items():
            wrapper = wrapper.replace('@' + key + '@', value)
        c.require(wrapper == (EPOCH / 'drivers/run.sh').read_text(),
                  'expanded wrapper drift')
        c.require(c.sha(EPOCH / 'drivers/candidate.sml') ==
                  c.sha(HERE / 'candidate.sml.in'), 'exact candidate driver')
        for name in ['candidate', 'reference']:
            c.require((EPOCH / 'drivers/.hol/objs' /
                       (name + '.uo')).read_text() ==
                      str(EPOCH / 'drivers' / (name + '.sml')) + '\n',
                      'driver object edge escape')
        expected_schedule = checker.schedule()
        slots, seen = [], set()
        rankings = v.qualified(fixture, frozen['manifest']['goals'])
        for i, slot in enumerate(frozen['manifest']['slots']):
            c.require(all(slot[k] == expected_schedule[i][k] for k in
                          ['role', 'method', 'state', 'rotation']),
                      'balanced fixed schedule drift')
            name = slot['slot_id']
            launch = frozen['launch'][name]
            role, state = slot['role'], slot['state']
            method = c.METHOD[slot['method']]
            c.require(launch['command']['argv'] == ['/bin/bash',
                      str(EPOCH / 'drivers/run.sh'), role] and
                      launch['command']['cwd'] == str(EPOCH),
                      'launch command drift')
            expected = dict(HHREF_EPOCH=EPOCH.name, HHREF_ROW=name,
                HHREF_METHOD=method, HHREF_STATE=state,
                HHREF_ROTATION=str(slot['rotation']),
                HHREF_CHECKPOINT=str(EPOCH / 'inputs' / (state + '.delta')),
                HHREF_PATHS=str(EPOCH / 'inputs/paths.txt'),
                HHREF_THEORIES=str(EPOCH / 'inputs/theories.txt'),
                HHREF_GOALS=str(EPOCH / 'inputs/goals.tsv'),
                HHREF_MODULE_PATH=str(RUNTIME / 'work/reference-graph'),
                HHREF_AUDIT=str(EPOCH / 'work' / name / 'corpus.jsonl'))
            c.require(all(launch['command']['env'].get(k) == value
                          for k, value in expected.items()), 'launch env drift')
            c.require(launch['validator']['argv'] == [PYTHON, '-E', '-s', '-B',
                      str(EPOCH / 'implementation/validator.py'), str(EPOCH)],
                      'independent validator drift')
            if launch['oracle'] not in seen:
                oracle = c.oracle_check(EPOCH, launch['oracle'],
                            frozen['manifest']['goals'], frozen['files'])
                learned = role == 'candidate' and method in ('nb', 'mesh')
                c.require(oracle['rankings'] == {g: rankings[state, method, g]
                          for g in frozen['manifest']['goals']} and
                          oracle['learned_snapshot'] ==
                          (fixture['snapshots'][state] if learned else None) and
                          oracle['nb_captures'] == int(learned),
                          'independent per-arm ranking/state oracle drift')
                seen.add(launch['oracle'])
            slots.append(dict(slot=slot, launch=launch))
        c.require(len(slots) == 57 and len(seen) == 17, 'physical slots')
        c.require((EPOCH / 'inputs/paths.txt').read_text() ==
                  str(EPOCH / 'payload/theories') + '\n', 'theory path escape')
        # Same fixed outcome-independent output formula as previous preflight.
        output_budget = (6 * sum(len(c.encode(dict(snapshot=value)))
                         for value in fixture['snapshots'].values()) +
            4 * 161 * sum(len(c.encode(value)) for value in rankings.values()) +
            9 * (Path(controls['oracle']) / 'corpus.jsonl').stat().st_size +
            screen.GIB)
        archive_budget = screen.GIB
        resources = c.preflight(EPOCH, screen.POLICY)
        projected = resources['free_disk_bytes'] - output_budget - archive_budget
        c.require(projected >= screen.POLICY['min_free_disk_bytes'],
                  'projected output PLUS archive headroom below fixed floor')
        return dict(schema='TASK18-new-source-launch-ready-v1',
            checked_utc=datetime.now(timezone.utc).isoformat(),
            source_revision=REVISION, launch_ready=True,
            native_launch_authorized=False, native_launched=False,
            benchmark_starts=0, physical_slots=57,
            new_source_epoch=True, unchanged_replacement=False,
            no_ratios_inspected=True, materials=str(MATERIALS), epoch=str(EPOCH),
            material_verification=material,
            manifest_sha256=c.sha(EPOCH / 'manifest.json'),
            config_sha256=c.sha(EPOCH / 'config.json'),
            qualification_seal_sha256=c.sha(seal_path),
            source_audit_sha256=c.sha(RUNTIME / 'source-path-audit-final.json'),
            native_driver_reuse_sha256=c.sha(RUNTIME / 'native-driver-reuse.json'),
            lifecycle_counters=counts,
            tool_sha256={n: c.sha(HERE / n) for n in c.TOOLS},
            resources=resources, policy=screen.POLICY,
            projected_output_bytes=output_budget,
            estimated_additional_archive_bytes=archive_budget,
            projected_free_after_outputs_and_archive=projected,
            archive_estimate_not_worst_case_bound=True,
            cost_estimate_seconds=3651, budget_seconds=4200,
            prior_complete_wall_seconds=2611.458941106,
            preserved_epochs={
                'benchmark-003': preserve(BASE / 'benchmark-003', 'INVALID'),
                'benchmark-004': preserve(BASE / 'benchmark-004', 'FAIL')},
            slots=slots,
            commands=dict(
                preflight=[PYTHON, '-B', str(Path(__file__))],
                run=[PYTHON, '-B', str(EPOCH / 'tools/controller.py'),
                     'run', str(EPOCH)],
                verify=[PYTHON, '-B', str(EPOCH / 'tools/controller.py'),
                        'verify', str(EPOCH)],
                normalize=[PYTHON, '-B', str(EPOCH / 'tools/controller.py'),
                           'normalize', str(EPOCH), '--output', 'normalized.json'],
                checker=[PYTHON, '-B', str(EPOCH / 'tools/checker.py'),
                         str(EPOCH / 'checker-manifest.json'),
                         str(EPOCH / 'normalized.json')]))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    value = inspect()
    if args.output:
        c.put(screen.under_agent(args.output), value)
    print(c.encode({k: value[k] for k in ['schema', 'launch_ready',
        'benchmark_starts', 'source_revision', 'physical_slots',
        'projected_free_after_outputs_and_archive', 'epoch']}).decode().strip())
