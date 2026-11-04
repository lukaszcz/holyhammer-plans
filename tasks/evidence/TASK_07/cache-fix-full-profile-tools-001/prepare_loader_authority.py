#!/usr/bin/env python3
"""Freeze loader observations and surveyed source maps; no HOL execution."""
import hashlib
import json
from pathlib import Path
import sys

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07')
PINS = {
    'reference': {'survey': 'ae1dfccbce88b97291da2303f15e7ca3322f86e425518ac127f658ac499a5f16',
                  'survey_owner': 'd9b1d8a62ad12d2c74f6b7f4b1507f786753f2eb4fe20cd564b03ce6f3cf8580',
                  'diagnostic': 'c8bf80987556a0e023fe2de144971bb08d866aaeb2fc10bde83ffd577cec70fd',
                  'diagnostic_owner': '17c233db60cbff6b757479fa50c24f1bb027e473790af8382c1a6f3efc79e0c3'},
    'candidate': {'survey': '63f62fb5c196d895217c30c4b7da7c1eb4dc9439cf09c85c493ed734e3c89537',
                  'survey_owner': '538a44013805af77785fdc5c9d23a9f25c22927608dfe9da08fc691c5627620b',
                  'diagnostic': '238a04f8fbcb60ef86166f4cae0743ea5a93b20f070915e2dac44e4c71fce8cd',
                  'diagnostic_owner': 'c9681586e3ee727269be309d75abe2dfa767f8ed2d6e3039bac4daede494d827'},
}


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def read(path, expected, snapshots):
    if path.is_symlink() or path.resolve(strict=True) != path or not path.is_file():
        raise ValueError('unsafe input: ' + str(path))
    raw = path.read_bytes()
    if sha(raw) != expected:
        raise ValueError('input differs: ' + str(path))
    snapshots[path] = raw
    return raw


def clean(owner):
    return (owner.get('returncode') == 0 and owner.get('timeout') is False and
            owner.get('interrupted_signal') is None and owner.get('error') is None and
            owner.get('group_clean') is True and owner.get('surviving_group_after_leader') is False and
            owner.get('observed_live_or_unknown_descendants') == [] and
            owner.get('clock_monitor', {}).get('stable') is True)


def prepare(arm, snapshots):
    pins = PINS[arm]
    survey_dir = ROOT / ('cache-fix-loader-survey-' + arm + '-001')
    diag_dir = ROOT / ('cache-fix-loader-diag-' + arm + '-001')
    survey_completion = json.loads(read(survey_dir / 'COMPLETED.json', pins['survey'], snapshots))
    survey_owner = json.loads(read(survey_dir / 'EXIT.json', pins['survey_owner'], snapshots))
    diag_completion = json.loads(read(diag_dir / 'COMPLETED.json', pins['diagnostic'], snapshots))
    diag_owner = json.loads(read(diag_dir / 'EXIT.json', pins['diagnostic_owner'], snapshots))
    if (not clean(survey_owner) or not clean(diag_owner) or
            survey_completion['descriptors_sha256'] != diag_completion['descriptors_sha256'] or
            survey_completion['before_graph_sha256'] != survey_completion['after_graph_sha256'] or
            diag_completion['before_graph_sha256'] != diag_completion['after_graph_sha256'] or
            survey_completion['before_graph_sha256'] != diag_completion['before_graph_sha256']):
        raise ValueError('owner or graph predecessor differs')
    survey = json.loads(read(survey_dir / 'SURVEY.json', survey_completion['survey_sha256'], snapshots))
    request = json.loads(read(survey_dir / 'REQUEST.json', survey_completion['request_sha256'], snapshots))
    raw_preload = read(diag_dir / 'preload.jsonl', diag_completion['preload_sha256'], snapshots)
    raw_boot = read(diag_dir / 'bootstrap.json', diag_completion['bootstrap_sha256'], snapshots)
    paths = read(diag_dir / 'load-paths.txt', diag_completion['load_paths_sha256'], snapshots)
    rows = [json.loads(line) for line in raw_preload.splitlines()]
    boot = json.loads(raw_boot)
    if (survey.get('schema') != 'task07-private-static-closure-v1' or len(rows) != 6 or
            rows[0].get('kind') != 'initial' or rows[4].get('kind') != 'before-selftest' or
            [rows[i].get('name') for i in (1, 2, 3, 5)] !=
            ['mlFeature', 'mlThmData', 'mlNearestNeighbor', 'RunSelftest']):
        raise ValueError('survey or preload phases differ')
    for row in [rows[i] for i in (1, 2, 3, 5)] + [boot]:
        if len(row['sources']) != len(row['canonical_sources']):
            raise ValueError('observed callback count differs')
        for logical, canonical in zip(row['sources'], row['canonical_sources'], strict=True):
            if survey['callbacks'].get(logical, {}).get('path') != canonical:
                raise ValueError('observed callback mapping differs')
    observed = [rows[i] for i in (1, 2, 3, 5)] + [boot]
    if (request['initial_loaded'] != rows[0]['modules'] or
            request['paths'] != paths.decode().splitlines() or
            request['callbacks'] != [item for row in observed for item in row['sources']] or
            request['canonical_callbacks'] != [item for row in observed for item in row['canonical_sources']]):
        raise ValueError('survey request differs from diagnostic')
    if (set(rows[4]['modules']) - {'boot', 'RunSelftest'} !=
            set(boot['initial_loaded']) - {'boot', 'RunSelftest'}):
        raise ValueError('bootstrap module snapshot differs')
    result = {'preload-initial.json': {'modules': [x for x in rows[0]['modules'] if x != 'boot']},
              'startup.json': {'modules': [x for x in boot['initial_loaded'] if x != 'RunSelftest']},
              'closure.json': {'sources': survey['sources']}}
    return result, paths, rows[0]['modules'], rows[4]['modules'], boot['initial_loaded']


def main():
    if len(sys.argv) != 2:
        raise SystemExit('usage: prepare_loader_authority.py FRESH_OUTPUT_DIR')
    output = Path(sys.argv[1])
    if (not output.is_absolute() or output.parent != ROOT or output.parent.resolve(strict=True) != ROOT or
            not output.name.startswith('cache-fix-loader-authority-') or output.exists() or output.is_symlink()):
        raise ValueError('unsafe output')
    snapshots = {}
    arms = {arm: prepare(arm, snapshots) for arm in PINS}
    if arms['reference'][2:] != arms['candidate'][2:]:
        raise ValueError('arm startup module order differs')
    if any(path.read_bytes() != raw for path, raw in snapshots.items()):
        raise ValueError('loader predecessor changed')
    output.mkdir(mode=0o700)
    manifest = {'arms': {}, 'predecessors': {str(p): sha(raw) for p, raw in snapshots.items()},
                'scope': 'static qualifier/preload map and observed startup; candidate dynamic roots separate'}
    for arm, (data, paths, _, _, _) in arms.items():
        directory = output / arm
        directory.mkdir(mode=0o700)
        files = {name: (json.dumps(value, sort_keys=True, indent=2) + '\n').encode()
                 for name, value in data.items()}
        files['load-paths.txt'] = paths
        for name, raw in files.items():
            with (directory / name).open('xb') as stream:
                stream.write(raw)
        manifest['arms'][arm] = {name: sha(raw) for name, raw in files.items()}
    with (output / 'MANIFEST.json').open('x', encoding='utf-8') as stream:
        json.dump(manifest, stream, sort_keys=True, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
