#!/usr/bin/env python3
"""Four serial actual-public-operation samples; no matrix or ratio gate."""
from pathlib import Path
import re
import shutil

import controller as c
import runtime as r
import semantics as s
from preflight003 import EPOCH, PREP

w = EPOCH / 'work/candidate'
out = EPOCH / 'qualification-sources/public-operations'
out.mkdir()
original = w / 'src/holyhammer/lifecycle/measure.sml'
text = original.read_text()
for old, new in [
    ('"/tmp/holyhammer-task04-evidence/natural-plan-v5/paths.txt"',
     '(env "HH18_PATHS")'),
    ('"/tmp/holyhammer-task04-evidence/natural-plan-v5/theories.txt"',
     '(env "HH18_THEORIES")')]:
    c.require(text.count(old) == 1, 'public measurement relocation')
    text = text.replace(old, new)
(out / 'selftest.sml').write_text('open boolTheory;\n' + text)
helper = r.REFERENCE / 'drivers/reference/Reference.sml'
shutil.copyfile(helper, out / 'Reference.sml')
objects = out / '.hol/objs'
objects.mkdir(parents=True)
for name in ['selftest', 'Reference']:
    (objects / (name + '.ui')).write_bytes(b'')
    (objects / (name + '.uo')).write_text(
        str(w / 'sigobj/testutils') + '\n' + str(out / (name + '.sml')) + '\n')
manifest = s.verify_preparation(PREP)
work = EPOCH / 'work/public-operations'
work.mkdir()
c.put(work / 'plan.json', dict(
    original_measurement_sha256=c.sha(original),
    relocated_measurement_sha256=c.sha(out / 'selftest.sml'),
    helper_sha256=c.sha(helper), methods=['mesh'],
    states=s.STATES, parent='actual current code-only image',
    purpose='bounded load/update/save/reset/reload; not per-goal warm gate',
    relocated_input_paths_only=True, default_bool_namespace=True,
    timed_matrix_launched=False))
for state, n in s.STATES.items():
    r.verify(EPOCH)
    r.run(EPOCH, 'public-operations-' + state,
          [w / 'bin/hol', 'run', '--holstate=' + str(EPOCH /
             'runtime/candidate-clock.state'), '--minheap=4096',
           '--maxheap=4096', '--gcthreads=1', 'selftest'], out,
          dict(HH18_METHOD='mesh', HH18_N=str(n),
               HH18_INPUT=str(EPOCH / 'inputs' / (state + '.delta')),
               HH18_OUTPUT=str(work / (state + '.delta')),
               HH18_GOALS=str(EPOCH / 'inputs/goals.tsv'),
               HH18_THEORIES=str(EPOCH / 'inputs/theories.txt'),
               HH18_PATHS=manifest['native']['paths']))
    print(state, 'bounded public operations complete', flush=True)
