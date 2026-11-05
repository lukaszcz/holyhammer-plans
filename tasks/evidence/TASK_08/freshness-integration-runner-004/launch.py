#!/usr/bin/env python3
"""One-shot bounded full-probe owner; caller supplies reviewed authority hash."""
import hashlib
import json
import os
import resource
import shutil
import signal
import sys
import threading
import time
import types
from pathlib import Path

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
HERE = Path(__file__).resolve().parent
OUT = ROOT / '.agent-files/tasks/evidence/TASK_08/freshness-integration-run-004'
OWNER = ROOT / '.agent-files/tasks/evidence/TASK_25/mepo-changed-match-006/process-control.py'
OWNER_SHA = '47dc8f5d7f0937ccb9a0aafc5c7c564e9b5522d9280ccc9b86409dd80916c8f9'
CANDIDATE = ROOT / '.agent-files/task08-explicit-fix'
GIB = 1024 ** 3
EXEC_PATH = '/usr/bin:/bin'


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def write(path, data):
    with path.open('x', encoding='utf-8') as out:
        json.dump(data, out, sort_keys=True, indent=2)
        out.write('\n')
        out.flush()
        os.fsync(out.fileno())


def cgroup_snapshot(membership, root):
    lines = [line.split(':', 2)[2] for line in membership.splitlines()
             if line.startswith('0::')]
    controls = []
    unavailable = None
    if len(lines) != 1:
        unavailable = 'unavailable unified cgroup membership'
    else:
        try:
            member = (root / lines[0].lstrip('/')).resolve(strict=True)
            if not member.is_relative_to(root):
                raise ValueError('cgroup path outside mounted hierarchy')
            for parent in (member, *member.parents):
                if not parent.is_relative_to(root):
                    break
                row = {'path': str(parent)}
                for key in ('memory.current', 'memory.max', 'memory.high'):
                    row[key] = (parent / key).read_text().strip()
                current = int(row['memory.current'])
                for key in ('memory.max', 'memory.high'):
                    if row[key] != 'max' and int(row[key]) - current < 2 * GIB:
                        raise ValueError('cgroup memory headroom below 2 GiB: ' + str(parent))
                controls.append(row)
                if parent == root:
                    break
        except (FileNotFoundError, PermissionError) as error:
            unavailable = repr(error)
    return controls, unavailable


def capacity(initial=False):
    mem = {}
    for line in Path('/proc/meminfo').read_text().splitlines():
        fields = line.split()
        if fields[0] == 'MemAvailable:':
            mem['available'] = int(fields[1]) * 1024
    disks = {str(p): shutil.disk_usage(p).free for p in (Path('/tmp'), OUT.parent)}
    limits = {name: resource.getrlimit(getattr(resource, name)) for name in
              ('RLIMIT_AS', 'RLIMIT_DATA', 'RLIMIT_CPU', 'RLIMIT_FSIZE',
               'RLIMIT_NOFILE', 'RLIMIT_NPROC')}
    disk_floor = (12 if initial else 8) * GIB
    if mem.get('available', 0) < 16 * GIB or min(disks.values()) < disk_floor:
        raise ValueError('resource floor not met')
    membership = Path('/proc/self/cgroup').read_text()
    controls, unavailable = cgroup_snapshot(membership, Path('/sys/fs/cgroup'))
    return {'memory': mem, 'free': disks, 'rlimits': limits,
            'cgroup': membership, 'cgroup_controls': controls,
            'cgroup_unavailable': unavailable,
            'wall_ns': time.time_ns(), 'monotonic_ns': time.monotonic_ns()}


def main():
    if len(sys.argv) != 3:
        raise SystemExit('usage: launch.py authority.json authority-sha256')
    OUT.mkdir(mode=0o700, parents=False, exist_ok=False)
    authority = Path(sys.argv[1]).resolve(strict=True)
    if sha(authority) != sys.argv[2]:
        raise ValueError('authority digest differs')
    auth_raw = (HERE / 'authority.py').read_bytes()
    frozen = json.loads(authority.read_bytes())
    matches = [entry for entry in frozen.get('files', [])
               if entry.get('path') == str(HERE / 'authority.py')]
    if len(matches) != 1 or matches[0].get('sha256') != hashlib.sha256(auth_raw).hexdigest():
        raise ValueError('authority module source differs')
    module = types.ModuleType('task07_authority')
    module.__file__ = str(HERE / 'authority.py')
    exec(compile(auth_raw, module.__file__, 'exec'), module.__dict__)
    if module.snapshot() != frozen:
        raise ValueError('source/runtime authority differs')
    owner_raw = OWNER.read_bytes()
    if hashlib.sha256(owner_raw).hexdigest() != OWNER_SHA:
        raise ValueError('owner source differs')
    owner = types.ModuleType('task07_owner')
    owner.__file__ = str(OWNER)
    exec(compile(owner_raw, str(OWNER), 'exec'), owner.__dict__)
    write(OUT / 'PREFLIGHT.json', capacity(initial=True))
    write(OUT / 'STARTED.json', {'authority_sha256': sys.argv[2],
                                 'address_space_limit_bytes_per_process': 8589934592,
                                 'wall_ns': time.time_ns()})
    env = {'PATH': EXEC_PATH, 'HOME': '/tmp', 'LANG': 'C',
           'HOL4_EPROVER_EXECUTABLE': str(module.E),
           'HOL4_Z3_EXECUTABLE': str(module.Z3),
           'TASK07_CLOSURE_SHA': sha(CANDIDATE / 'tools/task04-qualification/loader_closure.py')}
    command = ['/usr/bin/prlimit', '--as=8589934592:8589934592', '--',
               '/usr/bin/unshare', '--user', '--map-root-user', '--mount',
               '/bin/sh', str(HERE / 'run.sh')]
    stop = threading.Event()
    samples, failures = [], []
    def monitor():
        while not stop.wait(1):
            try:
                samples.append(capacity())
            except BaseException as error:
                failures.append(repr(error))
                os.kill(os.getpid(), signal.SIGTERM)
                return
    worker = threading.Thread(target=monitor)
    def started(pid):
        write(OUT / 'PID.json', {'pid': pid})
        worker.start()
    try:
        with (OUT / 'output.log').open('x') as log:
            result = owner.run(command, env, str(ROOT), log, 7200, started)
    finally:
        stop.set()
        if worker.ident is not None:
            worker.join()
    write(OUT / 'OWNER.json', result)
    write(OUT / 'SAMPLES.json', {'samples': samples, 'failures': failures})
    write(OUT / 'POSTCAPACITY.json', capacity())
    if module.snapshot() != frozen:
        raise ValueError('post-run source/runtime authority differs')
    if (failures or result['returncode'] != 0 or result['timeout'] or
            result['interrupted_signal'] is not None or result['error'] is not None or
            not result['group_clean'] or result['surviving_group_after_leader']):
        raise ValueError('execution or ownership failed')
    if not (OUT / 'loader-after.json').is_file():
        raise ValueError('loader check missing')
    log = (OUT / 'output.log').read_text(errors='replace')
    required = ['TASK07 INTEGRATION BUILD START',
                'TASK07 INTEGRATION BUILD FINISHED', 'Hol built successfully.']
    if any(marker not in log for marker in required):
        raise ValueError('integration build marker missing')
    selftest = (OUT / 'selftest.log').read_text(errors='replace')
    for marker in ('ordinary public direct kNN exports exact premises',
                   'ordinary public direct kNN proves a kernel theorem',
                   'HolyHammer routine Phase4 smoke set is complete'):
        if marker not in selftest:
            raise ValueError('candidate selftest marker missing')
    task08_markers = [
        'task08 namespace aliases admit one candidate',
        'task08 resolver preserves aliases and duplicates',
        'task08 namespace rebinding invalidates capture',
        'task08 unknown and removed names fail explicitly',
        'task08 restored signature makes theorem stale',
        'task08 stale ancestor omitted',
        'task08 restore readmits identical theorem binding',
        'task08 bindl refreshes without theory hash change',
        'task08 rebound premise fails before prover handoff',
        'task08 restore removes later DB binding',
        'task08 duplicate save fails',
        'task08 redefinition rejects stale theorem',
        'task08 replacement is ranked for public handoff',
        'task08 public handoff proves current replacement',
        'task08 loaded theory enters current ancestry',
        'task08 namespace survives context restore',
        'task08 reserved name has ambiguous live bindings',
        'task08 reserved DB collision fails safely',
        'task08 reserved namespace collision fails safely',
        'task08 hh_pb rejects unknown explicit name',
        'task08 hh_pb rejects callback rebinding',
        'task08 main_hh rejects unknown explicit name',
        'task08 main_hh rejects callback rebinding',
        'task08 main_hh_lemmas rejects unknown explicit name',
        'task08 main_hh_lemmas rejects callback rebinding',
        'main_hh_lemmas returns scheduler suggestion lemmas',
        'interactive HolyHammer stops after one verified proof',
        'Ran 48 tests',
        'ordinary public direct kNN exports exact premises',
        'ordinary public direct kNN proves a kernel theorem',
        'task08 reference parity: new-theory-loaded',
        'task08 selected bindings are current: new-theory-loaded',
    ]
    if any(marker not in selftest for marker in task08_markers):
        raise ValueError('TASK08 selftest marker missing')
    evidence_file = HERE / 'evidence.py'
    evidence_raw = evidence_file.read_bytes()
    entries = [entry for entry in frozen['files']
               if entry.get('path') == str(evidence_file)]
    if len(entries) != 1 or entries[0]['sha256'] != hashlib.sha256(evidence_raw).hexdigest():
        raise ValueError('evidence checker differs')
    evidence = types.ModuleType('task07_integration_evidence')
    exec(compile(evidence_raw, str(evidence_file), 'exec'), evidence.__dict__)
    hashes = evidence.collect(OUT)
    write(OUT / 'COMPLETED.json', {'authority_sha256': sys.argv[2],
                                   'output_hashes': hashes})


if __name__ == '__main__':
    try:
        main()
    except BaseException as error:
        if OUT.is_dir() and not (OUT / 'FAILED.json').exists():
            write(OUT / 'FAILED.json', {'error': repr(error),
                                        'wall_ns': time.time_ns()})
        raise
