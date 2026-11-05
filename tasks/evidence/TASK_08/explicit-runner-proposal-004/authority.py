#!/usr/bin/env python3
"""Freeze and validate inputs for one private TASK07 full-probe attempt."""
import hashlib
import json
import os
import stat
import subprocess
import sys
from pathlib import Path

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
CANDIDATE = ROOT / '.agent-files/task08-explicit-fix'
LOWER = ROOT / '.agent-files/task05-integration-002'
HERE = Path(__file__).resolve().parent
OWNER = ROOT / '.agent-files/tasks/evidence/TASK_25/mepo-changed-match-006/process-control.py'
COMMIT = 'db533c4d2009bd363fb3ec52751bd8f5351fc9db'
E = Path('/home/lukasz/.hol4/hammer/provers/e-3.2/arm64-linux/eprover')
Z3 = Path('/home/lukasz/.local/bin/z3_tptp-4.11.2')
POLY = Path('/usr/local/bin/poly')
TASK03 = ROOT / '.agent-files/tasks/evidence/TASK_03'
QUAL_RUN = TASK03 / 'fixture-execution-003'
QUAL_CONT = TASK03 / 'fixture-continuation-run-002'
TASK06_PROBE = ROOT / '.agent-files/tasks/evidence/TASK_06/heap-loaded-probe-002'
TASK06_AUTH = ROOT / '.agent-files/tasks/evidence/TASK_06/full-validation-006/AUTHORITY.json'
CORE_PROBE = ROOT / '.agent-files/tasks/evidence/TASK_07/state0-loaded-probe-prep-002'
PROBE_FILES = [TASK06_AUTH] + [TASK06_PROBE / p for p in (
    'before.sha256', 'after.sha256', 'run/output.log', 'run/EXIT.json',
    'run/COMMAND.json', 'stage/selftest.sml', 'stage/selftest.exe',
    'original-descriptor.uo')] + [CORE_PROBE / p for p in (
    'before.sha256', 'after-check.txt', 'capture.sh', 'drive.py',
    'stage/selftest.sml', 'run/output.log', 'run/EXIT.json',
    'run/COMMAND.json', 'exit.txt')]
TOOLS = [Path(name) for name in (
    '/bin/sh', '/bin/bash', '/usr/bin/cp', '/usr/bin/mkdir',
    '/usr/bin/mount', '/usr/bin/umount', '/usr/bin/cmp', '/usr/bin/rm',
    '/usr/bin/ln', '/usr/bin/setpriv',
    '/usr/bin/python3',
    '/usr/bin/python3.12', '/usr/bin/prlimit', '/usr/bin/ldd', '/usr/bin/git',
    '/usr/bin/bwrap', '/usr/bin/unshare')]
DAC_RUN = ROOT / '.agent-files/tasks/evidence/TASK_07/dac-smoke-run-003'
DAC_SOURCE = ROOT / '.agent-files/tasks/evidence/TASK_07/full-probe-runner-011'
DAC_HASHES = {
    DAC_RUN / 'BEFORE.json': 'f72780b9b4dd3a5fe0aa7ab57a5dec78c5f9cf8a293ea6eca7144750a3a99cef',
    DAC_RUN / 'AFTER.json': 'f72780b9b4dd3a5fe0aa7ab57a5dec78c5f9cf8a293ea6eca7144750a3a99cef',
    DAC_RUN / 'STARTED.json': '066d549407d90787e23824cdd8bb24688a44033c7fd0cf01df6df5cd4b5315b3',
    DAC_RUN / 'PID.json': '3ff9c039e79a7d0ee3e0fcd009ec557630d7633b96b2df48b6c5b5848dc3beb0',
    DAC_RUN / 'OWNER.json': '922fbe303fcea78ba8eca2bad88275b70aed0f77c1d6945a9d311ddbc9794155',
    DAC_RUN / 'output.log': 'ca7a485bc61ffb7b32a3cf78ebc71141127403dc763d2f417f52583632d16a05',
    DAC_RUN / 'COMPLETED.json': '987136cfb386fbdd646e123f577bd96d82e7ce71b3aabeefd81d62adfb5c7646',
    DAC_SOURCE / 'run.sh': '4812c8b5b73e2bd0cba343ac96d169d88b102ad601ec1e90dc875227ebc6d30d',
    DAC_SOURCE / 'dac-smoke.py': '28d784ae883f8b09ea971d6c57393c328ea215bec91e7a8fb5640df8ac1ef471',
    DAC_SOURCE / 'dac-probe.sml': 'a173dcdca217739e2a679c5ae4522c7dc8101a3c75a98499dacdba7c598c1b8b',
}
GIT_ENV = {'PATH': '/usr/bin:/bin', 'HOME': '/tmp', 'LC_ALL': 'C',
           'GIT_CONFIG_NOSYSTEM': '1', 'GIT_CONFIG_GLOBAL': '/dev/null',
           'GIT_OPTIONAL_LOCKS': '0'}


def git(where, *arguments):
    return subprocess.run(['/usr/bin/git', *arguments], cwd=where, env=GIT_ENV,
                          check=True, stdout=subprocess.PIPE).stdout


def identity(path):
    path = Path(path)
    resolved = path.resolve(strict=True)
    if not resolved.is_file():
        raise ValueError('not a regular file: ' + str(path))
    for tree in (CANDIDATE, LOWER):
        if path.is_relative_to(tree) and not resolved.is_relative_to(tree):
            raise ValueError('tracked input escapes its worktree: ' + str(path))
    h = hashlib.sha256()
    with resolved.open('rb') as inp:
        for block in iter(lambda: inp.read(1024 * 1024), b''):
            h.update(block)
    return {'path': str(path), 'realpath': str(resolved), 'sha256': h.hexdigest(),
            'mode': resolved.stat().st_mode & 0o777}


def lower_tree():
    """Hash all lower entries without following symlinks or copying content."""
    rows = []
    def visit(directory):
        for path in sorted(directory.iterdir()):
            relative = str(path.relative_to(LOWER))
            info = path.lstat()
            mode = stat.S_IMODE(info.st_mode)
            if stat.S_ISLNK(info.st_mode):
                rows.append({'path': relative, 'kind': 'symlink', 'mode': mode,
                             'target': os.readlink(path)})
            elif stat.S_ISDIR(info.st_mode):
                rows.append({'path': relative, 'kind': 'directory', 'mode': mode})
                visit(path)
            elif stat.S_ISREG(info.st_mode):
                value = identity(path)
                final = path.stat()
                if (info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns) != (
                        final.st_dev, final.st_ino, final.st_size, final.st_mtime_ns):
                    raise ValueError('lower file changed during hash: ' + relative)
                rows.append({'path': relative, 'kind': 'file', 'mode': mode,
                             'size': info.st_size, 'sha256': value['sha256']})
            else:
                raise ValueError('unsupported lower entry: ' + relative)
    visit(LOWER)
    return rows


def is_elf(path):
    with Path(path).open('rb') as inp:
        return inp.read(4) == b'\x7fELF'


def native_dependencies(path):
    result = subprocess.run(['/usr/bin/ldd', str(path)], env=GIT_ENV,
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                            text=True, check=False)
    if result.returncode != 0:
        raise ValueError('ldd failed: ' + str(path) + ': ' + result.stderr)
    files = []
    for line in result.stdout.splitlines():
        if 'not found' in line:
            raise ValueError('native dependency missing: ' + line)
        words = line.strip().split()
        if '=>' in words:
            value = words[words.index('=>') + 1]
        elif words and words[0].startswith('/'):
            value = words[0]
        else:
            continue
        if not value.startswith('/'):
            raise ValueError('unexpected native dependency: ' + line)
        files.append(identity(Path(value)))
    return sorted(files, key=lambda row: row['path'])


def qualification():
    plan = json.loads((QUAL_RUN / 'plan/plan.json').read_bytes())
    if (plan.get('profile') != 'fixture' or plan.get('schema') != 2 or
            plan.get('runtime_arguments') != ['--gcthreads=1', '--maxheap', '1024']):
        raise ValueError('bounded fixture plan differs')
    paths = [QUAL_RUN / 'plan/plan.json', QUAL_CONT / 'FINAL_MANIFEST.json',
             QUAL_CONT / 'COMPLETED.json', QUAL_CONT / 'live.EXIT.json']
    for base, rows in ((QUAL_RUN, [1, 2]), (QUAL_CONT, [3, 4])):
        for row in rows:
            path = base / f'row-{row}.EXIT.json'
            result = json.loads(path.read_bytes())
            if (result.get('exit') != 0 or result.get('timeout') is not False or
                    result.get('leader_reaped') is not True or
                    result.get('outer_group_clean') is not True):
                raise ValueError('bounded fixture row failed: ' + str(path))
            paths.append(path)
    live = json.loads((QUAL_CONT / 'live.EXIT.json').read_bytes())
    if live.get('exit') != 0 or live.get('timeout') is not False:
        raise ValueError('bounded fixture live validation failed')
    manifest = json.loads((QUAL_CONT / 'FINAL_MANIFEST.json').read_bytes())
    for filename, expected in manifest.items():
        path = Path(filename)
        if identity(path)['sha256'] != expected:
            raise ValueError('bounded fixture manifest drift: ' + filename)
        paths.append(path)
    return sorted(set(paths))


def helper_native_dependencies():
    directory = LOWER / 'src/holyhammer'
    names = ['readiness-process.exe', 'readiness-lifecycle-selftest.exe',
             'readiness-native-selftest.exe', 'learn-base-process.exe',
             'base-process.exe', 'store-process.exe', 'learning-process.exe',
             'eval-restart-process.exe']
    result = {}
    for name in names:
        path = directory / name
        identity(path)
        with path.open('rb') as inp:
            magic = inp.read(4)
        if magic == b'\x7fELF':
            result[str(path)] = native_dependencies(path)
        elif magic[:2] == b'#!':
            result[str(path)] = []
        else:
            raise ValueError('unknown helper executable format: ' + str(path))
    return result


def same_dac_setup(tested, candidate):
    def section(text, start, end):
        if text.count(start) != 1 or text.count(end) != 1:
            raise ValueError('DAC setup anchors are not unique')
        return text.split(start, 1)[1].split(end, 1)[0]
    bwrap_start = 'bwrap --die-with-parent --unshare-pid '
    bwrap_end = '/bin/sh -c \'\n'
    dac_start = ' /usr/bin/python3 -c \'"\'"\'import os,sys\n'
    dac_end = "finally: os.chmod(p,0o700); os.rmdir(p)'\"'\"'"
    return (section(tested, bwrap_start, bwrap_end) ==
            section(candidate, bwrap_start, bwrap_end) and
            section(tested, dac_start, dac_end) ==
            section(candidate, dac_start, dac_end))


def dac_qualification():
    for path, expected in DAC_HASHES.items():
        if identity(path)['sha256'] != expected:
            raise ValueError('DAC smoke evidence differs: ' + str(path))
    before = json.loads((DAC_RUN / 'BEFORE.json').read_bytes())
    after = json.loads((DAC_RUN / 'AFTER.json').read_bytes())
    if before != after or any(identity(Path(path))['sha256'] != digest
                              for path, digest in before.items()):
        raise ValueError('DAC smoke inputs drifted')
    owner = json.loads((DAC_RUN / 'OWNER.json').read_bytes())
    if (owner.get('returncode') != 0 or owner.get('timeout') is not False or
            owner.get('group_clean') is not True or
            owner.get('surviving_group_after_leader') is not False or
            owner.get('error') is not None or owner.get('interrupted_signal') is not None):
        raise ValueError('DAC smoke ownership was not clean')
    completed = json.loads((DAC_RUN / 'COMPLETED.json').read_bytes())
    caps = completed.get('hol_caps', {})
    if (completed.get('output_sha256') != identity(DAC_RUN / 'output.log')['sha256'] or
            set(caps) != {'CapEff', 'CapBnd'} or
            (caps['CapEff'] | caps['CapBnd']) & 6):
        raise ValueError('DAC smoke capability evidence is invalid')
    tested = (DAC_SOURCE / 'run.sh').read_text()
    candidate = (HERE / 'run.sh').read_text()
    if not same_dac_setup(tested, candidate):
        raise ValueError('runner DAC setup differs from tested script')
    return list(DAC_HASHES)


def diagnostic_inputs():
    plan = ROOT / '.agent-files/tasks/evidence/TASK_07/final-validation-plan-002/PLAN.md'
    if identity(plan)['sha256'] != "190d1c727e207f7a8bb2e2c6ee6c71646bb4a2b96960d52ced0093afaaab19a8":
        raise ValueError('final validation plan differs')
    fixture = ROOT / '.agent-files/tasks/evidence/TASK_08/explicit-fixture-stage-004'
    expected = {'selftest.sml': '69570b5462123111e47e02e68e338dd939becc3610843c4f43f5dfa7ff95317a',
                'Holmakefile': 'ed95f5d2e3b562a66e5de380e7022844bc2475557a4381128768df88a9d2c4c2',
                'MANIFEST.json': '31bea7cd633fbe8b407f6cc761725fb7d217368102920a7b791513813c7c3bb3'}
    for name, digest in expected.items():
        if identity(fixture / name)['sha256'] != digest:
            raise ValueError('explicit fixture source differs: ' + name)
    return [plan, HERE / 'candidate-paths.txt',
            *(fixture / name for name in expected)]


def snapshot():
    lower_head = git(LOWER, 'rev-parse', 'HEAD').decode().strip()
    if lower_head != 'dcd9219fb78fb02882c2d50a537c7e041f7b75e7':
        raise ValueError('lower HEAD drift')
    if git(LOWER, 'status', '--porcelain=v1', '--untracked-files=no'):
        raise ValueError('lower tracked source is dirty')
    head = git(CANDIDATE, 'rev-parse', 'HEAD').decode().strip()
    if not head.startswith(COMMIT):
        raise ValueError('candidate HEAD drift')
    if git(CANDIDATE, 'status', '--porcelain=v1', '--untracked-files=all'):
        raise ValueError('candidate is dirty')
    actual_delta = {os.fsdecode(name) for name in git(
        CANDIDATE, 'diff', '--name-only', '-z', lower_head, head, '--', 'src'
    ).split(b'\0') if name}
    declared_delta = set((HERE / 'candidate-paths.txt').read_text().splitlines())
    if actual_delta != declared_delta:
        raise ValueError('lower-to-candidate source delta differs')
    tracked = git(CANDIDATE, 'ls-files', '-z', '--',
                  'src/holyhammer', 'src/AI/machine_learning').split(b'\0')
    paths = [CANDIDATE / os.fsdecode(name) for name in tracked if name]
    lower_tracked = git(LOWER, 'ls-files', '-z').split(b'\0')
    paths += [LOWER / os.fsdecode(name) for name in lower_tracked if name]
    paths += [HERE / x for x in ['authority.py', 'run.sh', 'closure-check.py',
                                 'launch.py', 'entry.py', 'test_runner.py', 'dac-smoke.py',
                                 'dac-probe.sml', 'evidence.py',
                                 'README.md', 'verify_sources.py', 'direct-closure.py']]
    paths += qualification() + PROBE_FILES + dac_qualification() + diagnostic_inputs()
    paths += [CANDIDATE / 'tools/task04-qualification/loader_closure.py', OWNER,
              LOWER / 'bin/Holmake', LOWER / 'bin/hol', LOWER / 'bin/hol.state',
              E, Z3, POLY] + TOOLS
    return {'schema': 'task07-full-probe-authority-v1', 'candidate': head,
            'lower_head': git(LOWER, 'rev-parse', 'HEAD').decode().strip(),
            'lower_status': git(LOWER, 'status', '--porcelain=v1',
                                '--untracked-files=all').decode(),
            'lower_tree': lower_tree(),
            'helper_native_dependencies': helper_native_dependencies(),
            'native_dependencies': {str(p): native_dependencies(p) for p in
                [LOWER / 'bin/Holmake', LOWER / 'bin/hol', E, Z3, POLY, *TOOLS]
                if is_elf(p)},
            'files': [identity(path) for path in sorted(set(paths))]}


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in ('freeze', 'verify'):
        raise SystemExit('usage: authority.py freeze|verify authority.json')
    path = Path(sys.argv[2])
    actual = snapshot()
    if sys.argv[1] == 'freeze':
        with path.open('x', encoding='utf-8') as stream:
            json.dump(actual, stream, sort_keys=True, indent=2)
            stream.write('\n')
            stream.flush()
            os.fsync(stream.fileno())
    elif json.loads(path.read_bytes()) != actual:
        raise ValueError('source/runtime authority changed')


if __name__ == '__main__':
    main()
