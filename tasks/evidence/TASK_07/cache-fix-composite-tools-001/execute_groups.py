#!/usr/bin/env python3
"""Execute frozen groups inside a previously reviewed private overlay.

The outer owner must mount the selected lower at its original absolute path
inside a private mount namespace, bind the reviewed overlay there, and retain
its upper/work directories. This consumer checks the independently frozen
runtime identity and reuses the reviewed TASK04 group supervisor.
"""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import sys
import subprocess
import time
import types

BUILD_SHA = '6c6a6df68b48883a0b96402bb71038ac255fdf9cd33cc5489f6969fd87979080'
RUNTIMES = {
    'develop': '/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task03-provider-build-001',
    'candidate': '/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task05-integration-002',
}
POLICY = {'group_timeout_seconds': 1200, 'total_timeout_seconds': 14400,
          'minimum_disk_start_bytes': 20 * 1024**3,
          'minimum_disk_during_bytes': 8 * 1024**3,
          'minimum_memory_start_bytes': 16 * 1024**3,
          'minimum_memory_during_bytes': 4 * 1024**3,
          'minimum_cgroup_headroom_bytes': 4 * 1024**3,
          'maximum_log_bytes': 128 * 1024**2}


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def load_build(path):
    raw = path.read_bytes()
    if sha(raw) != BUILD_SHA:
        raise ValueError('reviewed TASK04 group runner differs')
    module = types.ModuleType('task04_group_build')
    module.__file__ = str(path)
    sys.modules[module.__name__] = module
    exec(compile(raw, str(path), 'exec'), module.__dict__)
    return module


def read_json(path, expected):
    raw = path.read_bytes()
    if sha(raw) != expected:
        raise ValueError('input authority digest differs: ' + str(path))
    return json.loads(raw)


def validate_authority(plan, authority, plan_sha):
    arm = plan.get('arm')
    if (plan.get('schema') != 'task07-population-build-plan-v1' or
            authority.get('schema') != 'task07-overlay-build-authority-v1' or
            arm not in RUNTIMES or authority.get('arm') != arm or
            authority.get('plan_sha256') != plan_sha or
            authority.get('runtime') != RUNTIMES[arm] or
            authority.get('policy') != POLICY):
        raise ValueError('unapproved plan or runtime authority')
    return arm


def validate_overlay(mountinfo, runtime, scratch, visible_mount_id):
    matches = []
    for line in mountinfo.splitlines():
        left, separator, right = line.partition(' - ')
        if not separator:
            raise ValueError('invalid mountinfo')
        fields, after = left.split(), right.split()
        if len(fields) < 5 or len(after) < 3:
            raise ValueError('invalid mountinfo fields')
        if fields[0] == visible_mount_id and fields[4] == str(runtime):
            matches.append(after)
    if len(matches) != 1 or matches[0][0] != 'overlay':
        raise ValueError('runtime is not a unique overlay mount')
    options = dict(item.split('=', 1) for item in matches[0][2].split(',')
                   if '=' in item)
    if (options.get('lowerdir') != str(runtime) or
            options.get('upperdir') != str(scratch / 'upper') or
            options.get('workdir') != str(scratch / 'work')):
        raise ValueError('overlay lower/upper/work do not match authority')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--plan', type=Path, required=True)
    parser.add_argument('--plan-sha256', required=True)
    parser.add_argument('--authority', type=Path, required=True)
    parser.add_argument('--authority-sha256', required=True)
    parser.add_argument('--build-source', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--scratch', type=Path, required=True)
    parser.add_argument('--max-groups', type=int, required=True)
    args = parser.parse_args()
    build = load_build(args.build_source.resolve(strict=True))
    plan = read_json(args.plan, args.plan_sha256)
    authority = read_json(args.authority, args.authority_sha256)
    if authority.get('execute_sha256') != sha(Path(__file__).read_bytes()):
        raise ValueError('consumer source differs from frozen authority')
    arm = validate_authority(plan, authority, args.plan_sha256)
    runtime = Path(RUNTIMES[arm]).resolve(strict=True)
    scratch = args.scratch.resolve(strict=True)
    if (authority.get('scratch') != str(scratch) or
            not scratch.is_relative_to(Path('/tmp')) or
            scratch.is_relative_to(runtime)):
        raise ValueError('scratch path differs from authority')
    fd = os.open(runtime, os.O_RDONLY | os.O_DIRECTORY)
    try:
        fdinfo = Path('/proc/self/fdinfo/%d' % fd).read_text().splitlines()
        ids = [line.split(':', 1)[1].strip() for line in fdinfo
               if line.startswith('mnt_id:')]
        if len(ids) != 1:
            raise ValueError('cannot identify visible runtime mount')
        validate_overlay(Path('/proc/self/mountinfo').read_text(), runtime,
                         scratch, ids[0])
    finally:
        os.close(fd)
    head = subprocess.check_output(['git', '-C', str(runtime), 'rev-parse',
                                    'HEAD'], text=True).strip()
    if head != authority.get('lower_revision') or subprocess.run(
            ['git', '-C', str(runtime), 'diff', '--quiet', 'HEAD', '--'],
            check=False).returncode:
        raise ValueError('overlay tracked source differs from frozen lower')
    out = args.output.resolve(strict=False)
    if (authority.get('ledger') != str(out) or
            out.is_relative_to(runtime) or runtime.is_relative_to(out) or
            args.output.is_symlink()):
        raise ValueError('unsafe output location')
    if not 1 <= args.max_groups <= len(plan['groups']):
        raise ValueError('invalid group count')
    if not args.output.is_dir():
        raise ValueError('owner must reserve ledger directory')
    fresh = not (args.output / 'run.json').exists()
    if fresh and any(path.name not in ('.outer.lock', 'owners')
                     for path in args.output.iterdir()):
        raise ValueError('incomplete ledger; no automatic retry')
    out = args.output.resolve(strict=True)
    flags = os.O_CREAT | os.O_RDWR | getattr(os, 'O_NOFOLLOW', 0)
    with os.fdopen(os.open(out / '.lock', flags, 0o600), 'a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        receipt = out / 'run.json'
        boot = Path('/proc/sys/kernel/random/boot_id').read_text().strip()
        if fresh:
            build.check_capacity(build.resources((runtime, out)), POLICY, True)
            initial = build.runtime_identity(runtime)
            if initial != authority['runtime_identity']:
                raise ValueError('initial overlay differs from frozen runtime')
            (out / 'home').mkdir()
            (out / 'tmp').mkdir()
            started = time.monotonic()
            build.write_json(receipt, {'plan_sha256': args.plan_sha256,
                'authority_sha256': args.authority_sha256, 'runtime': str(runtime),
                'initial_tools': initial, 'boot_id': boot,
                'start_monotonic': started, 'scope': 'build only'})
        else:
            if not receipt.is_file() or receipt.is_symlink():
                raise ValueError('missing or unsafe original run receipt')
            old = json.loads(receipt.read_text())
            if (old['plan_sha256'] != args.plan_sha256 or
                    old['authority_sha256'] != args.authority_sha256 or
                    old['runtime'] != str(runtime) or old['boot_id'] != boot or
                    old['initial_tools'] != authority['runtime_identity']):
                raise ValueError('resume authority differs')
            initial, started = old['initial_tools'], old['start_monotonic']
        index, expected = build.resume_index(out, runtime, plan['groups'],
                                             args.plan_sha256, initial)
        for number in range(index):
            result = json.loads((out / ('group-%03d.json' % number)).read_text())
            if result.get('group_disappeared') is not True:
                raise ValueError('completed group lacks clean process ownership')
        if build.runtime_identity(runtime) != expected:
            raise ValueError('overlay state differs from last completed group')
        deadline = started + POLICY['total_timeout_seconds']
        if time.monotonic() >= deadline:
            raise ValueError('total build deadline expired')
        for number in range(index, min(len(plan['groups']), index + args.max_groups)):
            ok, expected = build.run_group(runtime, out, number, plan['groups'][number],
                POLICY, deadline, lock, args.plan_sha256, expected)
            if not ok:
                raise SystemExit('group failed; retain receipt; no automatic retry')


if __name__ == '__main__':
    main()
