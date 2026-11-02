#!/usr/bin/env python3
"""Retain and replay a stopped V11 epoch without selecting by outcome."""
from decimal import Decimal
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

HERE = Path(__file__).resolve().parent
BASE = Path('/dev/shm/.agent-files')
CGROUP_BASE = Path('/sys/fs/cgroup')
ROOT = BASE / 'task24-certification-ram-v11'
STAGE = HERE.parents[3] / 'artifacts/task31/task24-v11-final-replay'
SNAPSHOT = BASE / 'task24-v11-final-evidence'
ARCHIVE = HERE.parents[3] / 'artifacts/task31/task24-ram-v11-final-retained.tar.gz'


def load(path):
    return json.loads(path.read_text(), parse_float=Decimal)


def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def scope_is_empty():
    scope = Path(load(HERE / 'prelaunch-capacity.json')['scope']).resolve()
    assert scope.is_relative_to(CGROUP_BASE.resolve()) and scope.name.endswith('.scope')
    for name in ('supervisor.pid', 'monitor.pid'):
        pidfile = HERE / name
        if pidfile.exists():
            pid = int(pidfile.read_text().strip())
            try:
                state = Path('/proc/%d/stat' % pid).read_text().rsplit(')', 1)[1].split()[0]
            except FileNotFoundError:
                continue
            if state not in ('Z', 'X'):
                return False
    if not scope.exists():
        return True
    try:
        files = list(scope.rglob('cgroup.procs'))
        return bool(files) and all(not p.read_text().strip() for p in files)
    except FileNotFoundError:
        return not scope.exists()


def inventory(root):
    rows = {p.name: digest(p) for p in sorted((root / 'rows').iterdir())
            if p.is_file()}
    names = ('manifest.json', 'manifest.json.gz', 'execution.json',
             'analysis.json', 'complete.json', 'reference-stop.json',
             'coordinator-stop.json', 'admission-seal.json',
             'reference-guard-0.json', 'reference-guard-1.json',
             'reference-guard-2.json')
    return dict(rows=rows, controls={name: digest(root / name) for name in names
                                    if (root / name).is_file()})


def replay_allowed(root, run_exit):
    return run_exit is not None and any((root / n).is_file() for n in
        ('complete.json', 'reference-stop.json', 'coordinator-stop.json'))


def compare(index, directory):
    with (HERE / ('retained-final-compare-%d.log' % index)).open('xb') as out:
        subprocess.run(['tar', '--compare', '--gzip', '--file', str(ARCHIVE),
                        '--directory', str(directory)], stdout=out,
                       stderr=subprocess.STDOUT, check=True)


def main():
    assert (HERE / 'prelaunch-capacity.json').is_file(), 'scope receipt missing'
    assert scope_is_empty(), 'final scope still has processes'
    exit_path = HERE / 'run.exit'
    run_exit = int(exit_path.read_text()) if exit_path.is_file() else None
    assert run_exit in (0, 1, 2, None), 'admission pause is not terminal'
    assert any((HERE / n).is_file() for n in ('supervisor.exit',
        'supervisor-error.json', 'final-scope-error.txt')), 'no terminal marker'
    original = inventory(ROOT)
    assert 'manifest.json' in original['controls'] or \
           'manifest.json.gz' in original['controls']
    assert not ARCHIVE.exists() and not SNAPSHOT.exists() and not STAGE.exists()
    evidence_bytes = int(subprocess.check_output(
        ['du', '-s', '-b', str(HERE)], text=True).split()[0])
    root_bytes = int(subprocess.check_output(
        ['du', '-s', '-b', str(ROOT)], text=True).split()[0])
    assert shutil.disk_usage(ARCHIVE.parent).free >= \
        2 * (root_bytes + evidence_bytes) + 2 * 1024 ** 3, \
        'not enough persistent space for archive and restored evidence'
    assert shutil.disk_usage(BASE).free >= evidence_bytes + 1024 ** 3, \
        'not enough tmpfs for the evidence snapshot'
    # Snapshot persistent launch, monitor, review and workflow evidence before
    # creating archive logs; never read a changing evidence directory in tar.
    shutil.copytree(HERE, SNAPSHOT)
    names = [ROOT.name, SNAPSHOT.name]
    for name in ('task24-monitor-v11.jsonl', 'task24-monitor-v11-error.json'):
        if (BASE / name).is_file():
            names.append(name)
    subprocess.run(['tar', '--create', '--use-compress-program=gzip -1',
                    '--file', str(ARCHIVE), '--directory', str(BASE), *names],
                   check=True)
    with ARCHIVE.open('rb') as stream:
        os.fsync(stream.fileno())
    fd = os.open(ARCHIVE.parent, os.O_RDONLY | os.O_DIRECTORY)
    try:
        os.fsync(fd)
    finally:
        os.close(fd)
    compare(1, BASE)
    apparent = sum(int(subprocess.check_output(
        ['du', '-s', '-b', str(path)], text=True).split()[0])
        for path in (ROOT, SNAPSHOT))
    assert shutil.disk_usage(STAGE.parent).free >= apparent + 1024 ** 3, \
        'not enough persistent space for separate restored evidence'
    STAGE.mkdir()
    subprocess.run(['tar', '--extract', '--gzip', '--file', str(ARCHIVE),
                    '--directory', str(STAGE), '--same-permissions'], check=True)
    compare(2, STAGE)
    restored = STAGE / ROOT.name
    assert inventory(restored) == original, 'restored inventory differs'
    safe = replay_allowed(restored, run_exit)
    execs, replay_code = [], None
    if safe:
        trace = HERE / 'retained-final-replay.trace'
        with (HERE / 'retained-final-replay.log').open('xb') as out:
            replay = subprocess.run(['/usr/bin/strace', '-f', '-e', 'trace=execve',
                '-o', str(trace), '/usr/bin/bwrap', '--bind', '/', '/',
                '--tmpfs', '/dev/shm', '--dir', '/dev/shm/.agent-files',
                '--bind', str(restored), str(ROOT),
                '--bind', str(STAGE / SNAPSHOT.name), str(HERE),
                sys.executable, '-B', str(HERE / 'run.py'), 'run'],
                stdout=out, stderr=subprocess.STDOUT)
        replay_code = replay.returncode
        assert replay_code == run_exit, 'replay exit differs'
        result = load(HERE / 'retained-final-replay.log')
        if (restored / 'complete.json').is_file():
            assert result == load(restored / 'analysis.json')['report'], \
                'replayed report differs'
            assert {'PASS': 0, 'FAIL': 1, 'INVALID': 2}[result['status']] == run_exit
        else:
            assert run_exit == 2 and result.get('status') == 'INVALID' and \
                result.get('error') == 'reference retest already stopped; no retry', \
                'stop replay differs'
        execs = re.findall(r'execve\("([^"]+)"', trace.read_text())
        assert execs == ['/usr/bin/bwrap', sys.executable], \
            'unexpected replay process execution'
        assert inventory(restored) == original, 'replay changed restored inventory'
        assert inventory(ROOT) == original, 'original inventory changed'
    compare(3, STAGE)
    compare(4, BASE)
    monitor_exit_path = HERE / 'monitor.exit'
    wrapper_error_path = HERE / 'final-scope-error.txt'
    receipt = dict(status=('RETAINED_TERMINAL_EPOCH' if safe else
                           'RETAINED_REPLAY_NOT_SAFE'), run_exit=run_exit,
        archive=str(ARCHIVE), archive_sha256=digest(ARCHIVE),
        archive_size=ARCHIVE.stat().st_size, full_comparisons=4,
        monitor_exit=(int(monitor_exit_path.read_text())
                      if monitor_exit_path.exists() else None),
        wrapper_error=(wrapper_error_path.read_text().strip()
                       if wrapper_error_path.exists() else None),
        restored_restart_exit=replay_code,
        new_native_or_validator=0 if safe else None, replay_execs=execs,
        inventory=original, members=names, ram_roots_retained=True,
        qualification_retention_sha256=digest(HERE / 'archive-receipt.json'),
        replay_backing='persistent disk; no native execution')
    with (HERE / 'retained-final-receipt.json').open('x') as stream:
        json.dump(receipt, stream, sort_keys=True, indent=2)
        stream.write('\n'); stream.flush(); os.fsync(stream.fileno())
    if not safe:
        raise RuntimeError('retained; replay lacks terminal safety evidence')
    print('TERMINAL_EPOCH_RETAINED_REPLAYED_NO_NEW_NATIVE')


if __name__ == '__main__':
    main()
