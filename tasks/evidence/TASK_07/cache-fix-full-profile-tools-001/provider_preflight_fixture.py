#!/usr/bin/env python3
"""Extract the actual provider-loading block for a one-bool preflight."""
import hashlib
import json
from pathlib import Path
import sys

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07')
DIAGNOSTIC = ROOT / 'cache-fix-composite-tools-001/loader_diagnostic.sml'
DIAGNOSTIC_SHA = 'a37f87925777fb07042ba34ad8d0a584b2f4ca3da1a6ddd433e45799aa763186'
PROVIDERS = ROOT / 'population-work-current-candidate-001/qualification/providers.tsv'
PROVIDERS_SHA = '4208ce98e34b1e6924e8d7730d59dfdeff6808c38eea9cba67c821728d5f2fbe'


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def sml_string(text):
    if any(ord(c) < 32 for c in text):
        raise ValueError('control character in provider path')
    return '"' + text.replace('\\', '\\\\').replace('"', '\\"') + '"'


def derive(entry, providers, diagnostic):
    if sha(providers) != PROVIDERS_SHA or sha(diagnostic) != DIAGNOSTIC_SHA:
        raise ValueError('provider or diagnostic source differs')
    first = providers.decode().splitlines()[0].split('\t')
    if len(first) != 4 or first[0] != 'bool' or first[3] != 'fresh':
        raise ValueError('first provider differs')
    text = entry.decode()
    prelude = 'open HolKernel boolLib aiLib testutils\n'
    if text.count(prelude) != 1:
        raise ValueError('provider entry prelude differs')
    start = 'fun task07_available name directory ='
    end = '\nval _ = List.app task07_load_provider task07_providers'
    if text.count(start) != 1 or text.count(end) != 1:
        raise ValueError('provider block anchors differ')
    block = start + text.split(start, 1)[1].split(end, 1)[0]
    if ('fn item => item = name) task07_initial' not in block or
            'not initial andalso (already orelse Qualification.sourceAllowed' not in block):
        raise ValueError('provider preload guard differs')
    suffix_anchor = b'val _ = let\n  val path = case OS.Process.getEnv "TASK07_DIAG_BOOTSTRAP"'
    if diagnostic.count(suffix_anchor) != 1:
        raise ValueError('diagnostic anchor differs')
    suffix = suffix_anchor + diagnostic.split(suffix_anchor, 1)[1]
    prefix = (prelude + 'val task07_seen = ref (map Qualification.canonicalLogical\n'
              '  (rev (!QualificationBootstrap.used)))\n'
              'val task07_provider_output = TextIO.openOut "/dev/null"\n')
    call = ('\nval _ = if not (List.exists (fn x => x = "boolTheory") task07_initial) andalso\n'
            '  List.exists (fn x => x = "boolTheory") (Meta.loaded ()) then ()\n'
            '  else raise Fail "bool preload boundary differs"\n'
            'val _ = task07_load_provider (' + ', '.join(map(sml_string, first)) + ')\n'
            'val _ = TextIO.closeOut task07_provider_output\n'
            'val _ = print "TASK07 bool preload provider preflight OK\\n"\n')
    return (prefix + block + call).encode() + suffix


def main():
    if len(sys.argv) != 4:
        raise SystemExit('usage: provider_preflight_fixture.py ENTRY ENTRY_SHA FRESH_OUTPUT_DIR')
    entry, expected, out = Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3])
    if (not entry.is_absolute() or entry.is_symlink() or entry.resolve(strict=True) != entry or
            not out.is_absolute() or out.parent != ROOT or out.parent.resolve(strict=True) != ROOT or
            not out.name.startswith('cache-fix-provider-preflight-fixture-') or
            out.exists() or out.is_symlink()):
        raise ValueError('unsafe input or output')
    raw = entry.read_bytes()
    if sha(raw) != expected:
        raise ValueError('entry differs')
    fixture = derive(raw, PROVIDERS.read_bytes(), DIAGNOSTIC.read_bytes())
    out.mkdir(mode=0o700)
    with (out / 'provider.sml').open('xb') as stream:
        stream.write(fixture)
    with (out / 'MANIFEST.json').open('x', encoding='utf-8') as stream:
        json.dump({'entry_sha256': expected, 'providers_sha256': PROVIDERS_SHA,
                   'diagnostic_sha256': DIAGNOSTIC_SHA, 'fixture_sha256': sha(fixture),
                   'scope': 'one-bool source-extracted preflight; no full profile claim'},
                  stream, sort_keys=True, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
