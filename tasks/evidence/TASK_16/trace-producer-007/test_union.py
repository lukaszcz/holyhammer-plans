#!/usr/bin/env python3
import copy
from pathlib import Path
from analyze_union import analyze

result = {'ok': True, 'input_before': True, 'input_after': True,
          'cleanup_verified': True, 'clock': {
              'implementation': 'clock_gettime(CLOCK_MONOTONIC)',
              'time_namespace': 'time:[1]'},
          'preexec_namespace': 'time:[1]',
          'preexec_clock': 'clock_gettime(CLOCK_MONOTONIC)',
          'preexec_ns': 10, 'post_theory_ns': 101, 'first_resolved_ns': 150}
lines = ['TRACE_ENABLED\t20', 'WITNESS_BASE\t2\t1\t1\t1\t1',
         'TRACE_MARKER\t100', 'PUBLIC_POSTTHEORY',
         "PUBLIC_FIRST_RESOLVED\tintegral/gauge'", 'TRACE_UNION\t40\t5',
         'TRACE_COUNT\tcontext\t2', 'TRACE_COUNT\treader\t1704',
         'TRACE_COUNT\tquse\t3', 'TRACE_COUNT\tmodule\t1',
         'TRACE_COUNT\tsetup\t1',
         'WITNESS_READER\t286\t1\t1\t1\t1\t1\t1\t1\t1',
         'PUBLIC_POST_ORACLE_OK']
inventory = (Path(__file__).resolve().parent / 'expected-reader-events.txt').read_text().splitlines()
index = lines.index('WITNESS_READER\t286\t1\t1\t1\t1\t1\t1\t1\t1')
heap = [name + ':' + kind for name in ('bool', 'coreboolSupport')
        for kind in ('check', 'load', 'read', 'hash', 'event', 'append')]
lines[index:index] = (['TRACE_EVENT\t' + event for event in inventory] +
    ['TRACE_HEAP_UNION\t15\t2'] + ['TRACE_HEAP_EVENT\t' + e for e in heap] +
    ['TRACE_HEAP_INIT\tContext.sml', 'TRACE_HEAP_INIT\tTheoryReader.sml',
     'TRACE_HEAP_COUNT\treader\t12', 'TRACE_HEAP_COUNT\theap-init\t2',
     'TRACE_HEAP_COUNT\tquse\t10', 'TRACE_HEAP_COUNT\tcontext\t2'])
receipt = {'union_ns': 15, 'windows': 2, 'counts':
           {'reader': 12, 'heap-init': 2, 'quse': 10, 'context': 2}}
assert analyze(result, lines, receipt)['same_run_charged_ns'] == 100
assert analyze(result, lines, receipt)['heap_plus_same_run_ns'] == 115
for bad in (
    [s for s in lines if s != 'TRACE_HEAP_INIT\tContext.sml'],
    [s for s in lines if s != 'TRACE_HEAP_EVENT\tbool:read'],
    [s.replace('TRACE_HEAP_COUNT\treader\t12', 'TRACE_HEAP_COUNT\treader\t11') for s in lines],
    [line for line in lines if line != 'TRACE_EVENT\t' + inventory[0]],
    [line.replace('TRACE_EVENT\t' + inventory[0], 'TRACE_EVENT\t' + inventory[1]) for line in lines],
    lines + ['TRACE_ENABLED\t20'],
    lines + ['TRACE_COUNT\tsetup\t1'],
    lines + ['PUBLIC_POST_ORACLE_OK'],
    [s.replace('reader\t1704', 'reader\t1703') for s in lines],
    [s.replace('TRACE_UNION\t40', 'TRACE_UNION\t81') for s in lines],
    [s.replace('TRACE_MARKER\t100', 'TRACE_MARKER\t0100') for s in lines],
):
    try:
        analyze(result, bad, receipt)
    except (ValueError, KeyError):
        continue
    raise AssertionError('invalid trace accepted')
for key, value in [('ok', 1), ('preexec_ns', 0), ('preexec_namespace', 'bad')]:
    bad = copy.deepcopy(result)
    bad[key] = value
    try:
        analyze(bad, lines, receipt)
    except (ValueError, KeyError):
        continue
    raise AssertionError('invalid trial accepted')
print('compact trace validation: PASS')
