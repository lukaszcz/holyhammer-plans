#!/usr/bin/env python3
"""Check whether a named raw delta matches generated TDB.find bindings."""
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import sys


def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def read_raw(path, theory):
    result = Counter()
    prefix = theory + 'Theory.'
    with path.open(encoding='utf-8') as stream:
        for line in stream:
            row = json.loads(line)
            if row['kind'] == 'raw' and row['name'].startswith(prefix):
                result[row['name'][len(prefix):]] += 1
    return result


def generated(path):
    return Counter(re.findall(r'TDB\.find "([^"\n]+)"', path.read_text()))


def validate_output(out, inputs, evidence):
    if (not out.is_absolute() or out.exists() or out.is_symlink() or out == evidence or
            not out.is_relative_to(evidence) or out.parent.resolve(strict=True) != out.parent or
            any(out == p.resolve(strict=True) or out.is_relative_to(p.resolve(strict=True)) or
                p.resolve(strict=True).is_relative_to(out) for p in inputs)):
        raise ValueError('unsafe output')


def main():
    if len(sys.argv) != 11:
        raise SystemExit('usage: check_generated_bindings THEORY AUDIT1 SHA AUDIT2 SHA SRC1 SHA SRC2 SHA OUTPUT')
    theory, ap, ah, bp, bh, sp, sh, tp, th, out = sys.argv[1:]
    ap, bp, sp, tp, out = map(Path, (ap, bp, sp, tp, out))
    validate_output(out, (ap, bp, sp, tp), Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07'))
    pins = ((ap, ah), (bp, bh), (sp, sh), (tp, th))
    if any(digest(p) != h for p, h in pins):
        raise ValueError('input differs')
    a, b, s, t = read_raw(ap, theory), read_raw(bp, theory), generated(sp), generated(tp)
    if any(digest(p) != h for p, h in pins):
        raise ValueError('input changed')
    result = {'theory': theory, 'develop_raw_only': sum((a-b).values()),
              'candidate_raw_only': sum((b-a).values()),
              'develop_generated_only': sum((s-t).values()),
              'candidate_generated_only': sum((t-s).values()),
              'develop_only_equal': (a-b) == (s-t),
              'candidate_only_equal': (b-a) == (t-s),
              'develop_only_names': sorted((a-b).elements()),
              'candidate_only_names': sorted((b-a).elements()),
              'scope': ('textual TDB.find regex name-multiset comparison; not a full parser, '
                        'proof of completeness, causality or theorem equality')}
    with out.open('x', encoding='utf-8') as f:
        json.dump(result, f, indent=2, sort_keys=True)
        f.write('\n')


if __name__ == '__main__':
    main()
