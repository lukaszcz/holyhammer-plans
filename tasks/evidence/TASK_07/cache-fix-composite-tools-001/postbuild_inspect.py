#!/usr/bin/env python3
"""Read-only verification of a completed group ledger inside its overlay."""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import types

HERE = Path(__file__).resolve().parent
BASE = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_05/z3style-runner-001/runner.py')
BASE_SHA = '5d2ff56af737c5a2b9330f2ff3e7d3ac3b3f695059bd84e291b7daf32ec2a9cb'


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def load(path, expected, name):
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != expected:
        raise ValueError('reviewed source differs: ' + str(path))
    module = types.ModuleType(name)
    module.__file__ = str(path)
    sys.modules[name] = module
    exec(compile(raw, str(path), 'exec'), module.__dict__)
    return module


def verified_json(path, expected):
    if path.is_symlink() or digest(path) != expected:
        raise ValueError('bound input differs: ' + str(path))
    return json.loads(path.read_bytes())


def verify_owners(ledger, authority_sha, plan_sha, clean):
    registry = ledger / 'owners'
    if registry.is_symlink() or not registry.is_dir():
        raise ValueError('missing or unsafe owner registry')
    names = sorted(p.name for p in registry.iterdir())
    starts = sorted(name for name in names if name.endswith('.start.json'))
    expected_names = []
    for number, name in enumerate(starts):
        if name != '%06d.start.json' % number:
            raise ValueError('owner registry sequence differs')
        done_name = '%06d.done.json' % number
        expected_names.extend((name, done_name))
        start, done = registry / name, registry / done_name
        if start.is_symlink() or done.is_symlink() or not done.is_file():
            raise ValueError('incomplete owner registry')
        entry = json.loads(start.read_bytes())
        finish = json.loads(done.read_bytes())
        attempt = Path(entry['attempt'])
        complete = attempt / 'COMPLETED.json'
        exit_file = attempt / 'EXIT.json'
        if (not attempt.is_absolute() or attempt.is_symlink() or
                not attempt.is_dir() or complete.is_symlink() or
                not complete.is_file() or exit_file.is_symlink() or
                not exit_file.is_file() or os.path.lexists(attempt / 'FAILED.json') or
                entry.get('authority_sha256') != authority_sha or
                entry.get('plan_sha256') != plan_sha or
                finish.get('start_sha256') != digest(start) or
                finish.get('completed_sha256') != digest(complete)):
            raise ValueError('owner completion identity differs')
        result = json.loads(exit_file.read_bytes())
        receipts = json.loads(complete.read_bytes()).get('receipts', {})
        required = ('STARTED.json', 'COMMAND.json', 'PID.json', 'SAMPLES.json',
                    'EXIT.json', 'output.log')
        if (set(receipts) != set(required) or not clean(result) or
                any((attempt / item).is_symlink() or not (attempt / item).is_file() or
                    receipts[item] != digest(attempt / item) for item in required)):
            raise ValueError('owner cleanup receipts differ')
    if not starts or sorted(expected_names) != names:
        raise ValueError('unexpected or empty owner registry')
    return [{'start': digest(registry / name),
             'done': digest(registry / ('%06d.done.json' % number))}
            for number, name in enumerate(starts)]


def ledger_inventory(ledger):
    paths = [ledger / 'run.json'] + sorted(ledger.glob('group-*'))
    registry = ledger / 'owners'
    if registry.is_symlink() or not registry.is_dir():
        raise ValueError('missing or unsafe owner registry')
    paths += sorted(registry.iterdir())
    if any(path.is_symlink() or not path.is_file() for path in paths):
        raise ValueError('unsafe ledger evidence path')
    return {str(path.relative_to(ledger)): digest(path) for path in paths}


def require_readonly_mount(mountinfo, mount_id):
    matches = [line for line in mountinfo.splitlines() if line.split()[0] == mount_id]
    if len(matches) != 1 or 'ro' not in matches[0].split()[5].split(','):
        raise ValueError('runtime overlay is not read-only')


def require_readonly_overlay(runtime, scratch, execute):
    fd = os.open(runtime, os.O_RDONLY | os.O_DIRECTORY)
    try:
        info = Path('/proc/self/fdinfo/%d' % fd).read_text().splitlines()
        ids = [line.split(':', 1)[1].strip() for line in info
               if line.startswith('mnt_id:')]
        if len(ids) != 1:
            raise ValueError('cannot determine visible runtime mount')
        raw = Path('/proc/self/mountinfo').read_text()
        execute.validate_overlay(raw, runtime, scratch, ids[0])
        require_readonly_mount(raw, ids[0])
    finally:
        os.close(fd)


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--authority', type=Path, required=True)
    p.add_argument('--authority-sha256', required=True)
    p.add_argument('--plan', type=Path, required=True)
    p.add_argument('--plan-sha256', required=True)
    p.add_argument('--last-group-sha256', required=True)
    p.add_argument('--ledger-manifest', type=Path, required=True)
    p.add_argument('--ledger-manifest-sha256', required=True)
    p.add_argument('--execute-source', type=Path, required=True)
    p.add_argument('--execute-sha256', required=True)
    p.add_argument('--build-source', type=Path, required=True)
    p.add_argument('--scratch', type=Path, required=True)
    p.add_argument('--ledger', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    args = p.parse_args()
    execute = load(args.execute_source.resolve(strict=True), args.execute_sha256,
                   'task07_inspect_execute')
    base = load(BASE, BASE_SHA, 'task07_inspect_owner')
    authority = verified_json(args.authority, args.authority_sha256)
    plan = verified_json(args.plan, args.plan_sha256)
    manifest = verified_json(args.ledger_manifest, args.ledger_manifest_sha256)
    if manifest.get('schema') != 'task07-ledger-manifest-v1':
        raise ValueError('unsupported ledger manifest')
    if authority.get('execute_sha256') != args.execute_sha256:
        raise ValueError('consumer source differs from build authority')
    arm = execute.validate_authority(plan, authority, args.plan_sha256)
    runtime = Path(execute.RUNTIMES[arm]).resolve(strict=True)
    scratch, ledger = args.scratch.resolve(strict=True), args.ledger.resolve(strict=True)
    if (str(scratch) != authority.get('scratch') or
            str(ledger) != authority.get('ledger') or args.output.exists() or
            args.output.is_symlink() or args.output.resolve(strict=False).is_relative_to(runtime) or
            args.output.resolve(strict=False).is_relative_to(ledger)):
        raise ValueError('invalid scratch, ledger or output')
    require_readonly_overlay(runtime, scratch, execute)
    build = execute.load_build(args.build_source.resolve(strict=True))
    ledger_lock = os.open(ledger / '.outer.lock', os.O_RDONLY | getattr(os, 'O_NOFOLLOW', 0))
    try:
        try:
            fcntl.flock(ledger_lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            pass
        else:
            raise ValueError('outer serialization lock is not held')
        owners_before = verify_owners(ledger, args.authority_sha256, args.plan_sha256, base.clean)
        ledger_before = ledger_inventory(ledger)
        if ledger_before != manifest.get('files'):
            raise ValueError('ledger differs from reviewed manifest')
        last = ledger / ('group-%03d.json' % (len(plan['groups']) - 1))
        if digest(last) != args.last_group_sha256:
            raise ValueError('last group differs from reviewed receipt')
        run = json.loads((ledger / 'run.json').read_bytes())
        if (run['authority_sha256'] != args.authority_sha256 or
                run['plan_sha256'] != args.plan_sha256 or
                run['initial_tools'] != authority['runtime_identity']):
            raise ValueError('build run identity differs')
        index, expected = build.resume_index(ledger, runtime, plan['groups'],
                                             args.plan_sha256, run['initial_tools'])
        if index != len(plan['groups']):
            raise ValueError('build group ledger is incomplete')
        for number in range(index):
            row = json.loads((ledger / ('group-%03d.json' % number)).read_bytes())
            if row.get('group_disappeared') is not True:
                raise ValueError('group ownership not established')
        before = build.runtime_identity(runtime)
        if before != expected:
            raise ValueError('overlay differs from final group receipt')
        head = subprocess.check_output(['git', '-C', str(runtime), 'rev-parse', 'HEAD'],
                                       text=True).strip()
        if head != authority['lower_revision'] or subprocess.run(
                ['git', '-C', str(runtime), 'diff', '--quiet', 'HEAD', '--'],
                check=False).returncode:
            raise ValueError('runtime tracked source differs')
        after = build.runtime_identity(runtime)
        ledger_after = ledger_inventory(ledger)
        if (after != before or ledger_after != ledger_before or
                verify_owners(ledger, args.authority_sha256,
                              args.plan_sha256, base.clean) != owners_before):
            raise ValueError('overlay or receipts changed while inspecting')
        result = {'schema': 'task07-postbuild-inventory-v1', 'arm': arm,
                  'authority_sha256': args.authority_sha256,
                  'plan_sha256': args.plan_sha256, 'group_count': index,
                  'last_group_sha256': digest(ledger / ('group-%03d.json' % (index - 1))),
                  'owners': owners_before, 'ledger_receipts': ledger_before,
                  'ledger_manifest_sha256': args.ledger_manifest_sha256,
                  'runtime_identity': after,
                  'generated': after['generated'],
                  'scope': 'read-only group/overlay inventory; not loader qualification'}
        with args.output.open('x', encoding='utf-8') as stream:
            json.dump(result, stream, indent=2, sort_keys=True)
            stream.write('\n')
    finally:
        os.close(ledger_lock)


if __name__ == '__main__':
    main()
