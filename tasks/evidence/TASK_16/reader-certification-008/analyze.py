#!/usr/bin/env python3
"""Validate fixed-M witness markers; report elapsed microsecond counters."""
import json
from pathlib import Path
import sys

run = Path(sys.argv[1])
result = json.loads((run / 'result.json').read_text())
if not result.get('ok'):
    raise SystemExit('trial failed; attribution invalid')
lines = (run / 'output.log').read_text().splitlines()
def marker(name, count):
    positions = [i for i, line in enumerate(lines) if line.startswith(name + '\t')]
    if len(positions) != 1:
        raise ValueError(name + ' missing or duplicated')
    parts = lines[positions[0]].split('\t')[1:]
    if len(parts) != count or any(not p.isascii() or not p.isdigit() for p in parts):
        raise ValueError(name + ' invalid fields')
    return positions[0], [int(p) for p in parts]
bpos, base = marker('WITNESS_BASE', 5)
rpos, reader = marker('WITNESS_READER', 9)
apos, authority = marker('WITNESS_AUTHORITY', 6)
post = lines.index('PUBLIC_POSTTHEORY')
first = lines.index("PUBLIC_FIRST_RESOLVED\tintegral/gauge'")
oracle = lines.index('PUBLIC_POST_ORACLE_OK')
if not bpos < post < first < rpos < apos < oracle:
    raise ValueError('marker order')
if base[0] != 2 or reader[0] != 286 or authority[0] != 8534:
    raise ValueError('unexpected import/reference counts')
if any(x < y for x, y in zip(reader[:5], base)):
    raise ValueError('reader counter regressed')
if reader[5] < reader[6] or not reader[7] or not reader[8]:
    raise ValueError('invalid seal/closure counters')
if any(x == 0 for x in authority[1:]):
    raise ValueError('empty authority timing')
if sum(authority[1:5]) > authority[5] + 10:
    raise ValueError('exclusive phases exceed overall restore')
out = {
    'base_heap_imports': dict(zip(['files','bytes','read_us','hash_us','decode_us'],base)),
    'all_imports': dict(zip(['files','bytes','read_us','hash_us','decode_us',
                             'seal_us','seal_hash_us','current_calls','current_us'],reader)),
    'in_process_imports': dict(zip(['files','bytes','read_us','hash_us','decode_us'],
                                    [reader[i]-base[i] for i in range(5)])),
    'authority_restore': dict(zip(['unique','receipt_us','snapshot_us','decode_us',
                                   'certification_us','whole_us'],authority)),
    'notice': ('Elapsed microseconds are instrumented cumulative counters. '
               'Closure-check time overlaps authority certification/restore; '
               'seal hash is contained in seal time. Base-heap counts were '
               'recorded while building hol.state0, not in this process. '
               'Decode is ordinary codec work, not added witness overhead.')}
(run / 'witness-attribution.json').write_text(json.dumps(out, indent=2) + '\n')
print(json.dumps(out, indent=2))
