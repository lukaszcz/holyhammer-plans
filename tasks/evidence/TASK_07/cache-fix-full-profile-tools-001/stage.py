#!/usr/bin/env python3
"""Derive test-only profile entries and score sidecars from pinned sources."""
import hashlib
import json
from pathlib import Path
import sys

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07')
HERE = Path(__file__).resolve().parent
BASE = ROOT / 'current-context-stage-proposal-001/candidate.sml'
BASE_SHA = '230488aec83c6baf3371452ad04c7b784f053b2d29784ea1c66ae8dac1099fb9'
KNN = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task03-provider-build-001/src/AI/machine_learning/mlNearestNeighbor.sml')
KNN_SHA = 'c5686f634e4179e0f2c3da98576f5f9355341fde6e0fe71edea040e8bf895d46'
METRICS_SHA = 'db92b0086e2c424e35ace5eb9f775d9210572f5c1dedbd1f3807825c354df402'


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def derive_score(raw):
    if digest(raw) != KNN_SHA:
        raise ValueError('original score source differs')
    text = raw.decode()
    start = 'fun knn_dist symweight feao feap ='
    end = '\nfun knn_sortu'
    if text.count(start) != 1 or text.count(end) != 1:
        raise ValueError('original score anchors differ')
    body = start + text.split(start, 1)[1].split(end, 1)[0]
    for old, new, number in [('fun knn_dist ', 'fun task07_score ', 1),
                             ('inter_time', 'task07_inter_time', 1),
                             ('dfind_time', 'task07_dfind_time', 1),
                             ('sum_time', 'task07_sum_time', 1),
                             ('ERR "knn_dist"', 'task07_ERR "knn_dist"', 1)]:
        if body.count(old) != number:
            raise ValueError('score transform differs: ' + old)
        body = body.replace(old, new)
    return ('val task07_inter_time = ref 0.0\nval task07_dfind_time = ref 0.0\n'
            'val task07_sum_time = ref 0.0\n'
            'val task07_ERR = mk_HOL_ERR "mlNearestNeighbor"\n' + body).encode()


def provider_preload_transform(text):
    initial = ('val initial = List.exists (fn item => item = name)\n'
               '      QualificationBootstrap.preQualificationLoaded')
    source = ('val _ = if Qualification.sourceAllowed\n'
              '      (initial, !task07_seen, Qualification.physical source) then ()')
    if text.count(initial) != 1 or text.count(source) != 1:
        raise ValueError('provider preload anchors differ')
    text = text.replace(initial,
        'val initial = List.exists (fn item => item = name) task07_initial', 1)
    return text.replace(source,
        'val _ = if not initial andalso (already orelse Qualification.sourceAllowed\n'
        '      (initial, !task07_seen, Qualification.physical source)) then ()', 1)


def derive_entry(base, knn, metrics):
    if digest(base) != BASE_SHA:
        raise ValueError('profile entry differs')
    text = provider_preload_transform(base.decode())
    before = 'val reference = mlThmData.create_thmdata ()'
    after = 'val (direct, _, _) = hhDirectKnn.capture ()'
    dynamic = 'val _ = task07_load_pinned "hhSlice" "TASK07_SLICE_MODULE"'
    if text.count(before) != 1 or text.count(after) != 1 or text.count(dynamic) != 1:
        raise ValueError('profile anchors differ')
    code = derive_score(knn).decode()
    text = text.replace(before, code + '\n' +
        'val _ = mlFeature.clean_goalsubfea_cache ()\n'
        'val _ = mlThmData.clean_create_thmdata_cache ()\n' + before, 1)
    text = text.replace(after, after + '\n' + metrics.decode(), 1)
    guard = ('val _ = if List.all (fn name => List.exists (fn x => x = name) (Meta.loaded ()))\n'
             '  ["mlFeature", "mlThmData", "mlNearestNeighbor", "Reference",\n'
             '   "TrackedLoad", "TieWitness", "Qualification", "testutils", "numLib"]\n'
             '  then () else raise Fail "protected module missing before dynamic loads"\n')
    text = text.replace(dynamic, guard + dynamic, 1)
    return text.encode()


def main():
    if len(sys.argv) != 4:
        raise SystemExit('usage: stage.py METRICS_SHA EXPECTED_KNN_SHA FRESH_DIR')
    metrics_sha, knn_sha, output = sys.argv[1:]
    output = Path(output)
    if (knn_sha != KNN_SHA or metrics_sha != METRICS_SHA or
            not output.is_absolute() or output.parent != ROOT or
            output.parent.resolve(strict=True) != output.parent or
            not output.name.startswith('cache-fix-profile-stage-') or
            output.exists() or output.is_symlink()):
        raise ValueError('unsafe staging path or score pin')
    base, knn, metrics = BASE.read_bytes(), KNN.read_bytes(), (HERE / 'metrics.sml').read_bytes()
    if digest(metrics) != metrics_sha:
        raise ValueError('metrics source differs')
    result = derive_entry(base, knn, metrics)
    manifest = {'inputs': {'base_sha256': BASE_SHA, 'knn_sha256': KNN_SHA,
                           'metrics_sha256': metrics_sha},
                'outputs': {'develop.sml': digest(result), 'candidate.sml': digest(result)},
                'scope': 'same test entry; original versus repaired theorem-data arm'}
    output.mkdir(mode=0o700)
    for name in ('develop.sml', 'candidate.sml'):
        with (output / name).open('xb') as stream:
            stream.write(result)
    with (output / 'MANIFEST.json').open('x') as stream:
        json.dump(manifest, stream, indent=2, sort_keys=True)
        stream.write('\n')


if __name__ == '__main__':
    main()
