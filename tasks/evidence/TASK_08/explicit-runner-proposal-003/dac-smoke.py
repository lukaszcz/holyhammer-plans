#!/usr/bin/env python3
"""Run only the exact full-run DAC probe under the same namespace/cap setup."""
import hashlib
import json
import os
import sys
import types
from pathlib import Path

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
HERE = Path(__file__).resolve().parent
OUT = ROOT / '.agent-files/tasks/evidence/TASK_07/dac-smoke-run-003'
SCRATCH = Path('/tmp/task07-dac-smoke-003')
OWNER = ROOT / '.agent-files/tasks/evidence/TASK_25/mepo-changed-match-006/process-control.py'
OWNER_SHA = '47dc8f5d7f0937ccb9a0aafc5c7c564e9b5522d9280ccc9b86409dd80916c8f9'


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def extract(script):
    start = " /usr/bin/python3 -c '\"'\"'import os,sys\n"
    end = "finally: os.chmod(p,0o700); os.rmdir(p)'\"'\"'"
    if script.count(start) != 1 or script.count(end) != 1:
        raise ValueError('DAC probe anchors differ')
    if ('--cap-drop CAP_DAC_OVERRIDE --cap-drop CAP_DAC_READ_SEARCH' not in script
            or '--unshare-pid' not in script or '--bind "$scratch/private-tmp" /tmp' not in script
            or '--bounding-set=-dac_override,-dac_read_search --no-new-privs' not in script):
        raise ValueError('full-run namespace/capability setup differs')
    return 'import os,sys\n' + script.split(start, 1)[1].split(end, 1)[0] + \
        'finally: os.chmod(p,0o700); os.rmdir(p)'


def check_hol_caps(output):
    found = {}
    for line in output.splitlines():
        if line.startswith('TASK07 HOL CapEff:') or line.startswith('TASK07 HOL CapBnd:'):
            key, value = line.removeprefix('TASK07 HOL ').split(':', 1)
            if key in found:
                raise ValueError('duplicate HOL capability record')
            found[key] = int(value.strip(), 16)
    if set(found) != {'CapEff', 'CapBnd'} or (found['CapEff'] | found['CapBnd']) & 6:
        raise ValueError('HOL DAC capabilities missing or not dropped')
    return found


def write(path, data):
    with path.open('x', encoding='utf-8') as out:
        json.dump(data, out, sort_keys=True, indent=2)
        out.write('\n')
        out.flush()
        os.fsync(out.fileno())


def main():
    if len(sys.argv) != 2:
        raise SystemExit('usage: dac-smoke.py reviewed-run-sha')
    source = HERE / 'run.sh'
    raw = source.read_bytes()
    if hashlib.sha256(raw).hexdigest() != sys.argv[1]:
        raise ValueError('reviewed full-run source differs')
    code = extract(raw.decode('utf-8'))
    owner_raw = OWNER.read_bytes()
    if hashlib.sha256(owner_raw).hexdigest() != OWNER_SHA:
        raise ValueError('owner differs')
    owner = types.ModuleType('task07_dac_owner')
    owner.__file__ = str(OWNER)
    exec(compile(owner_raw, str(OWNER), 'exec'), owner.__dict__)
    OUT.mkdir(mode=0o700, exist_ok=False)
    SCRATCH.mkdir(mode=0o700, exist_ok=False)
    runtime = ROOT / '.agent-files/task05-integration-002'
    paths = [HERE / 'dac-smoke.py', HERE / 'dac-probe.sml', source, OWNER,
             Path('/usr/bin/unshare'), Path('/usr/bin/bwrap'),
             Path('/usr/bin/python3.12'), Path('/usr/bin/prlimit'), Path('/usr/bin/setpriv'),
             Path('/bin/sh'),
             runtime / 'bin/hol', runtime / 'bin/hol.state',
             runtime / 'tools-poly/hol.ML', runtime / 'tools-poly/poly/poly-init2.ML']
    before = {str(path): sha(path) for path in paths}
    write(OUT / 'BEFORE.json', before)
    command = ['/usr/bin/prlimit', '--as=8589934592:8589934592', '--',
               '/usr/bin/unshare', '--user', '--map-root-user', '--mount',
               '/usr/bin/bwrap', '--die-with-parent', '--unshare-pid',
               '--cap-drop', 'CAP_DAC_OVERRIDE', '--cap-drop',
               'CAP_DAC_READ_SEARCH', '--ro-bind', '/', '/', '--bind',
               str(SCRATCH), '/tmp', '--proc', '/proc', '--dev-bind',
               '/dev/null', '/dev/null', '--dev-bind', '/dev/urandom',
               '/dev/urandom', '/usr/bin/setpriv',
               '--bounding-set=-dac_override,-dac_read_search', '--no-new-privs',
               '/bin/sh', '-c',
               '/usr/bin/python3.12 -c "$1" && exec "$2" --gcthreads=1 '
               'run --holstate="$3" "$4"', 'sh', code,
               str(runtime / 'bin/hol'), str(runtime / 'bin/hol.state'),
               str(HERE / 'dac-probe.sml')]
    env = {'PATH': '/usr/bin:/bin', 'HOME': '/tmp', 'LANG': 'C'}
    write(OUT / 'STARTED.json', {'argv': command, 'env': env, 'timeout': 60})
    def started(pid):
        write(OUT / 'PID.json', {'pid': pid})
    with (OUT / 'output.log').open('x') as log:
        result = owner.run(command, env, str(ROOT), log, 60, started)
    write(OUT / 'OWNER.json', result)
    after = {str(path): sha(path) for path in paths}
    write(OUT / 'AFTER.json', after)
    output = (OUT / 'output.log').read_text()
    hol_caps = check_hol_caps(output)
    if (before != after or result['returncode'] != 0 or result['timeout'] or
            result['interrupted_signal'] is not None or result['error'] is not None or
            not result['group_clean'] or result['surviving_group_after_leader'] or
            'TASK07 DAC denial confirmed' not in output):
        raise ValueError('DAC smoke did not complete cleanly')
    write(OUT / 'COMPLETED.json', {'output_sha256': sha(OUT / 'output.log'),
                                   'hol_caps': hol_caps})


if __name__ == '__main__':
    try:
        main()
    except BaseException as error:
        if OUT.is_dir() and not (OUT / 'FAILED.json').exists():
            write(OUT / 'FAILED.json', {'error': repr(error)})
        raise
