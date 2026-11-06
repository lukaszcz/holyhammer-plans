#!/usr/bin/env python3
"""Validate producer timestamps and charge the union of pre-marker windows.

Input is JSON extracted only after a successful retained trial. Clock stamps are
integer CLOCK_MONOTONIC nanoseconds, in the producer's time namespace. A
window is inclusive of all instrumented work, including nested windows.
"""
import json
import sys

def unique_pairs(pairs):
    result = {}
    for k, v in pairs:
        if k in result:
            raise ValueError("duplicate JSON key")
        result[k] = v
    return result

def bad_constant(value):
    raise ValueError("nonfinite JSON value: " + value)

REQUIRED = {'setup', 'module', 'reader', 'context', 'quse'}


def analyze(d):
    if d['clock'] != 'clock_gettime(CLOCK_MONOTONIC)':
        raise ValueError('unexpected clock')
    if d['namespace'] != d['runner_namespace']:
        raise ValueError('time namespace mismatch')
    if d['trial_ok'] is not True or d['oracle_after_result'] is not True:
        raise ValueError('underlying trial or oracle failed')
    pre, marker, result = (d[k] for k in ('preexec_ns', 'marker_ns', 'result_ns'))
    if not all(type(x) is int and x > 0 for x in (pre, marker, result)):
        raise ValueError('invalid boundary')
    if not pre <= marker <= result:
        raise ValueError('bad boundary ordering')
    windows = d['windows']
    counts = {name: 0 for name in REQUIRED}
    ordered = []
    identities = set()
    for w in windows:
        name, start, end = (w[k] for k in ('kind', 'start_ns', 'end_ns'))
        identity = w['id']
        if type(identity) is not str or not identity or identity in identities:
            raise ValueError('invalid or duplicate event identity')
        identities.add(identity)
        if name not in REQUIRED or type(start) is not int or type(end) is not int:
            raise ValueError('invalid window')
        if not pre <= start <= end <= marker:
            raise ValueError('window outside pre-marker interval')
        counts[name] += 1
        ordered.append((start, end))
    inventory = d['expected_ids']
    if (type(inventory) is not list or any(type(i) is not str or not i for i in inventory)
        or len(set(inventory)) != len(inventory) or set(inventory) != identities):
        raise ValueError('event inventory mismatch')
    # Counts are fixed by a reviewed source coverage audit, not inferred from
    # the trace itself. Exact counts prevent silently missing an event.
    expected = d['expected_counts']
    if set(expected) != REQUIRED or any(type(expected[k]) is not int or
        expected[k] <= 0 or expected[k] != counts[k] for k in REQUIRED):
        raise ValueError('missing or unexpected trace coverage')
    ordered.sort()
    total, right = 0, pre
    for start, end in ordered:
        total += max(0, end - max(start, right))
        right = max(right, end)
    return {'pre_marker_union_ns': total,
            'post_marker_ns': result - marker,
            'charged_same_run_ns': total + result - marker,
            'counts': counts,
            'initial_heap_charge': 'not included; independently quantify and label'}


if __name__ == '__main__':
    with open(sys.argv[1], encoding='utf-8') as f:
        print(json.dumps(analyze(json.load(f, object_pairs_hook=unique_pairs, parse_constant=bad_constant)), sort_keys=True, indent=2))
