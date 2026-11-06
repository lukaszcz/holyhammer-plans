#!/usr/bin/env python3
"""Check a successful fixed trial and its compact, same-run trace.

The producer sums disjoint outer intervals online. This checker cannot prove
that its hooks cover every authority operation: that requires source review.
"""
import json
from pathlib import Path
import sys
from analyze import unique_pairs, bad_constant


def uint(s):
    if not s.isascii() or not s.isdigit() or str(int(s)) != s:
        raise ValueError('noncanonical integer')
    return int(s)


def analyze(result, lines, heap_receipt):
    if result.get('ok') is not True or result.get('input_before') is not True or \
       result.get('input_after') is not True or result.get('cleanup_verified') is not True:
        raise ValueError('trial failed')
    clock = result['clock']
    if (clock['implementation'] != 'clock_gettime(CLOCK_MONOTONIC)' or
        clock['time_namespace'] != result['preexec_namespace'] or
        result['preexec_clock'] != clock['implementation']):
        raise ValueError('clock or time namespace mismatch')
    one = {}
    counts = {}
    events = []
    event_positions = []
    count_positions = []
    heap_events, heap_inits, heap_counts, heap_positions = [], [], {}, []
    for i, line in enumerate(lines):
        parts = line.split('\t')
        if parts[0] in {'TRACE_ENABLED', 'TRACE_MARKER', 'TRACE_UNION',
                        'WITNESS_BASE', 'WITNESS_READER', 'TRACE_HEAP_UNION'}:
            if parts[0] in one:
                raise ValueError('duplicate marker')
            one[parts[0]] = (i, [uint(x) for x in parts[1:]])
        elif parts[0] in {'TRACE_HEAP_EVENT', 'TRACE_HEAP_INIT'}:
            if len(parts) != 2 or not parts[1]:
                raise ValueError('invalid heap trace record')
            (heap_events if parts[0] == 'TRACE_HEAP_EVENT' else heap_inits).append(parts[1])
            heap_positions.append(i)
        elif parts[0] == 'TRACE_HEAP_COUNT':
            if len(parts) != 3 or parts[1] in heap_counts:
                raise ValueError('invalid heap trace count')
            heap_counts[parts[1]] = uint(parts[2])
            heap_positions.append(i)
        elif parts[0] == 'TRACE_EVENT':
            if len(parts) != 2 or not parts[1]:
                raise ValueError('invalid event')
            events.append(parts[1])
            event_positions.append(i)
        elif parts[0] == 'TRACE_COUNT':
            if len(parts) != 3 or parts[1] in counts:
                raise ValueError('invalid/duplicate count')
            counts[parts[1]] = uint(parts[2])
            count_positions.append(i)
    def get(name, n):
        i, values = one[name]
        if len(values) != n:
            raise ValueError('bad marker fields')
        return i, values
    ep, (enabled,) = get('TRACE_ENABLED', 1)
    mp, (marker,) = get('TRACE_MARKER', 1)
    up, (union, windows) = get('TRACE_UNION', 2)
    hp, (heap_union, heap_windows) = get('TRACE_HEAP_UNION', 2)
    bp, base = get('WITNESS_BASE', 5)
    rp, reader = get('WITNESS_READER', 9)
    def exact(line):
        positions = [i for i, value in enumerate(lines) if value == line]
        if len(positions) != 1:
            raise ValueError('missing or duplicate trial marker')
        return positions[0]
    post = exact('PUBLIC_POSTTHEORY')
    first = exact("PUBLIC_FIRST_RESOLVED\tintegral/gauge'")
    oracle = exact('PUBLIC_POST_ORACLE_OK')
    if (not ep < bp < mp < post < first < up < rp < oracle or
        not up < hp < rp or
        not all(up < i < rp for i in count_positions + event_positions) or
        not all(hp < i < rp for i in heap_positions)):
        raise ValueError('trace marker ordering')
    pre = result['preexec_ns']
    first_ns = result['first_resolved_ns']
    post_receipt = result['post_theory_ns']
    if not all(type(x) is int and x > 0 for x in
               (pre, enabled, marker, post_receipt, first_ns)):
        raise ValueError('invalid timestamps')
    if not pre <= enabled <= marker <= post_receipt < first_ns:
        raise ValueError('timestamp ordering')
    if union > marker - enabled or windows <= 0:
        raise ValueError('invalid union')
    if base[0] != 2 or reader[0] != 286:
        raise ValueError('unexpected reader closure')
    if set(counts) != {'context', 'reader', 'quse', 'module', 'setup'}:
        raise ValueError('missing trace category')
    if counts['reader'] != 6 * (reader[0] - base[0]) or \
       counts['module'] != 1 or any(n <= 0 for n in counts.values()):
        raise ValueError('unexpected trace count')
    inventory = (Path(__file__).resolve().parent / 'expected-reader-events.txt').read_text().splitlines()
    if len(inventory) != 1704 or len(set(inventory)) != len(inventory) or events != inventory:
        raise ValueError('reader event inventory mismatch')
    heap_expected = [name + ':' + kind for name in ('bool', 'coreboolSupport')
                     for kind in ('check', 'load', 'read', 'hash', 'event', 'append')]
    if heap_events != heap_expected or sorted(heap_inits) != ['Context.sml', 'TheoryReader.sml']:
        raise ValueError('heap inventory mismatch')
    if (heap_union <= 0 or heap_windows <= 0 or
        set(heap_counts) != {'quse', 'context', 'reader', 'heap-init'} or
        heap_counts['reader'] != 12 or heap_counts['heap-init'] != 2 or
        any(n <= 0 for n in heap_counts.values())):
        raise ValueError('invalid heap summary')
    if heap_receipt != {'union_ns': heap_union, 'windows': heap_windows,
                         'counts': heap_counts}:
        raise ValueError('heap trace does not match frozen receipt')
    same_run = enabled - pre + union + first_ns - marker
    return {'heap_build_union_ns': heap_union,
            'heap_plus_same_run_ns': heap_union + same_run,
            'heap_trace_counts': heap_counts,
            'heap_scope': 'Measured in the separate build process that produced '
              'this exact saved heap. Sum is an accounting construction, not '
              'a single-process wall time or a bound for different executions.',
            'same_run_charged_ns': enabled - pre + union + first_ns - marker,
            'pre_enable_ns': enabled - pre, 'pre_marker_union_ns': union,
            'marker_to_result_ns': first_ns - marker, 'outer_windows': windows,
            'trace_counts': counts, 'base_heap_reader_hash_us': base[3]}


def main():
    run = Path(sys.argv[1])
    with (run / 'result.json').open() as f:
        result = json.load(f, object_pairs_hook=unique_pairs,
                           parse_constant=bad_constant)
    with (Path(__file__).resolve().parent / 'expected-heap-trace.json').open() as f:
        heap_receipt = json.load(f, object_pairs_hook=unique_pairs,
                                 parse_constant=bad_constant)
    print(json.dumps(analyze(result, (run / 'output.log').read_text().splitlines(), heap_receipt),
                     indent=2, sort_keys=True))

if __name__ == '__main__':
    main()
