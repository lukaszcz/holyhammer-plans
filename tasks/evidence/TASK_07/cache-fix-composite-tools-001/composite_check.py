#!/usr/bin/env python3
"""Check composite files against retained provider and 75fb integration graphs."""
import hashlib
import json
from pathlib import Path
import sys


def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def compare(runtime, profile, integration):
    runtime = Path(runtime).resolve(strict=True)
    differences = []
    def regular(name, sha, resolved=None):
        path = Path(name)
        if not path.is_absolute() or not path.is_relative_to(runtime):
            raise ValueError('graph path outside runtime: ' + name)
        try:
            actual = path.resolve(strict=True)
            if not actual.is_relative_to(runtime) or not actual.is_file():
                raise ValueError('resolved path outside runtime')
            if resolved is not None and str(actual) != resolved:
                differences.append({'path': name, 'kind': 'resolved-path'})
            if digest(path) != sha:
                differences.append({'path': name, 'kind': 'content'})
        except (OSError, ValueError):
            differences.append({'path': name, 'kind': 'missing-or-unsafe'})
    for name, sha in profile['files'].items():
        regular(name, sha)
    for name, target in profile['links'].items():
        path = Path(name)
        if not path.is_absolute() or not path.is_relative_to(runtime):
            raise ValueError('profile link outside runtime: ' + name)
        try:
            if not path.is_symlink() or str(path.readlink()) != target:
                differences.append({'path': name, 'kind': 'link'})
        except OSError:
            differences.append({'path': name, 'kind': 'missing-link'})
    for name, info in integration['full_heap_graph'].items():
        regular(name, info['sha256'], info['resolved'])
    return {'profile_files': len(profile['files']), 'profile_links': len(profile['links']),
            'integration_files': len(integration['full_heap_graph']), 'differences': differences,
            'scope': ('comparison of previously frozen static graphs, including links; '
                      'does not prove unrecorded dynamic reads')}


def main():
    if len(sys.argv) != 7:
        raise SystemExit('usage: composite_check.py RUNTIME PROFILE SHA INTEGRATION SHA OUTPUT')
    runtime, profile, ph, integration, ih, output = sys.argv[1:]
    profile, integration, output = map(Path, (profile, integration, output))
    evidence = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07')
    if (not output.is_absolute() or output.exists() or output.is_symlink() or
            output == evidence or not output.is_relative_to(evidence) or
            output.parent.resolve(strict=True) != output.parent or
            any(output == p.resolve(strict=True) or output.is_relative_to(p.resolve(strict=True)) or
                p.resolve(strict=True).is_relative_to(output) for p in (profile, integration))):
        raise ValueError('unsafe output')
    if digest(profile) != ph or digest(integration) != ih:
        raise ValueError('graph input differs')
    result = compare(runtime, json.loads(profile.read_bytes()), json.loads(integration.read_bytes()))
    if digest(profile) != ph or digest(integration) != ih:
        raise ValueError('graph input changed')
    with output.open('x') as stream:
        json.dump(result, stream, indent=2, sort_keys=True)
        stream.write('\n')
    if result['differences']:
        raise ValueError('composite graph differs')


if __name__ == '__main__':
    main()
