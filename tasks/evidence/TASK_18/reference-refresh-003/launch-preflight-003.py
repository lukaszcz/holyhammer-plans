#!/usr/bin/env python3
"""Read back the prepared benchmark-003 without launching any child.

python3 -B launch-preflight-003.py [--output NEW_REPORT.json]
No expensive semantic algorithm replay: materialize already checked the full
independent oracle and all public arms. Recheck their sealed dependencies and
receipts, every frozen asset/command/oracle, resource headroom and zero starts.
"""
import argparse
from datetime import datetime, timezone
from pathlib import Path
import shlex
import sys
from unittest import mock

import controller as c
import screen
import semantics as s
import validator as v

HERE = Path(__file__).resolve().parent
BASE = screen.ROOT / '.agent-files/artifacts/task31/reference-refresh'
MATERIALS = BASE / 'controller-materials-004'
EPOCH = BASE / 'benchmark-003'
RUNTIME = BASE / 'engineering-002'
QUALIFICATION = BASE / 'semantics-native-010'
FIXTURE = RUNTIME / 'qualified-fixture.json'
SEAL = RUNTIME / 'qualification-seal-v2.json'
PYTHON = str(Path(sys.executable).resolve())


def inspect():
    # This audit must never accidentally use a runner, validator or native tool.
    with mock.patch.object(c.subprocess, 'Popen',
                           side_effect=AssertionError('launch forbidden')):
        material_receipt = screen.verify(MATERIALS)
        frozen = c.verify_frozen(EPOCH)
        screen.qualification_seal(RUNTIME, SEAL, QUALIFICATION, FIXTURE)
        prepared = s.verify_preparation(QUALIFICATION)
        controls = prepared['native']
        s.check_native_receipts(QUALIFICATION, Path(controls['oracle']),
                                Path(controls['candidate']), RUNTIME)
        c.require(not list((EPOCH / 'rows').iterdir()) and
                  not (EPOCH / 'execution.json').exists() and
                  not (EPOCH / 'complete.json').exists() and
                  not list((EPOCH / 'work').rglob('launched')),
                  'benchmark already started')
        resources = c.preflight(EPOCH, frozen['policy'])
        c.require(frozen['policy'] == screen.POLICY and
                  frozen['manifest']['resources'] == screen.RESOURCES,
                  'resource policy drift')
        c.require(c.sha(EPOCH / 'config.json') ==
                  c.sha(MATERIALS / 'config.json'), 'prepared config drift')
        fixture = c.load(EPOCH / 'qualification/fixture.json')
        c.require(fixture['checker_sha256'] == c.sha(HERE / 'semantics.py') and
                  c.sha(FIXTURE) == c.sha(EPOCH / 'qualification/fixture.json'),
                  'qualified checker/fixture drift')
        goals = frozen['manifest']['goals']
        rankings = v.qualified(fixture, goals)
        # Fixed, outcome-independent successful-output estimate. Overcount
        # rankings (161 per goal instead of 20 plus one cold per process) and
        # add 1 GiB for envelopes/resources/analysis. Do not infer latency.
        output_budget = (
            6 * sum(len(c.encode(dict(snapshot=value)))
                    for value in fixture['snapshots'].values()) +
            4 * 161 * sum(len(c.encode(value)) for value in rankings.values()) +
            9 * (Path(controls['oracle']) / 'corpus.jsonl').stat().st_size +
            screen.GIB)
        c.require(resources['free_disk_bytes'] >=
                  frozen['policy']['min_free_disk_bytes'] + output_budget,
                  'insufficient projected retained-output headroom')
        dedup_receipt = HERE / 'retained-copy-dedup-003.json'
        c.require(dedup_receipt.is_file(), 'retained copy dedup receipt missing')
        c.require(c.sha(EPOCH / 'drivers/candidate.sml') ==
                  c.sha(HERE / 'candidate.sml.in') ==
                  c.sha(RUNTIME / 'driver/candidate.sml'),
                  'candidate driver substitution')
        wrapper = (HERE / 'screen.sh.in').read_text()
        prep = c.load(RUNTIME / 'preparation.json')
        for key, value in dict(EPOCH=shlex.quote(str(EPOCH)),
                RUNTIME=shlex.quote(str(RUNTIME)),
                QUALIFICATION=shlex.quote(str(QUALIFICATION)),
                ALIASES=' '.join(shlex.quote(a) for a in prep['aliases'])).items():
            wrapper = wrapper.replace('@' + key + '@', value)
        c.require(wrapper == (EPOCH / 'drivers/run.sh').read_text(),
                  'wrapper expansion drift')
        for name in ('candidate', 'reference'):
            driver = (EPOCH / 'drivers' / (name + '.sml')).read_text()
            c.require(driver.index('open boolTheory;') <
                      driver.index('val setup_seconds'), 'default bool aliases')
            c.require((EPOCH / 'drivers/.hol/objs' / (name + '.ui')).read_bytes()
                      == b'', 'driver interface substitution')
            c.require((EPOCH / 'drivers/.hol/objs' / (name + '.uo')).read_text()
                      == str(EPOCH / 'drivers' / (name + '.sml')) + '\n',
                      'driver load command drift')
        reference = (EPOCH / 'drivers/reference.sml').read_text()
        original = (EPOCH / 'qualification/Reference.original.sml').read_text()
        helper = original.split('fun process_io ()')[0]
        helper += 'fun dump path goals' + original.split(
            'fun dump path goals', 1)[1].split('fun run () = let', 1)[0] + 'end\n'
        helper = helper.replace('print ("HHREF "', 'print ("REFRESH "')
        c.require(reference == (HERE / 'reference.sml.in').read_text().replace(
            '@REFERENCE_STRUCTURE@', helper), 'reference driver drift')
        for text in ('candidate-clock.state', 'work/candidate/bin/hol.state',
                     '--minheap=4096 --maxheap=4096 --gcthreads=1',
                     '--bind "$S" "$S"', '--ro-bind / /'):
            c.require(text in wrapper, 'wrapper policy: ' + text)
        c.require(not any('@' + key + '@' in wrapper for key in
                          ('EPOCH', 'RUNTIME', 'QUALIFICATION', 'ALIASES')) and
                  '--bind "$E" "$E"' not in wrapper,
                  'unexpanded or writable epoch wrapper')
        slots, seen = [], set()
        for slot in frozen['manifest']['slots']:
            name = slot['slot_id']
            launch = frozen['launch'][name]
            role, method, state = slot['role'], c.METHOD[slot['method']], slot['state']
            command, validator = launch['command'], launch['validator']
            c.require(command['argv'] == ['/bin/bash',
                      str(EPOCH / 'drivers/run.sh'), role] and
                      command['cwd'] == str(EPOCH), 'row command drift')
            expected = dict(HHREF_EPOCH=EPOCH.name, HHREF_ROW=name,
                HHREF_METHOD=method, HHREF_STATE=state,
                HHREF_ROTATION=str(slot['rotation']),
                HHREF_CHECKPOINT=str(EPOCH / 'inputs' / (state + '.delta')),
                HHREF_PATHS=str(EPOCH / 'inputs/paths.txt'),
                HHREF_THEORIES=str(EPOCH / 'inputs/theories.txt'),
                HHREF_GOALS=str(EPOCH / 'inputs/goals.tsv'),
                HHREF_MODULE_PATH=str(RUNTIME / 'work/reference-graph'),
                HHREF_AUDIT=str(EPOCH / 'work' / name / 'corpus.jsonl'))
            c.require(all(command['env'].get(k) == value
                          for k, value in expected.items()), 'row env drift')
            c.require(validator['argv'] == [PYTHON, '-E', '-s', '-B',
                      str(EPOCH / 'implementation/validator.py'), str(EPOCH)]
                      and validator['cwd'] == str(EPOCH), 'validator command')
            outputs = ['work/' + name + '/corpus.jsonl'] if role == 'reference' else []
            c.require(launch['outputs'] == outputs, 'reference export identity')
            c.require((EPOCH / 'inputs/paths.txt').read_text() ==
                      str(EPOCH / 'payload/theories') + '\n', 'theory path drift')
            if launch['oracle'] not in seen:
                oracle = c.oracle_check(EPOCH, launch['oracle'], goals,
                                        frozen['files'])
                learned = role == 'candidate' and method in ('nb', 'mesh')
                c.require(oracle['rankings'] == {
                    g: rankings[state, method, g] for g in goals} and
                    oracle['learned_snapshot'] == (
                        fixture['snapshots'][state] if learned else None) and
                    oracle['nb_captures'] == int(learned), 'public oracle drift')
                seen.add(launch['oracle'])
            slots.append(dict(slot_id=name, role=role, method=method, state=state,
                rotation=slot['rotation'], command=command, validator=validator,
                outputs=outputs, oracle=launch['oracle'],
                oracle_sha256=frozen['files'][launch['oracle']],
                identities=slot['identities']))
        c.require(len(slots) == 57 and len(seen) == 17,
                  'physical process/arm coverage')
        c.require(sum(x['role'] == 'reference' for x in slots) == 9,
                  'reference block coverage')
        c.require(all(rankings[state, 'mepo', 'bool/BOOL_CASES_AX'] == []
                      for state in s.STATES), 'exact empty MePo fixture')
        controller = (EPOCH / 'tools/controller.py').read_text()
        for text in (
                "parent = ns_seconds(first_ns - receipt['started_ns']) + bootstrap",
                'setup + bootstrap + hook + post)'):
            c.require(text in controller, 'clock formula drift')
        preflight = c.load(MATERIALS / 'preflight.json')
        c.require(preflight['native_launched'] is False and
                  preflight['semantics_valid'] is True and
                  preflight['runtime_qualified'] is True,
                  'materialization acceptance missing')
        return dict(schema='TASK18-launch-ready-v1',
            checked_utc=datetime.now(timezone.utc).isoformat(),
            launch_ready=True, native_launched=False,
            native_launch_authorized=False, matrix_acceptance_complete=False,
            materials=str(MATERIALS), epoch=str(EPOCH),
            material_receipt=material_receipt,
            config_sha256=c.sha(MATERIALS / 'config.json'),
            prepared_manifest_sha256=c.sha(EPOCH / 'manifest.json'),
            preflight_sha256=c.sha(MATERIALS / 'preflight.json'),
            qualification_seal_sha256=c.sha(SEAL), fixture_sha256=c.sha(FIXTURE),
            checker_sha256=fixture['checker_sha256'],
            tool_sha256={n: c.sha(HERE / n) for n in c.TOOLS},
            readback_tool_sha256=c.sha(Path(__file__)),
            resources=screen.RESOURCES, policy=screen.POLICY,
            resource_readback=resources,
            projected_output_budget_bytes=output_budget,
            projected_free_after_outputs=(resources['free_disk_bytes'] -
                                          output_budget),
            retained_copy_dedup_sha256=c.sha(dedup_receipt),
            qualified_controller_sha256=c.sha(
                EPOCH / 'qualification/controller.qualified.py'),
            physical_slots=57,
            candidate_processes=48, reference_processes=9,
            qualified_comparisons=128, benchmark_starts=0,
            clock_contract=dict(
                parent='launch-to-flushed-public-first + saved bootstrap',
                postload='launch-to-entry + setup + bootstrap + hook + post',
                warm='each of 20x8 individual calls; no batch division',
                restore='one public file restore inside post, not charged twice'),
            commands=dict(
                materialize=[PYTHON, '-B', str(HERE / 'screen.py'), 'materialize',
                    '--runtime', str(RUNTIME), '--runtime-seal',
                    str(RUNTIME / 'handoff.json'), '--qualification',
                    str(QUALIFICATION), '--fixture', str(FIXTURE),
                    '--qualification-seal', str(SEAL), '--out', str(MATERIALS),
                    '--epoch', str(EPOCH)],
                material_readback=[PYTHON, '-B', str(HERE / 'screen.py'),
                    'verify', '--materials', str(MATERIALS)],
                prepare=preflight['commands']['prepare'],
                prepared_readback=[PYTHON, '-B', str(Path(__file__))],
                run=[PYTHON, '-B', str(HERE / 'controller.py'), 'run', str(EPOCH)],
                verify_results=[PYTHON, '-B', str(HERE / 'controller.py'),
                    'verify', str(EPOCH)],
                normalize=[PYTHON, '-B', str(HERE / 'controller.py'), 'normalize',
                    str(EPOCH), '--output', 'normalized.json'],
                checker=[PYTHON, '-B', str(HERE / 'checker.py'),
                    str(EPOCH / 'checker-manifest.json'),
                    str(EPOCH / 'normalized.json')]),
            remaining_gaps=[
                'Separate authorization to launch the native matrix.',
                'Actual 57 native rows, independent validations and latency/resource acceptance.',
                'Disk/memory are dynamic; controller rechecks before every child.'],
            no_remaining_configuration_gaps=True,
            historical_attempts=dict(
                original_failure_log=str(HERE / 'screen-materialize-002.log'),
                original_failure_sha256=c.sha(HERE / 'screen-materialize-002.log'),
                retained_partial_materials=str(BASE / 'controller-materials-002'),
                superseded_materials=str(BASE / 'controller-materials-003'),
                retained_failed_prepare=str(BASE / 'benchmark-002')),
            slots=slots)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    result = inspect()
    if args.output:
        c.put(screen.under_agent(args.output), result)
    print(c.encode({k: result[k] for k in ('schema', 'launch_ready',
        'native_launched', 'physical_slots', 'benchmark_starts',
        'materials', 'epoch', 'remaining_gaps')}).decode().strip())


if __name__ == '__main__':
    main()
