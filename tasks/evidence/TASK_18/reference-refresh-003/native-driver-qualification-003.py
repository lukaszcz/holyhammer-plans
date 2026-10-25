#!/usr/bin/env python3
"""Three serial exact-wrapper qualifications, NEVER controller.run or ratios.

Exclusive new attempt root. A failed row is retained and stops this attempt.
A new attempt/root is required after any further harness correction.
"""
import argparse
from pathlib import Path
import sys
import time

import controller as c
import screen

HERE = Path(__file__).resolve().parent
BASE = screen.ROOT / '.agent-files/artifacts/task31/reference-refresh'
ATTEMPT = BASE / 'native-driver-qualification-003'
MATERIALS = ATTEMPT / 'materials'
EPOCH = ATTEMPT / 'epoch'
RUNTIME = BASE / 'engineering-002'
QUALIFICATION = BASE / 'semantics-native-010'
ARMS = [('reference', 'kNN', 'E'), ('candidate', 'kNN', 'E'),
        ('candidate', 'MeSh', 'M')]


def stage():
    ATTEMPT.mkdir(exist_ok=False)
    c.put(ATTEMPT / 'plan.json', dict(
        purpose='native exact-driver qualification, not a matrix epoch',
        timed_matrix_launched=False, trials=ARMS, rotation=0,
        warm_rounds=20, calls_per_round=8, resources=screen.RESOURCES,
        policy=screen.POLICY, hard_qualification_budget_seconds=2400,
        no_ratios=True, failed_attempt_requires_new_root=True,
        source_sha256=c.sha(Path(__file__))))
    screen.materialize(RUNTIME, RUNTIME / 'handoff.json', QUALIFICATION,
        RUNTIME / 'qualified-fixture.json', MATERIALS, EPOCH,
        RUNTIME / 'qualification-seal-v2.json',
        reuse_assets=BASE / 'controller-materials-004')
    c.prepare(MATERIALS / 'config.json', EPOCH)
    c.put(ATTEMPT / 'staged.json', dict(
        manifest_sha256=c.sha(EPOCH / 'manifest.json'),
        config_sha256=c.sha(MATERIALS / 'config.json'),
        timed_matrix_launched=False))
    print('qualification staged; no native launched', flush=True)


def run():
    c.require(not (ATTEMPT / 'started.json').exists(),
              'qualification already started; never retry')
    frozen = c.verify_frozen(EPOCH)
    screen.verify(MATERIALS)
    c.require(c.sha(HERE / 'candidate.sml.in') ==
              frozen['files']['drivers/candidate.sml'], 'driver drift')
    slots = [next(s for s in frozen['manifest']['slots']
                  if (s['role'], s['method'], s['state']) == arm and
                  s['rotation'] == 0) for arm in ARMS]
    start = time.monotonic_ns()
    c.put(ATTEMPT / 'started.json', dict(slots=slots, started_ns=start,
        timed_matrix_launched=False, no_ratios=True))
    receipts = {}
    for slot in slots:
        result = c.run_slot(EPOCH, frozen, slot, start + 2400 * 10**9)
        print(slot['slot_id'], slot['role'], slot['method'], slot['state'],
              result['status'], result.get('error', ''), flush=True)
        if result['status'] != 'complete':
            c.put(ATTEMPT / 'failed.json', dict(slot_id=slot['slot_id'],
                error=result.get('error'), timed_matrix_launched=False,
                matrix_replacement_consumed=False))
            return 2
        receipts[slot['slot_id']] = c.sha(
            EPOCH / 'rows' / (slot['slot_id'] + '.json'))
    c.verify_frozen(EPOCH)
    c.put(ATTEMPT / 'passed.json', dict(qualified=True,
        timed_matrix_launched=False, no_ratios_inspected=True,
        slots=receipts, warm_rounds=20, raw_validator_passed=True,
        controller_normalization_passed=True,
        manifest_sha256=c.sha(EPOCH / 'manifest.json'),
        config_sha256=c.sha(MATERIALS / 'config.json'),
        drivers={n: frozen['files'][n] for n in
                 ('drivers/candidate.sml', 'drivers/reference.sml',
                  'drivers/run.sh')}, resources=screen.RESOURCES,
        policy=screen.POLICY, finished_ns=time.monotonic_ns()))
    return 0


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['stage', 'run'])
    args = parser.parse_args()
    sys.exit(stage() if args.action == 'stage' else run())
