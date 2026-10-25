#!/usr/bin/env python3
"""Reuse exact native driver smoke only with new image guard and all16 parity."""
from pathlib import Path
from unittest import mock

import controller as c
import runtime as r
import semantics as s
import validator as v
from preflight003 import EPOCH, OLD, BASE, PREP

with mock.patch.object(c.subprocess, 'Popen',
                       side_effect=AssertionError('native launch forbidden')):
    r.verify(EPOCH)
    fixture = c.load(EPOCH / 'qualified-fixture.json')
    c.require(fixture['native_qualified'] and fixture['comparisons'] == 128,
              'actual new all16 semantic parity')
    r.verify(OLD)
    identities, equalities = {}, []
    for name in ['CodeOnlyStart.sml', 'CodeOnlyEnd.sml', 'Holmakefile']:
        left = OLD / 'work/candidate/src/holyhammer/runtime' / name
        right = EPOCH / 'work/candidate/src/holyhammer/runtime' / name
        c.require(c.sha(left) == c.sha(right), 'code-only image guard changed')
        equalities.append([str(left), str(right), c.sha(left)])
    build = c.load(EPOCH / 'runtime/build.json')
    c.require(build['clock_sha256'] == c.sha(EPOCH /
              'runtime/candidate-clock.state'), 'actual guarded new image')
    for label in ['build-clock-r1', 'runtime-selftest', 'neutral-clock-v3']:
        receipt = EPOCH / 'qualification' / label
        end = c.load(receipt / 'exit.json')
        c.require(end['returncode'] == 0 and
                  end['output_sha256'] == c.sha(receipt / 'output.log'),
                  'new runtime image qualification')
        identities.update({str(p): c.sha(p) for p in receipt.iterdir()
                           if p.is_file()})
    attempt = BASE / 'native-driver-qualification-004'
    root = attempt / 'epoch'
    passed = c.load(attempt / 'passed.json')
    c.require(passed['qualified'] and passed['raw_validator_passed'] and
              passed['warm_rounds'] == 20, 'old native smoke')
    # Read old epoch with its OWN frozen tools, not this epoch's revised
    # source-pinning screen. Controller/validator equality is checked below.
    with mock.patch.object(c, 'HERE', root / 'tools'):
        frozen = c.verify_frozen(root)
    c.require(c.sha(root / 'manifest.json') == passed['manifest_sha256'] and
              c.sha(root / 'config.json') == passed['config_sha256'],
              'native smoke frozen closure')
    for name in ['candidate.sml.in', 'reference.sml.in', 'controller.py',
                 'checker.py', 'validator.py']:
        right = Path(__file__).parent / name
        left = root / ('drivers/candidate.sml' if name == 'candidate.sml.in'
                       else 'tools/' + name)
        c.require(c.sha(left) == c.sha(right), 'smoke tool changed: ' + name)
        equalities.append([str(left), str(right), c.sha(left)])
    # Generated reference driver derives unchanged from the same pinned helper.
    expected = [('reference', 'kNN', 'E'), ('candidate', 'kNN', 'E'),
                ('candidate', 'MeSh', 'M')]
    actual = []
    for name, identity in passed['slots'].items():
        c.require(c.sha(root / 'rows' / (name + '.json')) == identity,
                  'native smoke row drift')
        raw = c.read_row(root, name, frozen)
        normalized = c.normalized(root, frozen, raw)
        c.require(normalized['status'] == 'complete', 'native smoke validity')
        slot = next(x for x in frozen['manifest']['slots']
                    if x['slot_id'] == name)
        v.validate(root, frozen, slot, root / 'rows' / (name + '.log'),
                   raw['outputs'])
        actual.append((slot['role'], slot['method'], slot['state']))
        for path in (root / 'rows').glob(name + '.*'):
            identities[str(path)] = c.sha(path)
    c.require(actual == expected, 'native smoke arm order')
    identities.update({str(p): c.sha(p) for p in [attempt / 'passed.json',
                       root / 'manifest.json', root / 'config.json',
                       EPOCH / 'qualified-fixture.json',
                       PREP / 'manifest.json']})
    c.put(EPOCH / 'native-driver-reuse.json', dict(
        qualified=True, matrix_launched=False, native_relaunched=False,
        exact_driver_bytes=True, full_raw_validator_replayed=True,
        new_image_code_only_guard_passed=True, new_semantic_arms=16,
        new_independent_comparisons=128, original_attempt=str(attempt),
        identities=identities, equalities=equalities,
        no_ratios_inspected=True))
print('native driver smoke reused by exact bytes + guarded new all16 image')
