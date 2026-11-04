#!/usr/bin/env python3
"""Exclusive, source-bound TASK05 configure/build stages; no benchmark."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import resource
import re
import shutil
import signal
import stat
import subprocess
import sys
import threading
import time
import types

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
WORKTREE = ROOT / '.agent-files/task05-integration-002'
EVIDENCE = ROOT / '.agent-files/tasks/evidence/TASK_05/z3style-run-001'
OWNER = ROOT / '.agent-files/tasks/evidence/TASK_25/mepo-changed-match-006/process-control.py'
OWNER_SHA = '47dc8f5d7f0937ccb9a0aafc5c7c564e9b5522d9280ccc9b86409dd80916c8f9'
COMMIT = '3b5e9f676e8a7be99b7949742cd4ece7497cd873'
TREE = '0944212671fb6efda750550bf1fd4a3359f0f323'
E_PROVER = Path('/home/lukasz/.hol4/hammer/provers/e-3.2/arm64-linux/eprover')
Z_PROVER = Path('/home/lukasz/.local/bin/z3_tptp-4.11.2')
GIB = 1024 ** 3
INTERVAL = 1.0
LOG_LIMIT = 512 * 1024 ** 2


def digest(path):
    h = hashlib.sha256()
    with open(path, 'rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(chunk)
    return h.hexdigest()


def write_json(path, value):
    with path.open('x', encoding='utf-8') as stream:
        json.dump(value, stream, sort_keys=True, indent=2)
        stream.write('\n')
        stream.flush()
        os.fsync(stream.fileno())


def git(*args):
    return subprocess.check_output(['/usr/bin/git', '-C', str(WORKTREE), *args],
                                   env={'PATH': '/usr/bin:/bin', 'LC_ALL': 'C',
                                        'GIT_CONFIG_NOSYSTEM': '1',
                                        'GIT_CONFIG_GLOBAL': '/dev/null',
                                        'GIT_OPTIONAL_LOCKS': '0'})


def source_state(allow_ignored):
    if git('rev-parse', 'HEAD').strip().decode() != COMMIT:
        raise ValueError('source commit drift')
    if git('rev-parse', 'HEAD^{tree}').strip().decode() != TREE:
        raise ValueError('source tree drift')
    if git('status', '--porcelain=v1', '--untracked-files=all') != b'?? src/holyhammer/hhMonotonic.so\n':
        raise ValueError('tracked or untracked source drift')
    ignored = git('ls-files', '--others', '--ignored', '--exclude-standard', '-z')
    # Continuation reuses reviewed post-failure generated inputs.
    # verify_continuation checks their full frozen inventory before launch.
    return {'commit': COMMIT, 'tree': TREE,
            'ignored_paths_sha256': hashlib.sha256(ignored).hexdigest(),
            'ignored_paths_count': len([x for x in ignored.split(b'\0') if x])}


def source_authority():
    """Rehash every tracked file against the immutable Git index/blob IDs."""
    records = git('ls-files', '--stage', '-z').split(b'\0')
    entries = []
    for record in records:
        if not record:
            continue
        metadata, raw_path = record.split(b'\t', 1)
        mode, expected, stage = metadata.decode('ascii').split()
        if stage != '0' or mode not in ('100644', '100755', '120000'):
            raise ValueError('unsupported index entry')
        path = WORKTREE / os.fsdecode(raw_path)
        st = path.lstat()
        if mode == '120000':
            if not stat.S_ISLNK(st.st_mode):
                raise ValueError('tracked symlink changed: ' + str(path))
            data = os.fsencode(os.readlink(path))
        else:
            if not stat.S_ISREG(st.st_mode) or bool(st.st_mode & 0o111) != (mode == '100755'):
                raise ValueError('tracked file type/mode changed: ' + str(path))
            data = path.read_bytes()
        actual = hashlib.sha1(b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest()
        if actual != expected:
            raise ValueError('tracked source changed: ' + str(path))
        entries.append(record)
    if git('diff', '--cached', '--quiet'):
        raise ValueError('index drift')
    material = b'\0'.join(entries)
    return {'count': len(entries), 'index_sha256': hashlib.sha256(material).hexdigest()}


def generated_inventory():
    entries = {}
    for raw in git('ls-files', '--others', '--ignored', '--exclude-standard', '-z').split(b'\0'):
        if not raw:
            continue
        name = os.fsdecode(raw)
        path = WORKTREE / name
        info = path.lstat()
        if stat.S_ISLNK(info.st_mode):
            target = str(path.resolve(strict=True))
            if not Path(target).is_relative_to(WORKTREE):
                raise ValueError('generated symlink escapes worktree: ' + name)
            entries[name] = {'kind': 'symlink', 'target': os.readlink(path),
                             'resolved': target}
        elif stat.S_ISREG(info.st_mode):
            entries[name] = {'kind': 'file', 'sha256': digest(path),
                             'size': info.st_size, 'mode': stat.S_IMODE(info.st_mode)}
        else:
            raise ValueError('unsupported generated file: ' + name)
    return entries


def bootstrap_identities(stage):
    values = {}
    names = ['bin/build', 'bin/Holmake', 'bin/hol']
    if stage == 'integration':
        names += ['bin/hol.state0', 'bin/hol.state.min', 'bin/hol.state']
    for name in names:
        path = WORKTREE / name
        resolved = path.resolve(strict=True)
        if not resolved.is_relative_to(WORKTREE) or not resolved.is_file():
            raise ValueError('invalid bootstrap path: ' + name)
        values[name] = {'resolved': str(resolved), 'sha256': digest(resolved)}
    return values


def capacity(stage, initial):
    disk = os.statvfs(WORKTREE)
    disk_bytes = disk.f_bavail * disk.f_frsize
    memory = {}
    for line in Path('/proc/meminfo').read_text().splitlines():
        name, _, tail = line.partition(':')
        if name == 'MemAvailable':
            memory['available'] = int(tail.split()[0]) * 1024
    if 'available' not in memory:
        raise ValueError('MemAvailable unavailable')
    cgroup = Path('/sys/fs/cgroup') / Path(
        Path('/proc/self/cgroup').read_text().strip().split('::', 1)[1].lstrip('/'))
    controls = []
    while True:
        row = {'path': str(cgroup)}
        for name in ('memory.max', 'memory.high', 'memory.current', 'cpu.max'):
            path = cgroup / name
            try:
                row[name] = path.read_text().strip()
            except FileNotFoundError:
                if cgroup != Path('/sys/fs/cgroup'):
                    raise ValueError('visible cgroup control missing: ' + str(path))
                row[name] = None
        if row['memory.max'] not in (None, 'max'):
            if row['memory.current'] in (None, 'max'):
                raise ValueError('finite cgroup without current usage')
            row['headroom'] = int(row['memory.max']) - int(row['memory.current'])
            if row['headroom'] < (8 if initial else 4) * GIB:
                raise ValueError('cgroup headroom breached')
        controls.append(row)
        if cgroup == Path('/sys/fs/cgroup'):
            break
        cgroup = cgroup.parent
    limits = {name: resource.getrlimit(getattr(resource, name)) for name in
              ('RLIMIT_AS', 'RLIMIT_DATA', 'RLIMIT_NOFILE', 'RLIMIT_NPROC')}
    for name in ('RLIMIT_AS', 'RLIMIT_DATA'):
        soft = limits[name][0]
        if soft != resource.RLIM_INFINITY and soft < 8 * GIB:
            raise ValueError(name + ' below minimum')
    for name, floor in (('RLIMIT_NOFILE', 256), ('RLIMIT_NPROC', 128)):
        soft = limits[name][0]
        if soft != resource.RLIM_INFINITY and soft < floor:
            raise ValueError(name + ' below minimum')
    if disk_bytes < (50 if initial else 20) * GIB:
        raise ValueError('available disk reserve breached')
    if memory['available'] < (16 if initial else 8) * GIB:
        raise ValueError('available memory reserve breached')
    return {'stage': stage, 'initial': initial, 'disk_available': disk_bytes,
            'memory_available': memory['available'], 'cgroups': controls,
            'rlimits': limits, 'wall_ns': time.time_ns(),
            'monotonic_ns': time.monotonic_ns()}


def owner_module(expected):
    raw = OWNER.read_bytes()
    if hashlib.sha256(raw).hexdigest() != expected or expected != OWNER_SHA:
        raise ValueError('owner source drift')
    owner = types.ModuleType('task05_owner')
    owner.__file__ = str(OWNER)
    exec(compile(raw, str(OWNER), 'exec'), owner.__dict__)
    return owner


def clean(result):
    return (result['returncode'] == 0 and not result['timeout'] and
            result['interrupted_signal'] is None and result['error'] is None and
            result['group_clean'] is True and
            result['surviving_group_after_leader'] is False and
            result['observed_live_or_unknown_descendants'] == [] and
            result['clock_monitor']['stable'] is True)


def execution_env():
    return {'PATH': '/usr/local/bin:/usr/bin:/bin', 'LC_ALL': 'C', 'TZ': 'UTC',
            'HOME': os.environ.get('HOME', '/nonexistent'),
            'GIT_CONFIG_NOSYSTEM': '1', 'GIT_CONFIG_GLOBAL': '/dev/null',
            'GIT_OPTIONAL_LOCKS': '0', 'HOLDIR': str(WORKTREE),
            'HOL4_EPROVER_EXECUTABLE': str(E_PROVER),
            'HOL4_Z3_EXECUTABLE': str(Z_PROVER)}


def tool_identities():
    env_path = '/usr/local/bin:/usr/bin:/bin'
    env = {'PATH': env_path, 'LC_ALL': 'C'}
    paths = {}
    for name in ('poly', 'cc', 'ld', 'git', 'sh', 'bash', 'python3', 'ldd'):
        path = shutil.which(name, path=env_path)
        if path is None:
            raise ValueError('missing tool ' + name)
        paths[name] = path
    paths['python3'] = '/usr/bin/python3'
    paths['eprover'] = str(E_PROVER)
    paths['z3_tptp'] = str(Z_PROVER)
    if str(Path(sys.executable).resolve(strict=True)) != str(Path('/usr/bin/python3').resolve(strict=True)):
        raise ValueError('runner requires the reviewed system Python')
    for name in ('cc1', 'collect2', 'as'):
        output = subprocess.check_output([paths['cc'], '-print-prog-name=' + name],
                                         env=env, text=True).strip()
        path = output if os.path.isabs(output) else shutil.which(output, path=env_path)
        if not path:
            raise ValueError('missing compiler component ' + name)
        paths[name] = path
    values = {}
    for name, path in paths.items():
        resolved = str(Path(path).resolve(strict=True))
        item = {'path': path, 'resolved': resolved, 'sha256': digest(resolved)}
        result = subprocess.run([paths['ldd'], resolved], env=env,
                                capture_output=True, text=True, timeout=30)
        output = result.stdout + result.stderr
        if result.returncode != 0:
            if 'not a dynamic executable' not in output and 'statically linked' not in output:
                raise ValueError('dynamic dependency scan failed for ' + name)
            dependencies = []
        else:
            if 'not found' in output:
                raise ValueError('unresolved dynamic dependency for ' + name)
            dependencies = sorted(set(re.findall(r'(/[^\s()]+)', output)))
        item['dynamic'] = {str(Path(dep).resolve(strict=True)):
                           digest(Path(dep).resolve(strict=True))
                           for dep in dependencies}
        values[name] = item
    return values


def run_owned(owner, stage, command, env, directory, timeout):
    stop = threading.Event()
    failures = []
    samples = []
    monitor_threads = []
    interrupted = []
    previous = signal.signal(signal.SIGTERM, lambda sig, frame: interrupted.append(sig))
    log_path = directory / 'output.log'
    def monitor():
        while not stop.wait(INTERVAL):
            try:
                samples.append(capacity(stage, False))
                if log_path.stat().st_size > LOG_LIMIT:
                    raise ValueError('log threshold breached')
            except BaseException as exc:
                failures.append(repr(exc))
                os.kill(os.getpid(), signal.SIGTERM)
                return
    def started(pid):
        write_json(directory / 'PID.json', {'pid': pid, 'wall_ns': time.time_ns()})
        worker = threading.Thread(target=monitor, daemon=False)
        monitor_threads.append(worker)
        worker.start()
    try:
        with log_path.open('x') as log:
            result = owner.run(command, env, str(WORKTREE), log, timeout, started)
    finally:
        stop.set()
        for thread in monitor_threads:
            thread.join()
        signal.signal(signal.SIGTERM, previous)
    write_json(directory / 'SAMPLES.json', {'samples': samples, 'failures': failures,
                                            'late_signals': interrupted})
    write_json(directory / 'EXIT.json', result)
    if failures or interrupted or not clean(result):
        raise ValueError('owner, resource or cleanup failure')
    capacity(stage, False)
    if log_path.stat().st_size > LOG_LIMIT:
        raise ValueError('final log threshold breached')
    return result


def verify_configure(completed_sha256, authority_sha256):
    previous = EVIDENCE / 'configure' / 'COMPLETED.json'
    if not previous.is_file() or not completed_sha256:
        raise ValueError('configure completion hash required')
    prior_raw = previous.read_bytes()
    if hashlib.sha256(prior_raw).hexdigest() != completed_sha256:
        raise ValueError('configure completion differs')
    prior = json.loads(prior_raw)
    if prior['authority_sha256'] != authority_sha256:
        raise ValueError('configure authority differs')
    expected_receipts = {'STARTED.json', 'PREFLIGHT.json', 'RECHECK.json',
                         'PID.json', 'output.log', 'SAMPLES.json', 'EXIT.json',
                         'GENERATED.json'}
    if set(prior['receipts']) != expected_receipts:
        raise ValueError('configure receipt set differs')
    for name, expected in prior['receipts'].items():
        path = EVIDENCE / 'configure' / name
        if path.is_symlink() or digest(path) != expected:
            raise ValueError('configure receipt drift: ' + name)
    exit_receipt = json.loads((EVIDENCE / 'configure' / 'EXIT.json').read_bytes())
    if not clean(exit_receipt):
        raise ValueError('configure owner receipt is not clean')
    inventory = EVIDENCE / 'configure' / 'GENERATED.json'
    inventory_raw = inventory.read_bytes()
    if hashlib.sha256(inventory_raw).hexdigest() != prior['generated_sha256']:
        raise ValueError('configure inventory receipt differs')
    if generated_inventory() != json.loads(inventory_raw):
        raise ValueError('configured generated files drifted')
    if bootstrap_identities('configure') != prior['bootstrap']:
        raise ValueError('configured bootstrap identities drifted')
    return {'completed_sha256': completed_sha256,
            'generated_sha256': prior['generated_sha256'],
            'bootstrap': prior['bootstrap']}


def verify_e(frozen):
    e_info = frozen['e_runtime']; e_stat = E_PROVER.lstat()
    e_tools = tool_identities()['eprover']
    if (not stat.S_ISREG(e_stat.st_mode) or E_PROVER.is_symlink() or
        stat.S_IMODE(e_stat.st_mode) != e_info['mode'] or
        e_tools != {k:e_info[k] for k in ('path','resolved','sha256','dynamic')}):
        raise ValueError('E executable or native dependencies drift')
    z_info = frozen['z_runtime']; z_stat = Z_PROVER.lstat()
    z_tools = tool_identities()['z3_tptp']
    if (not stat.S_ISREG(z_stat.st_mode) or Z_PROVER.is_symlink() or
        stat.S_IMODE(z_stat.st_mode) != z_info['mode'] or
        z_tools != {k:z_info[k] for k in ('path','resolved','sha256','dynamic')}):
        raise ValueError('Z3 executable or native dependencies drift')
    for config in (Path(execution_env()['HOME']) / '.hol4/hammer/config',
                   WORKTREE / 'etc/hammer-config'):
        if config.exists() or config.is_symlink():
            raise ValueError('configuration may override selected E: ' + str(config))


def verify_continuation():
    directory = ROOT / '.agent-files/tasks/evidence/TASK_05/z3style-finalinput-001'
    input_path = directory / 'INPUT.json'
    expected = '4165c526ef49cae623ce9aaff5a2eb52fa9aef9fd9b8e854c8274c8afda14f2f'
    if digest(input_path) != expected:
        raise ValueError('input snapshot drift')
    frozen = json.loads(input_path.read_bytes())
    receipt = ROOT / '.agent-files/tasks/evidence/TASK_05/z3-invalidation-001'
    if digest(receipt / 'COMPLETED.json') != 'c8153c67a5afbcaf121211d0e80ae73d832ed18d5c4bf06dd6c723d77709a712':
        raise ValueError('invalidation completion drift')
    if digest(receipt / 'PRESERVED.json') != 'ae61079b4c0a53220a63bbc5d0c0997968b9d805fe86dac6a4ff281a79f28d51':
        raise ValueError('preservation receipt drift')
    completed = json.loads((receipt / 'COMPLETED.json').read_bytes())
    names = ['selftest.log']
    preserved_only = ['.hol/logs/selftest.log']
    if completed != {'removed': names}:
        raise ValueError('invalidation receipt differs')
    generated = dict(frozen['generated'])
    prior_path = ROOT / '.agent-files/tasks/evidence/TASK_05/z3-input-001/INPUT.json'
    if digest(prior_path) != 'aaf93e77de5fd29e32ab041e600d15a3e05e51aacc93ffe0e83bb8c89415abc8':
        raise ValueError('prior snapshot drift')
    prior = json.loads(prior_path.read_bytes())
    for index, name in enumerate(names):
        item = prior['generated']['src/holyhammer/' + name]
        if digest(receipt / ('original-%02d' % index)) != item['sha256']:
            raise ValueError('preserved descriptor differs')
    for index, name in enumerate(preserved_only, start=len(names)):
        if digest(receipt / ('original-%02d' % index)) != generated['src/holyhammer/' + name]['sha256']:
            raise ValueError('preserved log differs')
    if generated_inventory() != generated:
        raise ValueError('post-invalidation inventory drift')
    library = WORKTREE / 'src/holyhammer/hhMonotonic.so'
    info = library.lstat(); expected_so = frozen['untracked']
    if (not stat.S_ISREG(info.st_mode) or library.is_symlink() or
        stat.S_IMODE(info.st_mode) != expected_so['mode'] or
        str(library.resolve(strict=True)) != expected_so['resolved'] or
        digest(library) != expected_so['sha256']):
        raise ValueError('clock library drift')
    if (source_authority() != frozen['source'] or
        bootstrap_identities('integration') != frozen['bootstrap'] or
        {k:v for k,v in tool_identities().items() if k not in ('eprover', 'z3_tptp')} != frozen['tools'] or
        execution_env() != frozen['next_env']):
        raise ValueError('frozen inputs drift')
    verify_e(frozen)
    failed = ROOT / '.agent-files/tasks/evidence/TASK_05/current-build-run-002/integration'
    for name, expected_hash in frozen['provenance'].items():
        path = (ROOT / '.agent-files/tasks/evidence/TASK_05/z3-authority-001.json' if name == 'stylefailure_authority' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/z3-run-001/integration' / name.removeprefix('stylefailure_') if name.startswith('stylefailure_') else
                ROOT / '.agent-files/tasks/evidence/TASK_05/z3-input-001/INPUT.json' if name == 'z3_input' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/z3-invalidation-001/COMPLETED.json' if name == 'z3_completed' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/z3-invalidation-001/PRESERVED.json' if name == 'z3_preserved' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/e-authority-001.json' if name == 'zfailure_authority' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/e-run-001/integration' / name.removeprefix('zfailure_') if name.startswith('zfailure_') else
                ROOT / '.agent-files/tasks/evidence/TASK_05/e-input-001/INPUT.json' if name == 'e_input' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/e-invalidation-001/COMPLETED.json' if name == 'e_completed' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/e-invalidation-001/PRESERVED.json' if name == 'e_preserved' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/path-authority-001.json' if name == 'efailure_authority' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/path-run-001/integration' / name.removeprefix('efailure_') if name.startswith('efailure_') else
                ROOT / '.agent-files/tasks/evidence/TASK_05/path-input-001/INPUT.json' if name == 'path_input' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/path-invalidation-001/COMPLETED.json' if name == 'path_completed' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/path-invalidation-001/PRESERVED.json' if name == 'path_preserved' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/zombie-authority-001.json' if name == 'path_authority' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/zombie-run-001/integration' / name.removeprefix('path_') if name.startswith('path_') else
                ROOT / '.agent-files/tasks/evidence/TASK_05/zombie-input-001/INPUT.json' if name == 'zombie_input' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/zombie-invalidation-001/COMPLETED.json' if name == 'zombie_completed' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/zombie-invalidation-001/PRESERVED.json' if name == 'zombie_preserved' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/holdir-authority-001.json' if name == 'zombie_authority' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/holdir-run-001/integration' / name.removeprefix('zombie_') if name.startswith('zombie_') else
                ROOT / '.agent-files/tasks/evidence/TASK_05/holdir-input-001/INPUT.json' if name == 'holdir_input' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/holdir-invalidation-001/COMPLETED.json' if name == 'holdir_completed' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/holdir-invalidation-001/PRESERVED.json' if name == 'holdir_preserved' else
                directory / 'freeze.py' if name == 'freeze_sha256' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/continuation-authority-001.json' if name == 'continuation_authority' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/continuation-run-001/integration' / name.removeprefix('continuation_') if name.startswith('continuation_') else
                failed.parent / 'configure/COMPLETED.json' if name == 'configure_completed' else
                ROOT / '.agent-files/tasks/evidence/TASK_05/current-build-authority-002.json' if name == 'authority' else failed / name)
        if digest(path) != expected_hash:
            raise ValueError('failed-stage provenance drift')
    return {'input_sha256': expected, 'invalidation_completed_sha256':
            digest(receipt / 'COMPLETED.json')}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--stage', choices=('integration',), required=True)
    ap.add_argument('--runner-sha256', required=True)
    ap.add_argument('--authority', type=Path, required=True)
    ap.add_argument('--authority-sha256', required=True)
    ap.add_argument('--configure-completed-sha256')
    args = ap.parse_args()
    # Reserve the attempt before any fallible preflight check. Existing or
    # unsafe evidence roots are never overwritten or followed through links.
    if EVIDENCE.is_symlink():
        raise ValueError('evidence root is a symlink')
    EVIDENCE.mkdir(mode=0o700, exist_ok=(args.stage == 'integration'))
    directory = EVIDENCE / args.stage
    directory.mkdir(mode=0o700)
    write_json(directory / 'STARTED.json', {'stage': args.stage,
        'argv': sys.argv, 'wall_ns': time.time_ns(),
        'monotonic_ns': time.monotonic_ns(),
        'scope': 'attempt reserved; no child launched'})
    try:
        first_capacity = capacity(args.stage, True)
        if globals().get('VERIFIED_RUNNER_SHA256') != args.runner_sha256:
            raise ValueError('verified source launcher required')
        if digest(__file__) != args.runner_sha256:
            raise ValueError('runner differs from reviewed bytes')
        authority_raw = args.authority.read_bytes()
        if hashlib.sha256(authority_raw).hexdigest() != args.authority_sha256:
            raise ValueError('authority differs from reviewed bytes')
        authority = json.loads(authority_raw)
        launcher = Path(__file__).with_name('launch.py')
        if authority != {'commit': COMMIT, 'tree': TREE, 'owner_sha256': OWNER_SHA,
                         'launcher_sha256': digest(launcher),
                         'runner_sha256': args.runner_sha256,
                         'env': execution_env(), 'tools': tool_identities()}:
            raise ValueError('authority identities differ')
        owner = owner_module(authority['owner_sha256'])
        if args.stage == 'integration':
            verify_continuation()
        before = source_state(args.stage == 'integration')
        authority_before = source_authority()
        tools = tool_identities()
        if tools != authority['tools']:
            raise ValueError('tool identity drift')
        env = execution_env()
        if env != authority['env']:
            raise ValueError('effective environment drift')
        command = (['/bin/sh', '-c', 'exec /usr/local/bin/poly < tools/smart-configure.sml']
                   if args.stage == 'configure' else
                   [str(WORKTREE / 'bin/build'), '-t', '--seq=tools/sequences/upto-parallel'])
        timeout = 600 if args.stage == 'configure' else 7200
        write_json(directory / 'PREFLIGHT.json', {'source': before,
            'source_authority': authority_before, 'capacity': first_capacity,
            'tools': tools, 'argv': command, 'cwd': str(WORKTREE), 'env': env,
            'timeout': timeout, 'authority_sha256': args.authority_sha256,
            'launcher_sha256': authority['launcher_sha256'],
            'runner_sha256': args.runner_sha256})
        rechecked = (verify_continuation()
                     if args.stage == 'integration' else None)
        launch_capacity = capacity(args.stage, True)
        write_json(directory / 'RECHECK.json', {'configure': rechecked,
                                               'launch_capacity': launch_capacity})
        os.chdir(WORKTREE)
        run_owned(owner, args.stage, command, env, directory, timeout)
        final_input = ROOT / '.agent-files/tasks/evidence/TASK_05/z3style-finalinput-001/INPUT.json'
        if digest(final_input) != '4165c526ef49cae623ce9aaff5a2eb52fa9aef9fd9b8e854c8274c8afda14f2f':
            raise ValueError('input snapshot drift after build')
        verify_e(json.loads(final_input.read_bytes()))
        after = source_state(True)
        authority_after = source_authority()
        if (authority_before != authority_after or tool_identities() != tools or
                digest(__file__) != args.runner_sha256 or
                digest(launcher) != authority['launcher_sha256'] or
                digest(OWNER) != OWNER_SHA):
            raise ValueError('source, owner, launcher or tool identity drift')
        generated = generated_inventory()
        write_json(directory / 'GENERATED.json', generated)
        bootstrap = bootstrap_identities(args.stage)
        receipt_names = ('STARTED.json', 'PREFLIGHT.json', 'RECHECK.json',
                         'PID.json', 'output.log', 'SAMPLES.json', 'EXIT.json',
                         'GENERATED.json')
        receipts = {name: digest(directory / name) for name in receipt_names}
        write_json(directory / 'COMPLETED.json', {'source': after,
            'source_authority': authority_after, 'tools': tools,
            'bootstrap': bootstrap, 'generated_sha256': receipts['GENERATED.json'],
            'receipts': receipts, 'authority_sha256': args.authority_sha256})
    except BaseException as exc:
        write_json(directory / 'FAILED.json', {'error': repr(exc),
            'policy': 'preserve attempt; no retry or overwrite'})
        raise

if __name__ == '__main__':
    main()
