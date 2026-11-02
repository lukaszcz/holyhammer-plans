#!/usr/bin/env python3
"""User-authorized TASK24 retest with unchanged clocks and numerical checker."""
import argparse
import json
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
AGENT = HERE.parents[3]
DRIVER = HERE.parent / 'storage-v2/driver'
sys.path.insert(0, str(DRIVER))
import controller as c
import resources
import admission
import native_root


class ReferenceStopped(ValueError):
    pass


def observe_identity(root):
    # Verification is not admission. Defer transient headroom checks until the
    # pending-row gate, after the original controller creates execution.json.
    observation = resources.observe(root)
    c.require(resources.identity(observation) ==
              c.load(root / 'controls/resource-identity.json'),
              'effective resource identity drift')
    return observation


def verify():
    for name, identity in c.load(HERE / 'workflow-seal.json').items():
        c.require(c.sha(c.inside(HERE, name)) == identity,
                  'retest workflow drift: ' + name)
    c.require(c.sha(HERE / 'freeze.json') ==
              c.load(HERE / 'freeze-seal.json')['sha256'], 'retest seal drift')
    freeze = c.load(HERE / 'freeze.json')
    epoch = AGENT / freeze['epoch']
    c.require(c.sha(epoch / 'manifest.json') == freeze['manifest_sha256'],
              'retest manifest drift')
    frozen = c.verify_frozen(epoch)
    for name in ('admission.py', 'run.py', 'resume.py', 'native_root.py'):
        c.require(c.sha(HERE / name) ==
                  frozen['files']['controls/retest-' + name],
                  'unfrozen outer coordinator: ' + name)
    qualification = c.load(HERE / 'qualification-result.json')
    c.require(qualification['status'] == 'PASS' and
              qualification['cases'] == qualification['semantic_verified'] ==
              qualification['filesystem_verified'] == 15 and
              qualification['timing_credit'] == 0,
              'complete native filesystem qualification required')
    c.require(c.sha(epoch / 'controls/native-root-layout.json') ==
              c.load(HERE / 'qualification-plan.json')[
                  'native_root_layout_sha256'], 'qualified native layout drift')
    native_root.verify(epoch,
                       c.load(epoch / 'controls/native-root-layout.json'))
    old_path = AGENT / 'tasks/evidence/TASK_23/certification.json'
    c.require(c.sha(old_path) == freeze['original_compact_sha256'],
              'original prerequisite drift')
    old = c.load(old_path)
    for item in old['evidence'] + [old['executable_manifest'],
            old['executable_seal'], old['targeted'],
            old['identity_archives']['runtime_closure']]:
        c.require(c.sha(AGENT / item['path']) == item['sha256'],
                  'prerequisite drift: ' + item['path'])
    c.require(frozen['manifest']['candidate_revision'] == freeze['source'] and
              frozen['manifest']['reference_revision'] == freeze['reference'],
              'wrong product')
    observation = observe_identity(epoch)
    if not any((epoch / 'rows').iterdir()):
        c.require(observation['free_disk_bytes'] >= freeze['required_free_bytes'],
                  'insufficient whole compressed-schedule capacity')
    return epoch, frozen, observation


def collect_reference_rows(root, frozen):
    rows = []
    for slot in frozen['manifest']['slots']:
        if slot['role'] != 'reference' or not c.row_paths(
                root, slot['slot_id'] + '.done').exists():
            continue
        raw = c.read_row(root, slot['slot_id'], frozen)
        if raw['status'] == 'complete':
            rows.append(c.normalized(root, frozen, raw))
    # This cache is ONLY for early guards. The unchanged full collector still
    # retains every failed row and can never turn a failed process into a pass.
    return rows


def publish_guard(root, references, block):
    result = admission.guards(references)
    path = root / ('reference-guard-%d.json' % block)
    if path.exists():
        c.require(c.load(path) == result, 'reference guard receipt drift')
    else:
        c.put(path, result)
    if not result['pass_all']:
        stop = root / 'reference-stop.json'
        value = dict(slot_id=references[-1]['slot_id'], guards=result,
            reason='No failed/slow reference is discarded; stop '
                   'before remaining expensive comparisons.')
        if stop.exists():
            c.require(c.load(stop) == value, 'reference stop receipt drift')
        else:
            c.put(stop, value)
    return result


def coordinated(root, frozen):
    policy = c.load(root / 'controls/admission-policy.json')
    original = c.run_slot
    references = collect_reference_rows(root, frozen)
    stop = root / 'reference-stop.json'
    c.require((not stop.exists() and not
               (root / 'coordinator-stop.json').exists()) or
              (root / 'complete.json').exists(),
              'reference retest already stopped; no retry')
    # Recover a crash after the last reference .done but before its guard was
    # published. Reconcile EVERY completed prefix, including the stricter
    # first-block readiness guard, before a pending candidate can launch.
    for block in range(3):
        if sum(r['block'] == block for r in references) != 8:
            break
        prefix = [r for r in references if r['block'] <= block]
        result = publish_guard(root, prefix, block)
        if not result['pass_all'] and not (root / 'complete.json').exists():
            raise ReferenceStopped('recovered reference validity guard failed')

    def record(value):
        with (root / 'admission.jsonl').open('ab') as stream:
            c.append(stream, value)

    def run_slot(epoch, config, slot, deadline_ns=None):
        if stop.exists():
            raise ReferenceStopped('early reference validity guard failed')
        admission.wait(epoch, slot['slot_id'], policy, deadline_ns, record)
        layout = c.load(epoch / 'controls/native-root-layout.json')
        native_root.verify(epoch, layout)
        raw = original(epoch, config, slot, deadline_ns)
        native_root.verify(epoch, layout)
        if raw['status'] == 'complete' and slot['role'] == 'reference':
            references.append(c.normalized(epoch, config, raw))
            block = slot['block']
            if sum(r['block'] == block for r in references) == 8:
                publish_guard(root, references, block)
        return raw

    c.run_slot = run_slot
    try:
        result = c.run(root)
    finally:
        c.run_slot = original
    if (root / 'admission.jsonl').exists():
        receipt = root / 'admission-seal.json'
        value = dict(sha256=c.sha(root / 'admission.jsonl'))
        if receipt.exists():
            c.require(c.load(receipt) == value, 'admission transcript drift')
        else:
            c.put(receipt, value)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['verify', 'run'])
    args = parser.parse_args()
    root = None
    try:
        root, frozen, observation = verify()
        if args.action == 'verify':
            print(json.dumps(dict(status='PREFLIGHT_VERIFIED',
                native_launched=False, epoch=str(root),
                admission_deferred_until_pending_row=True,
                resources=observation), sort_keys=True))
            return 0
        result = coordinated(root, frozen)
        print(json.dumps(result['report'], sort_keys=True))
        return {'PASS': 0, 'FAIL': 1, 'INVALID': 2}[result['report']['status']]
    except admission.Paused as error:
        print(json.dumps(dict(status='PAUSED_BEFORE_PENDING_ROW',
            reason=str(error), observations_replaced=0,
            next_step='Resume same command within original epoch deadline '
                      'after observable conditions recover.'), sort_keys=True))
        return 3
    except (OSError, EOFError, ValueError, KeyError, TypeError,
            ArithmeticError) as error:
        if root is not None and (root / 'execution.json').exists() and not (
                root / 'complete.json').exists():
            stop = root / 'coordinator-stop.json'
            if not stop.exists():
                try:
                    c.put(stop, dict(status='INVALID', error=str(error)))
                except OSError:
                    pass  # Preserve the original failure even if storage dies.
        print(json.dumps(dict(status='INVALID', error=str(error))))
        return 2


if __name__ == '__main__':
    sys.exit(main())
