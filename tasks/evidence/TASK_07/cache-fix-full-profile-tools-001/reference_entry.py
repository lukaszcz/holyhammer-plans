#!/usr/bin/env python3
"""Derive the reference-only current-profile entry; no HOL execution."""
import hashlib
import json
from pathlib import Path
import sys
import types

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07')
HERE = Path(__file__).resolve().parent
BASE = ROOT / 'direct-reference-stage-010/develop.sml'
BASE_SHA = '17d875da0367b864a7aceca908ed2477524b6ff19c6c83df29cd6e6c6d61249a'
STAGE_SHA = '4274844b3b1bd9bee07b85f45f4fd84a72aa42fa5f0271cd2927778cd3d68c52'
METRICS_SHA = 'db92b0086e2c424e35ace5eb9f775d9210572f5c1dedbd1f3807825c354df402'


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def derive(base, knn, metrics, score, provider_transform):
    if sha(base) != BASE_SHA or sha(metrics) != METRICS_SHA:
        raise ValueError('reference entry or metrics source differs')
    text = provider_transform(base.decode())
    before = 'val data = mlThmData.create_thmdata ()'
    if text.count(before) != 1:
        raise ValueError('reference data anchor differs')
    reference_line = 'val _ = task07_metrics (env "TASK07_REFERENCE_METRICS") reference'
    direct_line = 'val _ = task07_metrics (env "TASK07_DIRECT_METRICS") direct\n'
    metric_text = metrics.decode()
    if metric_text.count(reference_line) != 1 or metric_text.count(direct_line) != 1:
        raise ValueError('metric anchors differ')
    metric_text = metric_text.replace(reference_line, reference_line.replace(' reference', ' data'), 1)
    metric_text = metric_text.replace(direct_line, '', 1)
    code = score(knn).decode()
    insertion = (code + '\nval _ = mlFeature.clean_goalsubfea_cache ()\n'
                 'val _ = mlThmData.clean_create_thmdata_cache ()\n' + before + '\n' + metric_text)
    return text.replace(before, insertion, 1).encode()


def main():
    if len(sys.argv) != 2:
        raise SystemExit('usage: reference_entry.py FRESH_OUTPUT_DIR')
    output = Path(sys.argv[1])
    if (not output.is_absolute() or output.parent != ROOT or output.parent.resolve(strict=True) != ROOT or
            not output.name.startswith('cache-fix-reference-entry-') or output.exists() or output.is_symlink()):
        raise ValueError('unsafe output')
    stage_path = HERE / 'stage.py'
    stage_raw = stage_path.read_bytes()
    if sha(stage_raw) != STAGE_SHA:
        raise ValueError('score derivation source differs')
    stage = types.ModuleType('task07_score_derivation')
    stage.__file__ = str(stage_path)
    exec(compile(stage_raw, str(stage_path), 'exec'), stage.__dict__)
    base, knn, metrics = BASE.read_bytes(), stage.KNN.read_bytes(), (HERE / 'metrics.sml').read_bytes()
    entry = derive(base, knn, metrics, stage.derive_score, stage.provider_preload_transform)
    output.mkdir(mode=0o700)
    with (output / 'reference.sml').open('xb') as stream:
        stream.write(entry)
    with (output / 'MANIFEST.json').open('x', encoding='utf-8') as stream:
        json.dump({'base_sha256': BASE_SHA, 'stage_sha256': STAGE_SHA,
                   'knn_sha256': sha(knn), 'metrics_sha256': METRICS_SHA,
                   'reference_sha256': sha(entry),
                   'scope': 'test-only source derivation; no build or loader evidence'},
                  stream, sort_keys=True, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
