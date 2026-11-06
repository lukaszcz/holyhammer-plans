#!/usr/bin/env python3
"""Exercise standard observed HOL REPL and QUse over a PTY."""
import os
from pathlib import Path
import pty
import select
import subprocess
import sys
import time

mode, output_path = sys.argv[1:]
root = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
runtime = root / '.agent-files/task05-integration-002'
cmd = ['bwrap', '--die-with-parent', '--unshare-pid', '--ro-bind', '/', '/',
       '--bind', '/tmp/task16-local-weak-current', str(runtime),
       '--bind', '/tmp/task16-local-weak-tmp', '/tmp', '--proc', '/proc',
       '--dev-bind', '/dev/null', '/dev/null', '--dev-bind', '/dev/urandom',
       '/dev/urandom', '--chdir', str(runtime / 'src/holyhammer/local-db-lineage'),
       str(runtime / 'bin/hol'), '--gcthreads=1', '--maxheap=4096',
       'repl', '--holstate=/tmp/local-db.state']
commands = [
 'val boot = valOf (TheoryReader.bootstrap_seal ExpectedImports.names);',
 'val _ = (LocalReplBridge.boot := SOME boot; GlobalObserver.start boot; '
 'HOL_REPL.observedNamespace := SOME GlobalObserver.namespace; '
 'HOL_REPL.observedBegin := GlobalObserver.begin_command; '
 'HOL_REPL.observedRead := GlobalObserver.read_char; '
 'HOL_REPL.observedEnd := LocalReplBridge.after; '
 'QUse.observedNamespace := SOME GlobalObserver.namespace; '
 'QUse.observedRead := GlobalObserver.read_char; '
 'QUse.observedBoundary := GlobalObserver.boundary; '
 'QUse.observedViolation := GlobalObserver.note_unobserved);',
 'new_theory "LocalLineage";',
 'val _ = LocalReplBridge.request := 1;',
 'val local_saved = save_thm ("local_saved", TRUTH);',
 'QUse.use "local-script.sml";',
 'val _ = LocalReplBridge.request := 2;',
]
if mode == 'load':
    commands += ['Theory.delete_binding "local_saved";',
                 'val local_saved = save_thm ("local_saved", TRUTH);',
                 'val _ = LocalReplBridge.request := 3;']
elif mode != 'save':
    raise ValueError(mode)
env = os.environ.copy()
env['HH_LOCAL_REPL_MODE'] = mode
master, slave = pty.openpty()
proc = subprocess.Popen(cmd, stdin=slave, stdout=slave, stderr=slave,
                        close_fds=True, env=env)
os.close(slave)
out = bytearray()
pending = bytearray()
def prompt():
    deadline = time.monotonic()+60
    while time.monotonic() < deadline:
        p = pending.find(b'\r\n> ')
        if p >= 0:
            del pending[:p+4]
            return
        ready, _, _ = select.select([master], [], [], 0.5)
        if ready:
            data = os.read(master,65536)
            if not data:
                break
            out.extend(data)
            pending.extend(data)
        if proc.poll() is not None:
            break
    raise RuntimeError('REPL prompt missing: ' + str(proc.poll()))
try:
    prompt()
    for line in commands:
        os.write(master,(line+'\n').encode())
        prompt()
    text=out.decode('utf-8','replace')
    required=['REPL_JOURNAL_READY','REPL_LOCAL_LINEAGE_OK']
    if mode=='load': required.append('REPL_REBIND_REJECTED')
    for marker in required:
        if '\r\n'+marker+'\r\n' not in text:
            raise RuntimeError('missing '+marker)
    if 'val script_integer = 3' not in text:
        raise RuntimeError('QUse did not preserve integer binding')
    print(mode+': '+', '.join(required))
finally:
    Path(output_path).write_bytes(out)
    try:
        os.write(master,b'\x04')
        proc.wait(timeout=3)
    except (OSError,subprocess.TimeoutExpired):
        proc.terminate()
        proc.wait(timeout=3)
    os.close(master)
