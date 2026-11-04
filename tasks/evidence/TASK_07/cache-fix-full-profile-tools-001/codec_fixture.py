#!/usr/bin/env python3
"""Extract the real SML codec and its roundtrip checks for a tiny preflight."""
import hashlib
import json
from pathlib import Path
import sys

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07')
HERE = Path(__file__).resolve().parent
METRICS_SHA = 'db92b0086e2c424e35ace5eb9f775d9210572f5c1dedbd1f3807825c354df402'
DIAGNOSTIC = ROOT / 'cache-fix-composite-tools-001/loader_diagnostic.sml'
DIAGNOSTIC_SHA = 'a37f87925777fb07042ba34ad8d0a584b2f4ca3da1a6ddd433e45799aa763186'


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def derive(metrics, diagnostic):
    if sha(metrics) != METRICS_SHA or sha(diagnostic) != DIAGNOSTIC_SHA:
        raise ValueError('codec source differs')
    start = b'fun task07_real x = let\n'
    end = b'fun task07_metrics path (weights, rows) = let\n'
    marker = b'val _ = let\n  val path = case OS.Process.getEnv "TASK07_DIAG_BOOTSTRAP"'
    if metrics.count(start) != 1 or metrics.count(end) != 1 or diagnostic.count(marker) != 1:
        raise ValueError('codec or diagnostic anchors differ')
    codec = start + metrics.split(start, 1)[1].split(end, 1)[0]
    suffix = marker + diagnostic.split(marker, 1)[1]
    return codec + b'val _ = print "TASK07 exact real codec preflight OK\\n"\n' + suffix


def main():
    if len(sys.argv) != 2:
        raise SystemExit('usage: codec_fixture.py FRESH_OUTPUT_DIR')
    output = Path(sys.argv[1])
    if (not output.is_absolute() or output.parent != ROOT or output.parent.resolve(strict=True) != ROOT or
            not output.name.startswith('cache-fix-codec-fixture-') or output.exists() or output.is_symlink()):
        raise ValueError('unsafe output')
    metrics, diagnostic = (HERE / 'metrics.sml').read_bytes(), DIAGNOSTIC.read_bytes()
    fixture = derive(metrics, diagnostic)
    output.mkdir(mode=0o700)
    with (output / 'codec.sml').open('xb') as stream:
        stream.write(fixture)
    with (output / 'MANIFEST.json').open('x', encoding='utf-8') as stream:
        json.dump({'metrics_sha256': METRICS_SHA, 'diagnostic_sha256': DIAGNOSTIC_SHA,
                   'fixture_sha256': sha(fixture), 'scope': 'test-only codec source; execution required'},
                  stream, sort_keys=True, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
