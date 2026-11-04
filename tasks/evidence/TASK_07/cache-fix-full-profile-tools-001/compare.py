#!/usr/bin/env python3
"""Compare two independently owned full-current-profile result receipts."""
import hashlib
import json
from pathlib import Path
import sys

EVIDENCE = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07')
FILES = {'natural-audit.jsonl', 'direct-audit.jsonl', 'direct-rankings.jsonl',
         'goal-identities.jsonl', 'matrix.jsonl', 'provider-loads.jsonl',
         'bootstrap.json', 'module-loads.jsonl', 'preload.jsonl', 'reference-metrics.jsonl',
         'direct-metrics.jsonl'}
REFERENCE_FILES = {'reference-audit.jsonl', 'reference-rows.tsv', 'goal-identities.jsonl',
                   'matrix.jsonl', 'provider-loads.jsonl', 'bootstrap.json', 'preload.jsonl',
                   'reference-metrics.jsonl'}
COUNTS = [0, 1, 2, 96, 128, 512, 32, 1024]


def pairs(items):
    result = {}
    for key, value in items:
        if key in result:
            raise ValueError('duplicate JSON key')
        result[key] = value
    return result


def digest_bytes(raw):
    return hashlib.sha256(raw).hexdigest()


def read_file(path):
    path = Path(path)
    if (not path.is_absolute() or path.is_symlink() or
            path.resolve(strict=True) != path or not path.is_file()):
        raise ValueError('unsafe input: ' + str(path))
    return path.read_bytes()


def pinned(record):
    if not isinstance(record, dict) or set(record) != {'path', 'sha256'}:
        raise ValueError('pin schema differs')
    raw = read_file(record['path'])
    if digest_bytes(raw) != record['sha256']:
        raise ValueError('input pin differs: ' + record['path'])
    return raw


def result(arm, variant):
    if set(arm) != {'directory', 'completion', 'owner_exit', 'matrix', 'identities'}:
        raise ValueError('arm schema differs')
    directory = Path(arm['directory'])
    if (not directory.is_absolute() or directory.is_symlink() or
            directory.resolve(strict=True) != directory or not directory.is_relative_to(EVIDENCE)):
        raise ValueError('unsafe result directory')
    completion_path = Path(arm['completion']['path'])
    exit_path = Path(arm['owner_exit']['path'])
    if (completion_path.name != 'COMPLETED.json' or exit_path.name != 'EXIT.json' or
            completion_path.parent != exit_path.parent):
        raise ValueError('owner receipt pairing differs')
    completion = json.loads(pinned(arm['completion']), object_pairs_hook=pairs)
    owner = json.loads(pinned(arm['owner_exit']), object_pairs_hook=pairs)
    matrix_raw, identity_raw = pinned(arm['matrix']), pinned(arm['identities'])
    matrix = json.loads(matrix_raw, object_pairs_hook=pairs)
    if (owner.get('returncode') != 0 or owner.get('timeout') is not False or
            owner.get('interrupted_signal') is not None or owner.get('error') is not None or
            owner.get('group_clean') is not True or
            owner.get('surviving_group_after_leader') is not False or
            owner.get('observed_live_or_unknown_descendants') != [] or
            owner.get('clock_monitor', {}).get('stable') is not True or
            completion.get('matrix_sha256') != digest_bytes(matrix_raw) or
            completion.get('identities_sha256') != digest_bytes(identity_raw) or
            Path(arm['matrix']['path']) != directory / 'MATRIX-CHECKS.json' or
            Path(arm['identities']['path']) != directory / 'IDENTITIES.json'):
        raise ValueError('owner or completion differs')
    outputs = matrix.get('output_sha256')
    expected_files = REFERENCE_FILES if variant == 'reference' else FILES
    if not isinstance(outputs, dict) or set(outputs) != expected_files:
        raise ValueError('output set differs')
    for name in sorted(expected_files):
        if digest_bytes(read_file(directory / name)) != outputs[name]:
            raise ValueError('output differs: ' + name)
    audit_names = (('reference-audit.jsonl',) if variant == 'reference' else
                   ('natural-audit.jsonl', 'direct-audit.jsonl'))
    for name in audit_names:
        check = matrix[name]
        if check.get('goals') != 8 or check.get('counts') != COUNTS or check.get('rows') != 64:
            raise ValueError('audit matrix differs')
    if variant == 'candidate' and matrix['direct-rankings.jsonl'].get('rows') != 64:
        raise ValueError('direct ranking count differs')
    if (matrix['provider-loads'].get('count') != 279 or
            (variant == 'candidate' and matrix['module-loads'].get('count') != 3) or
            matrix['preload'].get('modules') != 4 or
            matrix['preload'].get('variant') != variant or
            matrix['preload'].get('sha256') != outputs['preload.jsonl']):
        raise ValueError('provider/module trace differs')
    metrics = [('reference-metrics', 'reference-metrics.jsonl')]
    if variant == 'candidate':
        metrics.append(('direct-metrics', 'direct-metrics.jsonl'))
    for kind, name in metrics:
        check = matrix[kind]
        if (check.get('sha256') != outputs[name] or check.get('goals') != 8 or
                type(check.get('weights')) is not int or check['weights'] <= 0 or
                type(check.get('scores')) is not int or check['scores'] <= 0):
            raise ValueError('metrics receipt differs')
    return {'outputs': outputs, 'identity_sha256': digest_bytes(identity_raw),
            'reference_metrics': matrix['reference-metrics'],
            'direct_metrics': matrix.get('direct-metrics')}


def compare(left, right):
    a, b = left['outputs'], right['outputs']
    differences = []
    def check(label, x, y):
        if x != y:
            differences.append(label)
    check('candidate natural/direct audit', b['natural-audit.jsonl'], b['direct-audit.jsonl'])
    check('candidate natural/direct exact metrics', b['reference-metrics.jsonl'],
          b['direct-metrics.jsonl'])
    check('reference/candidate direct audit', a['reference-audit.jsonl'], b['direct-audit.jsonl'])
    check('reference/candidate direct exact metrics', a['reference-metrics.jsonl'],
          b['direct-metrics.jsonl'])
    for name in ('goal-identities.jsonl', 'matrix.jsonl'):
        check('between arms ' + name, a[name], b[name])
    check('between arms goal/provider identities', left['identity_sha256'], right['identity_sha256'])
    return {'differences': differences, 'reference': left, 'candidate': right,
            'scope': 'untimed same-current-context original-reference-source vs repaired direct; '
                     'not full cross-version parity or a performance result'}


def distinct_arms(request):
    if (request['reference']['directory'] == request['candidate']['directory'] or
            Path(request['reference']['completion']['path']).parent ==
            Path(request['candidate']['completion']['path']).parent):
        raise ValueError('arms must use distinct result and owner directories')


def main():
    if len(sys.argv) != 4:
        raise SystemExit('usage: compare.py REQUEST SHA256 OUTPUT')
    request_path, expected, output = Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3])
    if (not output.is_absolute() or output.exists() or output.is_symlink() or
            output.parent.resolve(strict=True) != output.parent or
            not output.is_relative_to(EVIDENCE)):
        raise ValueError('unsafe output')
    raw = read_file(request_path)
    if digest_bytes(raw) != expected:
        raise ValueError('request differs')
    request = json.loads(raw, object_pairs_hook=pairs)
    if set(request) != {'reference', 'candidate'}:
        raise ValueError('request schema differs')
    distinct_arms(request)
    report = compare(result(request['reference'], 'reference'),
                     result(request['candidate'], 'candidate'))
    report['request_sha256'] = expected
    with output.open('x') as stream:
        json.dump(report, stream, sort_keys=True, indent=2)
        stream.write('\n')
    if report['differences']:
        raise SystemExit(1)


if __name__ == '__main__':
    main()
