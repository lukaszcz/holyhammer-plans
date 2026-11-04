#!/usr/bin/env python3
"""Derive a real SML missing-module regression from the exact candidate guard."""
import hashlib
import json
from pathlib import Path
import sys

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07')
NAMES = ('mlFeature', 'mlThmData', 'mlNearestNeighbor', 'Reference', 'TrackedLoad',
         'TieWitness', 'Qualification', 'testutils', 'numLib')


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def derive(entry):
    text = entry.decode()
    start = 'val _ = if List.all (fn name => List.exists (fn x => x = name) (Meta.loaded ()))\n'
    end = 'val _ = task07_load_pinned "hhSlice" "TASK07_SLICE_MODULE"'
    if text.count(start) != 1 or text.count(end) != 1:
        raise ValueError('guard anchors differ')
    guard = start + text.split(start, 1)[1].split(end, 1)[0]
    if any(guard.count('"' + name + '"') != 1 for name in NAMES):
        raise ValueError('guard module set differs')
    guard = guard.replace('(Meta.loaded ())', 'task07_loaded', 1)
    names = ', '.join('"' + name + '"' for name in NAMES)
    fixture = ('fun task07_check task07_loaded = let\n' + guard +
               'in () end\nval task07_all = [' + names + ']\n'
               'val _ = task07_check task07_all\n'
               'val _ = List.app (fn missing =>\n'
               '  let val kept = List.filter (fn name => name <> missing) task07_all\n'
               '      val rejected = (task07_check kept; false) handle Fail _ => true\n'
               '  in if rejected then () else raise Fail ("guard accepted missing " ^ missing) end)\n'
               '  task07_all\n'
               'val _ = let\n'
               '  val path = case OS.Process.getEnv "TASK07_DIAG_BOOTSTRAP" of\n'
               '      SOME x => x | NONE => raise Fail "missing diagnostic output"\n'
               '  val _ = if OS.FileSys.access (path, []) then raise Fail "output exists" else ()\n'
               '  val out = TextIO.openOut path\n'
               '  val sources = rev (!QualificationBootstrap.used)\n'
               '  val row = Reference.object [\n'
               '    ("initial_loaded", Reference.array Reference.quote\n'
               '       QualificationBootstrap.preQualificationLoaded),\n'
               '    ("sources", Reference.array Reference.quote sources),\n'
               '    ("canonical_sources", Reference.array Reference.quote\n'
               '       (map Qualification.canonicalLogical sources))]\n'
               '  in TextIO.output (out, row ^ "\\n"); TextIO.closeOut out end\n'
               'val _ = print "TASK07 protected-module guard cases OK\\n"\n'
               'val _ = print "TASK07 private reference loader typecheck OK\\n"\n')
    return fixture.encode()


def main():
    if len(sys.argv) != 4:
        raise SystemExit('usage: guard_fixture.py ENTRY ENTRY_SHA FRESH_OUTPUT_DIR')
    path, expected, output = Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3])
    if (not path.is_absolute() or path.is_symlink() or path.resolve(strict=True) != path or
            not output.is_absolute() or output.parent != ROOT or
            output.parent.resolve(strict=True) != ROOT or
            not output.name.startswith('cache-fix-guard-fixture-') or
            output.exists() or output.is_symlink()):
        raise ValueError('unsafe input or output')
    entry = path.read_bytes()
    if sha(entry) != expected:
        raise ValueError('candidate entry differs')
    fixture = derive(entry)
    output.mkdir(mode=0o700)
    with (output / 'guard.sml').open('xb') as stream:
        stream.write(fixture)
    with (output / 'MANIFEST.json').open('x', encoding='utf-8') as stream:
        json.dump({'entry_sha256': expected, 'fixture_sha256': sha(fixture),
                   'scope': 'test-only extracted guard; execution required'},
                  stream, sort_keys=True, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
