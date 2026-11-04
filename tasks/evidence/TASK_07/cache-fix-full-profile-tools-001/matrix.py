#!/usr/bin/env python3
"""Check the frozen goal/count matrix and audit ranking sequence exactly."""
import hashlib
import json
import sys
from pathlib import Path


def pairs(items):
    result = {}
    for key, value in items:
        if key in result:
            raise ValueError('duplicate key')
        result[key] = value
    return result


def pinned(path, digest):
    raw = Path(path).read_bytes()
    if hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError('input hash mismatch: ' + str(path))
    if not raw or not raw.endswith(b'\n'):
        raise ValueError('empty or incomplete input: ' + str(path))
    return raw.decode('utf-8').splitlines()


def validate(goal_lines, count_lines, matrix_lines, audit_lines):
    goals = [line.split('\t') for line in goal_lines]
    if len(goals) != 8 or any(len(row) != 4 for row in goals):
        raise ValueError('expected eight goal rows')
    ids = [row[0] for row in goals]
    if any(not x for x in ids) or len(set(ids)) != len(ids):
        raise ValueError('duplicate or empty goal id')
    counts = []
    for line in count_lines:
        if not line.isascii() or not line.isdecimal():
            raise ValueError('invalid premise count')
        counts.append(int(line))
    if not counts or len(set(counts)) != len(counts):
        raise ValueError('empty or duplicate premise counts')
    expected = [{'goal': goal, 'limit': count} for goal in ids for count in counts]
    actual = [json.loads(line, object_pairs_hook=pairs) for line in matrix_lines]
    if any(not isinstance(row, dict) or set(row) != {'goal', 'limit'} or
           not isinstance(row['goal'], str) or type(row['limit']) is not int
           for row in actual):
        raise ValueError('invalid matrix record')
    if actual != expected:
        raise ValueError('goal/count matrix missing, duplicated or reordered')
    records = [json.loads(line, object_pairs_hook=pairs) for line in audit_lines]
    ranks = [row for row in records if isinstance(row, dict) and row.get('kind') == 'ranking']
    if [row.get('goal') for row in ranks] != [row['goal'] for row in expected]:
        raise ValueError('ranking goal order/count differs from matrix')
    return {'goals': len(ids), 'counts': counts, 'rows': len(expected),
            'scope': 'ordering and cardinality; count binding relies on pinned source'}


def validate_direct(matrix_lines, ranking_lines):
    matrix = [json.loads(line, object_pairs_hook=pairs) for line in matrix_lines]
    rankings = [json.loads(line, object_pairs_hook=pairs) for line in ranking_lines]
    if len(rankings) != len(matrix):
        raise ValueError('direct ranking count differs')
    for expected, actual in zip(matrix, rankings):
        if (not isinstance(actual, dict) or set(actual) != {'goal', 'limit', 'expanded'}
                or not isinstance(actual['goal'], str) or type(actual['limit']) is not int
                or not isinstance(actual['expanded'], list)
                or any(not isinstance(name, str) for name in actual['expanded'])
                or {'goal': actual['goal'], 'limit': actual['limit']} != expected):
            raise ValueError('direct ranking matrix differs')
    return {'rows': len(rankings)}


def main():
    if len(sys.argv) != 10:
        raise SystemExit('usage: matrix.py goals sha counts sha matrix sha audit sha output')
    g, gh, c, ch, m, mh, a, ah, out = sys.argv[1:]
    result = validate(pinned(g, gh), pinned(c, ch), pinned(m, mh), pinned(a, ah))
    with Path(out).open('x', encoding='utf-8') as stream:
        json.dump(result, stream, sort_keys=True, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
