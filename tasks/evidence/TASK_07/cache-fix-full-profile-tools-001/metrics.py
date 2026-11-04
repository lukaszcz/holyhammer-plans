#!/usr/bin/env python3
"""Validate complete exact-real weight and fixed-profile score sidecars."""
import hashlib
import json
import math
from pathlib import Path


def pairs(items):
    result = {}
    for key, value in items:
        if key in result:
            raise ValueError('duplicate key: ' + key)
        result[key] = value
    return result


def read_record(stream, digest):
    line = stream.readline()
    if not line or not line.endswith(b'\n'):
        raise ValueError('missing or incomplete metric record')
    digest.update(line)
    return json.loads(line, object_pairs_hook=pairs)


def real_string(value):
    if not isinstance(value, str) or not value:
        raise ValueError('invalid exact-real string')
    try:
        number = float(value.replace('~', '-'))
    except ValueError as error:
        raise ValueError('invalid exact-real value') from error
    if not math.isfinite(number):
        raise ValueError('nonfinite exact-real value')
    return number


def validate(path, audit_path, goals):
    names, weight_keys, contexts = [], [], []
    with Path(audit_path).open('rb') as stream:
        for line in stream:
            if not line.endswith(b'\n'):
                raise ValueError('incomplete audit')
            row = json.loads(line, object_pairs_hook=pairs)
            if row.get('kind') == 'context':
                contexts.append(row)
            elif row.get('kind') == 'candidate':
                names.append(row['name'])
    if len(contexts) != 1 or not names or any(not isinstance(x, str) for x in names):
        raise ValueError('audit context or candidates differ')
    if type(contexts[0]['candidates']) is not int or contexts[0]['candidates'] != len(names):
        raise ValueError('audit candidate count differs')
    weight_keys = [item[0] for item in contexts[0]['weights']]
    if (any(type(key) is not int for key in weight_keys) or
            weight_keys != sorted(set(weight_keys))):
        raise ValueError('audit weight keys differ')
    h = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for feature in weight_keys:
            row = read_record(stream, h)
            if (set(row) != {'kind', 'feature', 'real', 'negative'} or
                    row['kind'] != 'weight' or type(row['feature']) is not int or
                    row['feature'] != feature or
                    type(row['negative']) is not bool):
                raise ValueError('metric weight order or schema differs')
            number = real_string(row['real'])
            if (math.copysign(1.0, number) < 0) != row['negative']:
                raise ValueError('weight sign differs')
        for goal in goals:
            for index, name in enumerate(names):
                row = read_record(stream, h)
                if (set(row) != {'kind', 'goal', 'index', 'name', 'real'} or
                        row['kind'] != 'score' or row['goal'] != goal or
                        type(row['index']) is not int or row['index'] != index or
                        row['name'] != name):
                    raise ValueError('metric score order or schema differs')
                real_string(row['real'])
        if stream.read(1):
            raise ValueError('extra metric records')
    return {'sha256': h.hexdigest(), 'weights': len(weight_keys),
            'goals': len(goals), 'scores': len(goals) * len(names),
            'scope': 'test-only score replay on exact sidecar inputs'}
