#!/usr/bin/env python3
"""Read back the prepared benchmark-004 without launching any child.

python3 -B launch-preflight-004.py [--output NEW_REPORT.json]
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
MATERIALS = BASE / 'controller-materials-005'
EPOCH = BASE / 'benchmark-004'
RUNTIME = BASE / 'engineering-002'
QUALIFICATION = BASE / 'semantics-native-010'
FIXTURE = RUNTIME / 'qualified-fixture.json'
SEAL = RUNTIME / 'qualification-seal-v2.json'
PYTHON = str(Path(sys.executable).resolve())


def check_driver_qualification(final):
    attempt = BASE / 'native-driver-qualification-004'
    root = attempt / 'epoch'
    passed = c.load(attempt / 'passed.json')
    c.require(passed['qualified'] is True and
              passed['timed_matrix_launched'] is False and
              passed['warm_rounds'] == 20 and
              passed['raw_validator_passed'] is True,
              'actual wrapper qualification absent')
    qualified = c.verify_frozen(root)
    c.require(c.sha(root / 'manifest.json') == passed['manifest_sha256'] and
              c.sha(root / 'config.json') == passed['config_sha256'] and
              passed['resources'] == screen.RESOURCES and
              passed['policy'] == screen.POLICY, 'qualification seal drift')
    expected = [('reference', 'kNN', 'E'), ('candidate', 'kNN', 'E'),
                ('candidate', 'MeSh', 'M')]
    actual = []
    for name, identity in passed['slots'].items():
        c.require(c.sha(root / 'rows' / (name + '.json')) == identity,
                  'qualification row drift')
        raw = c.read_row(root, name, qualified)
        row = c.normalized(root, qualified, raw)
        c.require(row['status'] == 'complete', 'invalid qualification')
        slot = next(s for s in qualified['manifest']['slots']
                    if s['slot_id'] == name)
        # Full independent raw validation again, NOT controller assertions.
        v.validate(root, qualified, slot, root / 'rows' / (name + '.log'),
                   raw['outputs'])
        c.require(slot['rotation'] == 0, 'qualification rotation')
        actual.append((slot['role'], slot['method'], slot['state']))
    c.require(actual == expected, 'qualification arm coverage/order')
    c.require(set(final['files']) == set(qualified['files']),
              'qualified/final asset inventory drift')
    relocatable = {'drivers/run.sh', 'inputs/paths.txt',
                  'drivers/.hol/objs/candidate.uo',
                  'drivers/.hol/objs/reference.uo'}
    metadata = {'config.json', 'checker-manifest.json'}
    for name, identity in final['files'].items():
        if name in metadata:
            continue
        if name in relocatable:
            c.require((root / name).read_text().replace(str(root), str(EPOCH))
                      == (EPOCH / name).read_text(),
                      'non-relocation wrapper/driver change: ' + name)
        else:
            c.require(identity == qualified['files'][name],
                      'final bytes differ from actual qualification: ' + name)
    # The wrapper and .uo paths change ONLY by epoch relocation; all actual
    # driver, validator, heap, corpus, fixture, checkpoint and tool bytes match.
    for name, launch in final['launch'].items():
        old = qualified['launch'][name]
        for key in ('command', 'validator'):
            def canonical(value, base):
                text = c.encode(value).decode().replace(str(base), '@EPOCH@')
                return text.replace('"HHREF_EPOCH":"' + base.name + '"',
                                    '"HHREF_EPOCH":"@NAME@"')
            c.require(canonical(launch[key], EPOCH) ==
                      canonical(old[key], root), 'qualified command drift')
    return dict(root=str(attempt), passed_sha256=c.sha(attempt / 'passed.json'),
        config_sha256=passed['config_sha256'], arms=actual, warm_rounds=20,
        exact_driver_and_validator=True, wrapper_only_root_relocated=True,
        raw_revalidated=True, timings_compared=False)


def check_original_invalid_epoch():
    root = BASE / 'benchmark-003'
    frozen = c.load(root / 'manifest.json')
    c.require(c.sha(root / 'manifest.json') ==
              c.load(root / 'frozen.json')['sha256'], 'original manifest drift')
    # Deliberately do not execute old tools, normalize or inspect analysis/ratios.
    for name, identity in frozen['files'].items():
        c.require(c.sha(c.inside(root, name)) == identity,
                  'original frozen bytes drift: ' + name)
    complete = c.load(root / 'complete.json')
    c.require(complete['status'] == 'INVALID', 'original invalidity receipt')
    for name, identity in complete['hashes'].items():
        c.require(c.sha(c.inside(root, name)) == identity,
                  'original raw/tool receipt drift: ' + name)
    for i in range(4):
        row = c.load(root / 'rows' / ('slot-%02d.json' % i))
        c.require(row['status'] == ('complete' if i < 3 else 'invalid'),
                  'original row result drift')
    return dict(root=str(root), frozen_assets_and_raw_hashes_unchanged=True,
                status='INVALID', ratios_inspected=False,
                reason='slot-03 Int.toString applied to IntInf capture_count')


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
        qualification_readback = check_driver_qualification(frozen)
        preserved = check_original_invalid_epoch()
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
        dedup_receipt = HERE / 'retained-copy-dedup-004.json'
        c.require(dedup_receipt.is_file(), 'retained copy dedup receipt missing')
        c.require(c.sha(EPOCH / 'drivers/candidate.sml') ==
                  c.sha(HERE / 'candidate.sml.in'),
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
            driver_qualification=qualification_readback,
            preserved_invalid_epoch=preserved,
            replacement_number=1, maximum_replacements=1,
            no_ratios_inspected=True,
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
                    '--epoch', str(EPOCH), '--reuse-assets',
                    str(BASE / 'native-driver-qualification-004/materials')],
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
        'driver_qualification', 'projected_free_after_outputs',
        'materials', 'epoch', 'remaining_gaps')}).decode().strip())


if __name__ == '__main__':
    main()
