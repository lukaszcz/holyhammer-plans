#!/usr/bin/env python3
"""Bind actual provider bytes and structurally encoded goals in order."""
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


def read_pinned(path, expected):
    raw = Path(path).read_bytes()
    if hashlib.sha256(raw).hexdigest() != expected:
        raise ValueError('input hash mismatch: ' + str(path))
    return raw


def lines(raw):
    if not raw or not raw.endswith(b'\n'):
        raise ValueError('empty or incomplete lines')
    return raw.decode('utf-8').splitlines()


def identity(runtime, theories, providers, goal_input, goal_records):
    runtime = Path(runtime).resolve(strict=True)
    names = lines(theories)
    if len(names) != 279 or len(set(names)) != 279 or any(not n for n in names):
        raise ValueError('expected 279 distinct theory names')
    provider_rows = [line.split('\t') for line in lines(providers)]
    if len(provider_rows) != len(names) or any(len(row) != 4 for row in provider_rows):
        raise ValueError('provider row shape differs')
    records = []
    for expected, row in zip(names, provider_rows):
        theory, obj, source, status = row
        if theory != expected or not status:
            raise ValueError('provider order or status differs')
        obj, source = Path(obj), Path(source)
        if not obj.is_absolute() or not source.is_absolute():
            raise ValueError('provider path is not absolute')
        files = {'object': obj, 'interface': obj.with_suffix('.ui'),
                 'source': source, 'signature': source.with_suffix('.sig'),
                 'data': source.with_suffix('.dat')}
        entry = {'theory': theory, 'files': {}}
        for kind, path in files.items():
            resolved = path.resolve(strict=True)
            if not resolved.is_relative_to(runtime) or not resolved.is_file():
                raise ValueError('provider outside runtime or not regular: ' + str(path))
            raw = resolved.read_bytes()
            entry['files'][kind] = {'logical': str(path.relative_to(runtime)),
                                    'resolved': str(resolved.relative_to(runtime)),
                                    'sha256': hashlib.sha256(raw).hexdigest()}
        records.append(entry)
    inputs = [line.split('\t') for line in lines(goal_input)]
    if len(inputs) != 8 or any(len(row) != 4 for row in inputs):
        raise ValueError('expected eight goal rows')
    goals = [json.loads(line, object_pairs_hook=pairs) for line in lines(goal_records)]
    if len(goals) != len(inputs) or len({r[0] for r in inputs}) != len(inputs):
        raise ValueError('goal count or duplicate ids')
    for original, goal in zip(inputs, goals):
        if not isinstance(goal, dict) or set(goal) != {
                'id', 'theory', 'name', 'assumptions', 'conclusion'}:
            raise ValueError('goal identity schema differs')
        if [goal['id'], goal['theory'], goal['name']] != original[:3]:
            raise ValueError('goal order or binding differs')
        if (not isinstance(goal['assumptions'], list) or
                any(not isinstance(x, str) or not x for x in goal['assumptions']) or
                not isinstance(goal['conclusion'], str) or not goal['conclusion']):
            raise ValueError('goal encoding differs')
    return {'goals': goals, 'providers': records}


def main():
    if len(sys.argv) != 11:
        raise SystemExit('usage: identities.py runtime theories sha providers sha goals sha goal-jsonl sha output')
    runtime, th, th_sha, prov, prov_sha, goals, goals_sha, encoded, encoded_sha, output = sys.argv[1:]
    result = identity(runtime, read_pinned(th, th_sha), read_pinned(prov, prov_sha),
                      read_pinned(goals, goals_sha), read_pinned(encoded, encoded_sha))
    with Path(output).open('x', encoding='utf-8') as stream:
        json.dump(result, stream, sort_keys=True, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
