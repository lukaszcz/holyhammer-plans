#!/usr/bin/env python3
"""Prepare source-only per-arm module stages; never build or launch HOL."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07')
REPO = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task07-cache-exact-worktree')
ORIGINAL = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task03-provider-build-001/src/AI/machine_learning')
BOOT = Path(__file__).resolve().with_name('boot.sml')
GIT = Path('/usr/bin/git')
COMMIT = '75fb0df9c0ae4e1d3131d61b1e0ceaf43ef2a1b9'
PINS = {
    'feature-sml': '2ac0ece89d5c8725da15bad545937065b6e946e56fd08a35a624a0a5bccb731a',
    'feature-sig': 'd0d4eba59bfba6e88d8f0d142413d5b1e0f2169b5c259ee5b4618caa993fce93',
    'candidate-data-sml': '1668a0186f0b62cc1be206375dda47cdc0a2777f066f700e177f6d349d5ba383',
    'candidate-data-sig': 'bb1c2763b71e299e9d7d3e7080efbf52c2f29df3c32fd5bf736706bf0d9166cb',
    'reference-data-sml': 'dfaa91e286febf2ce786f1259dd635d6593dd59bc15b60db4c87ccb077a6ac12',
    'reference-data-sig': '7fb5a5d383484e7693b319e3e1c7eea052766c3fce533a222419fd29c1f9a8c8',
    'knn-sml': 'c5686f634e4179e0f2c3da98576f5f9355341fde6e0fe71edea040e8bf895d46',
    'knn-sig': 'fb55a628cbb559dd0acef71f2b0af2d823c2cbfea4680cd9222eb215ebc033ec',
    'boot': 'cb57a53fe4a04ec861ad4318583111f7fabd1d5f4057527270aa7afdc97b0ff9',
}


def checked(raw, key):
    if hashlib.sha256(raw).hexdigest() != PINS[key]:
        raise ValueError('source differs: ' + key)
    return raw


def git_source(name, key):
    path = 'src/AI/machine_learning/' + name
    raw = subprocess.run([str(GIT), '-C', str(REPO), 'show', COMMIT + ':' + path],
                         check=True, stdout=subprocess.PIPE).stdout
    return checked(raw, key)


def original(name, key):
    path = ORIGINAL / name
    if (ORIGINAL.resolve(strict=True) != ORIGINAL or path.is_symlink() or
            path.resolve(strict=True) != path or not path.is_file()):
        raise ValueError('unsafe original source: ' + name)
    return checked(path.read_bytes(), key)


def snapshots():
    if BOOT.is_symlink() or BOOT.resolve(strict=True) != BOOT:
        raise ValueError('unsafe bootstrap source')
    shared = {'mlFeature.sml': git_source('mlFeature.sml', 'feature-sml'),
              'mlFeature.sig': git_source('mlFeature.sig', 'feature-sig'),
              'mlNearestNeighbor.sml': original('mlNearestNeighbor.sml', 'knn-sml'),
              'mlNearestNeighbor.sig': original('mlNearestNeighbor.sig', 'knn-sig'),
              'boot.sml': checked(BOOT.read_bytes(), 'boot')}
    ref = {**shared,
           'mlThmData.sml': original('mlThmData.sml', 'reference-data-sml'),
           'mlThmData.sig': original('mlThmData.sig', 'reference-data-sig')}
    candidate = {**shared,
                 'mlThmData.sml': git_source('mlThmData.sml', 'candidate-data-sml'),
                 'mlThmData.sig': git_source('mlThmData.sig', 'candidate-data-sig')}
    return {'reference': ref, 'candidate': candidate}


def main():
    if len(sys.argv) != 2:
        raise SystemExit('usage: prepare_modules.py FRESH_OUTPUT_DIR')
    out = Path(sys.argv[1])
    if (not out.is_absolute() or out.parent != ROOT or out.parent.resolve(strict=True) != ROOT or
            not out.name.startswith('cache-fix-module-sources-') or
            out.exists() or out.is_symlink()):
        raise ValueError('unsafe output')
    git_sha = hashlib.sha256(GIT.read_bytes()).hexdigest()
    arms = snapshots()
    if hashlib.sha256(GIT.read_bytes()).hexdigest() != git_sha:
        raise ValueError('git executable changed')
    out.mkdir(mode=0o700)
    manifest = {'candidate_commit': COMMIT, 'git_path': str(GIT), 'git_sha256': git_sha,
                'files': {},
                'scope': 'source bytes only; no build, importer or loader qualification'}
    for arm, files in arms.items():
        directory = out / arm
        directory.mkdir(mode=0o700)
        manifest['files'][arm] = {}
        for name, raw in sorted(files.items()):
            with (directory / name).open('xb') as stream:
                stream.write(raw)
            manifest['files'][arm][name] = hashlib.sha256(raw).hexdigest()
    with (out / 'MANIFEST.json').open('x', encoding='utf-8') as stream:
        json.dump(manifest, stream, sort_keys=True, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
