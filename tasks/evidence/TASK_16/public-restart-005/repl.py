#!/usr/bin/env python3
"""Two fresh real HOL REPL processes, driven by a PTY, with a trusted fixture."""
import os
from pathlib import Path
import pty
import select
import subprocess
import sys
import time

mode, target = sys.argv[1:]
root = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
runtime = root / '.agent-files/task05-integration-002'
staged = Path('/tmp/task16-public-current')
scratch = Path('/tmp/task16-public-current-tmp')
cmd = ['bwrap', '--die-with-parent', '--unshare-pid', '--ro-bind', '/', '/',
       '--bind', str(staged), str(runtime), '--bind', str(scratch), '/tmp',
       '--proc', '/proc', '--dev-bind', '/dev/null', '/dev/null',
       '--dev-bind', '/dev/urandom', '/dev/urandom', '--chdir',
       str(runtime / 'src/holyhammer/public-restart-prototype'),
       str(runtime / 'bin/hol'), '--gcthreads=1', '--maxheap=4096',
       'repl', '--holstate=/tmp/public-restart.state']
commands = [
    'val boot = valOf (TheoryReader.bootstrap_seal ExpectedImports.names);',
    'val _ = (GlobalObserver.start boot; '
    'HOL_REPL.observedNamespace := SOME GlobalObserver.namespace; '
    'HOL_REPL.observedRead := GlobalObserver.read_char; '
    'HOL_REPL.observedEnd := GlobalPublicFixture.after; '
    'HOL_REPL.observedBegin := GlobalObserver.begin_command; '
    'QUse.observedNamespace := SOME GlobalObserver.namespace; '
    'QUse.observedRead := GlobalObserver.read_char; '
    'QUse.observedBoundary := GlobalObserver.boundary; '
    'QUse.observedViolation := GlobalObserver.note_unobserved);',
    'new_theory "PublicRestart";',
    'QUse.use "observed-script.sml";',
    'val task16_pair_a = 4; val task16_pair_b = 5;',
    'val task16_global_observation = LIST_CONJ '
    '[arithmeticTheory.ADD1, arithmeticTheory.ADD_COMM];',
    'val cap = holyHammer.hh_learning_capture ();',
]
if mode == 'save':
    commands.extend([
        'val _ = case #outcome (holyHammer.hh_observe_saved cap '
        '"namespace_tagTheory.task16_global_observation" '
        'task16_global_observation) of hhLearnDelta.Accepted => '
        'print "PUBLIC_OBSERVATION_ACCEPTED\\n" '
        '| _ => raise Fail "public observation rejected";',
        'val _ = GlobalPublicFixture.request := 1;',
    ])
elif mode == 'load':
    commands.extend([
        'val _ = GlobalPublicFixture.request := 2;',
        'val task16_global_observation = TRUTH;',
        'val _ = GlobalPublicFixture.request := 3;',
    ])
else:
    raise ValueError(mode)
master, slave = pty.openpty()
process = subprocess.Popen(cmd, stdin=slave, stdout=slave, stderr=slave,
                           close_fds=True)
os.close(slave)
output = bytearray()
pending = bytearray()
def prompt():
    deadline = time.monotonic() + 240
    while time.monotonic() < deadline:
        marker = pending.find(b'\r\n> ')
        if marker >= 0:
            del pending[:marker + 4]
            return
        ready, _, _ = select.select([master], [], [], 0.5)
        if ready:
            data = os.read(master, 65536)
            if not data:
                break
            pending.extend(data)
            output.extend(data)
        if process.poll() is not None:
            break
    raise RuntimeError('REPL prompt missing; exit=' + str(process.poll()))
try:
    prompt()
    for line in commands:
        os.write(master, (line + '\n').encode())
        prompt()
    text = output.decode('utf-8', 'replace')
    markers = (['PUBLIC_OBSERVATION_ACCEPTED', 'PUBLIC_SAVE_ACTIVE=1']
               if mode == 'save' else
               ['PUBLIC_RESTORE_ACTIVE=1', 'REBOUND_REJECTED'])
    if 'val task16_pair_a = 4' not in text or 'val task16_pair_b = 5' not in text:
        raise RuntimeError('multiple commands did not execute')
    for marker in markers:
        if ('\r\n' + marker + '\r\n') not in text:
            raise RuntimeError('missing result ' + marker)
    print(mode + ': ' + ', '.join(markers))
finally:
    Path(target).write_bytes(output)
    try:
        os.write(master, b'\x04')
        process.wait(timeout=3)
    except (OSError, subprocess.TimeoutExpired):
        process.terminate()
        process.wait(timeout=3)
    os.close(master)
