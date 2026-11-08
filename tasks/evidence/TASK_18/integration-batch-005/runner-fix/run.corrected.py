"""Finite serial integration batch; execution requires the root grant file."""
from pathlib import Path
from datetime import datetime, timezone
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tarfile
import time

HERE = Path(__file__).resolve().parent
A = HERE.parent.parent


def read(path):
    return json.loads(Path(path).read_text())


def sha(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(chunk)
    return h.hexdigest()


def pin(path):
    path = Path(path)
    return dict(path=str(path), sha256=sha(path), bytes=path.stat().st_size)


def put(path, value):
    with Path(path).open('x') as stream:
        json.dump(value, stream, indent=2)
        stream.write('\n')


def verify_source():
    source = read(HERE / 'SOURCE.json')
    for path, expected in source['files'].items():
        assert sha(path) == expected, 'source/input drift: ' + path
    assert subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=A,
        text=True).strip() == source['revision'], 'revision drift'
    assert not subprocess.check_output(
        ['git', 'status', '--porcelain', '--untracked-files=no'], cwd=A), \
        'tracked source changed'


def require_completed(phases):
    for phase in phases:
        result = read(HERE / (phase + '.result.json'))
        assert result.get('completed') is True and result.get('exit') == 0, \
            'prerequisite lacks completed success: ' + phase


def finish_phase(name, result, start, plan):
    native_exit = result['exit']
    result.update(native_exit=native_exit, completed=False)
    try:
        if native_exit == 0 and 'command' in result:
            assert len(result['produced']) == len(result['command']['outputs'])
        verify_source()
        if native_exit == 0 and name == 'integration':
            put(HERE / 'runtime-final.json',
                {rel: pin(A / rel) for rel in plan['runtime10']})
    except BaseException as error:
        result['exit'] = native_exit if native_exit != 0 else 1
        result['postguard'] = dict(ok=False, error=type(error).__name__,
            message=str(error))
    else:
        result['postguard'] = dict(ok=True)
        result['completed'] = native_exit == 0
    result.update(grant=start['grant'], started_ns=start['started_ns'],
        finished_ns=time.monotonic_ns())
    put(HERE / (name + '.result.json'), result)
    return result


def main(name, grant):
    grant = Path(grant).resolve(strict=True)
    verify_source()
    plan = read(HERE / 'plan.json')
    start = dict(phase=name, grant=pin(grant),
        utc=datetime.now(timezone.utc).isoformat(),
        started_ns=time.monotonic_ns())
    put(HERE / (name + '.started.json'), start)
    if name == 'prebuild':
        files = {rel: pin(A / rel) for rel in plan['runtime10']}
        archive = HERE / 'runtime-before.tar.gz'
        with tarfile.open(archive, 'x:gz', dereference=True) as saved:
            for rel in files:
                saved.add(A / rel, arcname=rel, recursive=False)
        with tarfile.open(archive, 'r:gz') as saved:
            assert set(saved.getnames()) == set(files)
            for member in saved:
                assert member.isfile(), 'runtime archive must contain bytes'
                h = hashlib.sha256()
                with saved.extractfile(member) as stream:
                    for chunk in iter(lambda: stream.read(1024 * 1024), b''):
                        h.update(chunk)
                assert h.hexdigest() == files[member.name]['sha256']
        for rel, record in files.items():
            assert sha(A / rel) == record['sha256'], 'archive source drift'
        for rel, name_ in [('src/holyhammer/selftest.log',
                           'previous-selftest.log'),
                          ('src/holyhammer/.hol/logs/selftest.log',
                           'previous-selftest-holmake.log')]:
            if (A / rel).is_file():
                shutil.copyfile(A / rel, HERE / name_)
        put(HERE / 'runtime-before-manifest.json',
            dict(files=files, archive=pin(archive), verified_members=10))
        (HERE / 'prebuild.log').write_text(
            'Preserved and readback-verified exactly10 runtime files.\n')
        result = dict(exit=0, archive=pin(archive), verified_members=10)
    else:
        names = list(plan['phases'])
        assert name in names, 'undeclared phase'
        previous = ['prebuild'] + names[:names.index(name)]
        require_completed(previous)
        before = read(HERE / 'prebuild.result.json')
        assert before['grant'] == pin(grant), 'grant drift'
        command = plan['phases'][name]
        cwd = Path(command['cwd']).resolve(strict=True)
        assert cwd.is_dir() and cwd.is_relative_to(A)
        for path in command['assert_files']:
            assert Path(path).is_file(), 'missing declared local input: ' + path
        argv = ['/usr/bin/time', '-v', '-o',
            str(HERE / (name + '.resources')), 'timeout', '--kill-after=5s',
            str(command['timeout_seconds']) + 's'] + command['argv']
        environment = dict(os.environ, **plan['environment'])
        with (HERE / (name + '.log')).open('xb') as stream:
            process = subprocess.run(argv, cwd=cwd, env=environment,
                stdout=stream, stderr=subprocess.STDOUT)
        result = dict(exit=process.returncode, command=command,
            log=pin(HERE / (name + '.log')),
            resources=pin(HERE / (name + '.resources')),
            produced={rel: pin(A / rel) for rel in command['outputs']
                      if (A / rel).is_file()})
    result = finish_phase(name, result, start, plan)
    assert result['completed'] and result['exit'] == 0, \
        'failed phase retained; stop without retry'
    print(json.dumps(dict(phase=name, exit=result['exit'])))


if __name__ == '__main__':
    main(*sys.argv[1:])
