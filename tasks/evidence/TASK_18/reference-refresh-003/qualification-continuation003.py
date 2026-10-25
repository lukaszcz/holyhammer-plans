#!/usr/bin/env python3
"""Continue after reference-reuse path lookup failed; no native step retry."""
import os
from pathlib import Path

import controller as c
import runtime as r
from preflight003 import EPOCH, BASE, source_check

w = EPOCH / 'work/candidate'
clock = EPOCH / 'runtime/candidate-clock.state'

def command(script='selftest'):
    return [w / 'bin/hol', 'run', '--holstate=' + str(clock),
            '--minheap=4096', '--maxheap=4096', '--gcthreads=1', script]

# Both original native steps passed. Reuse their exact completed receipts;
# the Python failure happened BEFORE reference/lifecycle native launches.
reused = {}
for label, argv in [
    ('neutral-clock-v3', command(str(EPOCH /
         'qualification-sources/clock/selftest'))),
    ('runtime-selftest', command())]:
    root = EPOCH / 'qualification' / label
    start, end = c.load(root / 'started.json'), c.load(root / 'exit.json')
    c.require(end['returncode'] == 0 and
              end['output_sha256'] == c.sha(root / 'output.log') and
              start['inner_argv'] == list(map(str, argv)),
              'completed qualification receipt drift')
    reused[label] = {name: c.sha(root / name) for name in
                     ['started.json', 'exit.json', 'output.log', 'time']}
previous = BASE / 'engineering-001'
r.verify(previous)
identities = {}
for name in ['bin/hol', 'bin/hol.state', 'bin/hol.state0',
             'src/num/termination/numheap']:
    old, new = previous / 'work/candidate' / name, w / name
    c.require(c.sha(old) == c.sha(new), 'ordinary runtime changed')
    identities[str(old)] = c.sha(old)
for old in (previous / 'work/reference-graph').rglob('*'):
    if old.is_file() and old.suffix not in ('.ui', '.uo'):
        name = old.relative_to(previous / 'work/reference-graph')
        c.require(c.sha(old) == c.sha(EPOCH / 'work/reference-graph' / name),
                  'independent reference graph changed')
        identities[str(old)] = c.sha(old)
receipt = previous / 'qualification/pinned-reference-selftest-v2'
end = c.load(receipt / 'exit.json')
c.require(end['returncode'] == 0 and
          end['output_sha256'] == c.sha(receipt / 'output.log'),
          'original ordinary qualification receipt')
for path in receipt.iterdir():
    if path.is_file():
        identities[str(path)] = c.sha(path)
c.put(EPOCH / 'qualification/reference-reuse.json', dict(
    reason='identical ordinary runtime/reference; original native receipt, '
           'not the already-reused engineering-002 label',
    identities=identities, native_relaunched=False))
workflow = EPOCH / 'work/lifecycle'
workflow.mkdir()
(workflow / 'work').mkdir()
os.mkfifo(workflow / 'unread-fifo')
modes = ['empty-save', 'empty-load', 'prover-save', 'load', 'local',
         'failures', 'reset-unsaved', 'load', 'reset-save', 'empty-load', 'skip']
for i, mode in enumerate(modes):
    r.run(EPOCH, 'lifecycle-%02d-%s' % (i, mode), command(),
          w / 'src/holyhammer/lifecycle', dict(
              HH18_MODE=mode, HH18_PATH=str(workflow /
                  ('unread-fifo' if mode == 'skip' else 'checkpoint.delta')),
              HH18_WORK=str(workflow / 'work'), HH18_PROVER='e'))
source_check()
c.put(EPOCH / 'qualification/continuation.json', dict(
    failed_orchestration_log_sha256=c.sha(Path(__file__).parent /
                                          'runtime-qualification-003.log'),
    reused_completed_steps=reused, native_steps_repeated=0,
    original_reference=str(previous), matrix_launched=False))
c.put(EPOCH / 'qualification/complete.json', dict(
    qualified=True, timed_matrix_launched=False,
    reference_heap=str(w / 'bin/hol.state'), candidate_heap=str(clock),
    receipts=r.inventory(EPOCH / 'qualification'),
    frozen_runtime=r.inventory(EPOCH / 'runtime'),
    frozen_candidate=r.inventory(w),
    frozen_reference=r.inventory(EPOCH / 'work/reference-graph')))
print('continued qualification complete; no native retry')
