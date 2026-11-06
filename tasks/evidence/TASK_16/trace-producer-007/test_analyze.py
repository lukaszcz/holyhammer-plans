#!/usr/bin/env python3
import copy
from analyze import analyze

sample = {'clock': 'clock_gettime(CLOCK_MONOTONIC)', 'namespace': 'time:[1]',
          'runner_namespace': 'time:[1]', 'trial_ok': True,
          'oracle_after_result': True, 'preexec_ns': 1, 'marker_ns': 101,
          'result_ns': 141, 'expected_ids': ['setup', 'module', 'reader', 'context', 'quse'], 'expected_counts': dict.fromkeys(
              ('setup', 'module', 'reader', 'context', 'quse'), 1),
          'windows': [{'id': k, 'kind': k, 'start_ns': a + 1, 'end_ns': b + 1} for k, a, b in
                      [('setup', 0, 10), ('module', 20, 50),
                       ('reader', 25, 35), ('context', 45, 60),
                       ('quse', 70, 80)]]}
assert analyze(sample)['charged_same_run_ns'] == 100
for mutate in (
    lambda x: x.update(namespace='time:[2]'),
    lambda x: x.update(oracle_after_result=False),
    lambda x: x.update(trial_ok=False),
    lambda x: x['windows'].pop(),
    lambda x: x['windows'][0].update(end_ns=102),
    lambda x: x['windows'][0].update(end_ns=-1),
    lambda x: x['windows'][0].update(kind='unknown'),
    lambda x: x.update(result_ns=100),
    lambda x: x.update(trial_ok=1),
    lambda x: x.update(oracle_after_result=1),
    lambda x: x['windows'][0].update(id='module'),
    lambda x: x.update(expected_ids=['setup']),
    lambda x: x.update(preexec_ns=0),
):
    bad = copy.deepcopy(sample)
    mutate(bad)
    try:
        analyze(bad)
    except (ValueError, KeyError):
        continue
    raise AssertionError('invalid trace accepted')
from analyze import unique_pairs, bad_constant
import json
for raw in ('{\"a\":1,\"a\":2}', '{\"a\":NaN}'):
    try:
        json.loads(raw, object_pairs_hook=unique_pairs, parse_constant=bad_constant)
    except ValueError:
        continue
    raise AssertionError('invalid JSON accepted')
print('interval union and rejection checks: PASS')
