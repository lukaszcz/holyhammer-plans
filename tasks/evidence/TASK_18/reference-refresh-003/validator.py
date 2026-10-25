#!/usr/bin/env python3
"""Independent raw semantic validator; read-only, no HOL or subprocesses.

CLI: validator.py EPOCH_ROOT (controller supplies HHREF_* environment).
Uses the qualified fixture, not the controller's normalized assertions. Full
reference corpus comparison uses semantics.compare_export: only rejected
namespace alias traversal order may differ. Every timed call stays exact.
"""
import hashlib
import json
import os
from pathlib import Path
import sys

import semantics

VERSION = 'task18-raw-validator-v1'


def require(ok, message):
    if not ok:
        raise ValueError(message)


def unique(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, 'duplicate JSON field: ' + key)
        result[key] = value
    return result


def load(path):
    return json.loads(Path(path).read_bytes(), object_pairs_hook=unique,
                      parse_constant=lambda _: require(False, 'nonfinite'))


def encode(value):
    return (json.dumps(value, sort_keys=True, separators=(',', ':'),
                       ensure_ascii=True) + '\n').encode()


def sha(path):
    return semantics.sha(path)


def retained(root, name):
    p = Path(name)
    require(not p.is_absolute() and '..' not in p.parts and str(p) == name,
            'unsafe retained path')
    path = root / p
    require(path.resolve().is_relative_to(root.resolve()), 'escaped root')
    return path


def bound(root, frozen, name):
    path = retained(root, name)
    require(name in frozen['files'] and sha(path) == frozen['files'][name],
            'unfrozen/drifted validator input: ' + name)
    return path


def protocol(path, role):
    data = Path(path).read_bytes()
    require(data.endswith(b'\n'), 'truncated log')
    events = []
    for raw in data.splitlines():
        line = raw.decode('utf-8')
        if not line.startswith(('HHREF', 'REFRESH')):
            continue
        prefix, body = line.split(' ', 1)
        event = json.loads(body, object_pairs_hook=unique,
                           parse_constant=lambda _: require(False, 'nonfinite'))
        require(isinstance(event, dict), 'protocol object')
        entry = event.get('event') == role + '-entered'
        require(prefix == ('HHREF' if entry or role == 'candidate'
                           else 'REFRESH'), 'protocol prefix')
        events.append(event)
    return events


def qualified(fixture, goals):
    for key in ('native_qualified', 'checked_list_conj_all8192',
                'independent_term_extraction',
                'independent_all_method_ranking_parity'):
        require(fixture.get(key) is True, 'unqualified fixture: ' + key)
    require(type(fixture.get('comparisons')) is int and
            fixture['comparisons'] == 128, 'partial fixture')
    records = fixture['rankings']
    keys = [(r['state'], r['method'], r['goal']) for r in records]
    expected = {(s, m, g) for s in semantics.STATES
                for m in semantics.METHODS for g in goals}
    require(len(keys) == 128 and set(keys) == expected,
            'qualified full16/full8 coverage')
    require(all(r['limit'] == 128 and type(r['limit']) is int
                for r in records), 'qualified ranking limit')
    require(set(fixture['snapshots']) == set(semantics.STATES),
            'qualified state coverage')
    return {key: r['ranking'] for key, r in zip(keys, records)}


def validate(root, frozen, slot, log, outputs):
    """Return an independently checked receipt; never validate on error."""
    manifest = frozen['manifest']
    launch = frozen['launch'][slot['slot_id']]
    fixture = load(bound(root, frozen, 'qualification/fixture.json'))
    controls = load(bound(root, frozen, 'controls/screen.json'))
    require(controls['schema'] == 'TASK18-screen-v1', 'wrong screen controls')
    require(controls['candidate_revision'] == manifest['candidate_revision'],
            'revision disagreement')
    goals = manifest['goals']
    rankings = qualified(fixture, goals)
    role, method, state = slot['role'], slot['method'], slot['state']
    method = {'kNN': 'knn', 'MePo': 'mepo', 'NB': 'nb', 'MeSh': 'mesh'}[method]
    learned = role == 'candidate' and method in ('nb', 'mesh')
    expected = {g: rankings[state, method, g] for g in goals}
    snapshot = fixture['snapshots'][state] if learned else None
    captures = 1 if learned else 0
    oracle_path = bound(root, frozen, launch['oracle'])
    oracle = load(oracle_path)
    require(oracle['rankings'] == expected and
            oracle['learned_snapshot'] == snapshot and
            type(oracle['nb_captures']) is int and
            oracle['nb_captures'] == captures,
            'oracle/qualification disagreement')
    for name, identity in oracle['independent_evidence'].items():
        require(sha(bound(root, frozen, name)) == identity,
                'independent evidence drift')
    checkpoint = 'inputs/' + state + '.delta'
    require(sha(bound(root, frozen, checkpoint)) == semantics.HASHES[
                state + '.delta'], 'checkpoint not fixed public file')
    require(launch['command']['env']['HHREF_CHECKPOINT'] ==
            str(root / checkpoint), 'wrong public checkpoint path')
    require(set(outputs) == set(launch['outputs']), 'output inventory')
    for name, identity in outputs.items():
        require(sha(retained(root, name)) == identity, 'output hash drift')
    if role == 'reference':
        require(launch['outputs'] == ['work/' + slot['slot_id'] +
                                     '/corpus.jsonl'],
                'reference export missing')
        fixed = bound(root, frozen, 'inputs/retained.audit.jsonl')
        require(sha(fixed) == semantics.HASHES['retained.audit.jsonl'],
                'unqualified corpus hash')
        # This checks context, every feature, raw/admitted order, dependencies,
        # all-goal features, neighbors and dependency-expanded rankings.
        qualified_corpus = bound(root, frozen, controls['qualified_corpus'])
        require(controls['qualified_corpus'] in oracle['independent_evidence'],
                'qualified corpus not in independent evidence')
        # screen already compared the qualified corpus to the fixed hash/order;
        # compare each fresh raw reference directly to that native fixture.
        semantics.compare_export(qualified_corpus,
                                 retained(root, launch['outputs'][0]))
    else:
        require(launch['outputs'] == [], 'unexpected candidate export')
    events = protocol(log, role)
    require(len(events) == 163 + int(learned), 'protocol event count')
    require(events[0] == {'event': role + '-entered'}, 'entry order')
    common = dict(epoch=manifest['epoch'], row=slot['slot_id'], method=method,
                  state=state, rotation=slot['rotation'], n=128)
    for event in events[1:]:
        require(all(type(event.get(k)) is type(v) and event[k] == v
                    for k, v in common.items()), 'raw controls/identity')
    rotation = slot['rotation']
    order = goals[rotation:] + goals[:rotation]
    first = events[1]
    require(first['event'] == 'public-first' and first['goal'] == order[0]
            and first['ranking'] == expected[order[0]], 'first public call')
    require(first['load_result'] == ('loaded' if learned else
            'none' if role == 'reference' else 'skipped'), 'public restore')
    if role == 'candidate':
        require(type(first['active_expected']) is int and
                first['active_expected'] == semantics.STATES[state],
                'state prefix control')
        for key in ('preimport_hook_calls', 'preimport_captures'):
            require(type(first[key]) is int and first[key] == 0,
                    'nonzero preimport state: ' + key)
        require(float(first['preimport_hook_seconds']) == 0,
                'preimport hook work')
        require(type(first['hook_calls']) is int and first['hook_calls'] > 0,
                'imports not hooked')
    for i, event in enumerate(events[2:162]):
        goal = order[i % 8]
        require(event['event'] == 'warm' and type(event['round']) is int and
                event['round'] == i // 8 and event['goal'] == goal and
                event['ranking'] == expected[goal], 'individual warm call')
    if learned:
        require(events[162]['event'] == 'learned-state' and
                events[162]['snapshot'] == snapshot,
                'exact independent learned-state projection')
    complete = events[-1]
    require(complete['event'] == 'complete', 'completion order')
    for key, value in dict(cold_calls=1, warm_calls=160,
                           nb_captures=captures).items():
        require(type(complete[key]) is int and complete[key] == value,
                'completion count: ' + key)
    if role == 'candidate':
        require(type(complete['final_hook_calls']) is int and
                complete['final_hook_calls'] == first['hook_calls'] and
                complete['final_hook_seconds'] == first['hook_seconds'],
                'postimport hook drift')
    return dict(valid=True, epoch=manifest['epoch'], slot_id=slot['slot_id'],
                log_sha256=sha(log), oracle_sha256=sha(oracle_path),
                identities=slot['identities'], outputs=outputs)


def main():
    try:
        require(len(sys.argv) == 2, 'usage: validator.py EPOCH_ROOT')
        root = Path(sys.argv[1]).resolve()
        frozen = load(root / 'manifest.json')
        require(sha(root / 'manifest.json') ==
                load(root / 'frozen.json')['sha256'], 'manifest seal')
        slot = next(s for s in frozen['manifest']['slots']
                    if s['slot_id'] == os.environ['HHREF_ROW'])
        log = root / 'rows' / (slot['slot_id'] + '.log')
        oracle = root / frozen['launch'][slot['slot_id']]['oracle']
        require(os.environ['HHREF_LOG'] == str(log) and
                os.environ['HHREF_ORACLE'] == str(oracle), 'receipt paths')
        require(os.environ['HHREF_EPOCH'] == frozen['manifest']['epoch'],
                'epoch environment')
        outputs = json.loads(os.environ['HHREF_OUTPUTS'])
        receipt = validate(root, frozen, slot, log, outputs)
        require(receipt['log_sha256'] == os.environ['HHREF_LOG_SHA256'] and
                receipt['oracle_sha256'] == os.environ['HHREF_ORACLE_SHA256']
                and receipt['identities'] ==
                json.loads(os.environ['HHREF_IDENTITIES']), 'receipt binding')
        sys.stdout.write(encode(receipt).decode())
        return 0
    except (OSError, ValueError, KeyError, TypeError, StopIteration) as error:
        print('raw validation failed: ' + str(error), file=sys.stderr)
        return 2


if __name__ == '__main__':
    sys.exit(main())
