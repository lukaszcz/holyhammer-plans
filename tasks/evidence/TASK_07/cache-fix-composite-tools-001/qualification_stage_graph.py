#!/usr/bin/env python3
"""Bind a staged qualifier's conservative loader closure in the current view."""
import argparse
import hashlib
import json
from pathlib import Path
import sys
import types


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def load(path, expected, name):
    raw = path.read_bytes()
    if path.is_symlink() or hashlib.sha256(raw).hexdigest() != expected:
        raise ValueError('source differs: ' + str(path))
    module = types.ModuleType(name)
    module.__file__ = str(path)
    sys.modules[name] = module
    exec(compile(raw, str(path), 'exec'), module.__dict__)
    return module


def map_owner(value, mappings, overflow):
    for inner, outer, size in mappings:
        if outer <= value < outer + size:
            return inner + value - outer
    return overflow


def namespace_snapshot(expected):
    def mapping(name):
        return [tuple(map(int, line.split())) for line in
                Path('/proc/self/' + name + '_map').read_text().splitlines()]
    uid_map, gid_map = mapping('uid'), mapping('gid')
    uid_overflow = int(Path('/proc/sys/kernel/overflowuid').read_text())
    gid_overflow = int(Path('/proc/sys/kernel/overflowgid').read_text())
    result = {}
    for name, row in expected.items():
        if not isinstance(row, dict):
            result[name] = row
            continue
        item = dict(row)
        item['uid'] = map_owner(row['uid'], uid_map, uid_overflow)
        item['gid'] = map_owner(row['gid'], gid_map, gid_overflow)
        result[name] = item
    return result


def audit(runtime, target, paths, loader, stage, closure, support):
    runtime = runtime.resolve(strict=True)
    if (not target.is_absolute() or not target.is_relative_to(runtime) or
            target.is_symlink() or target.resolve(strict=True) != target):
        raise ValueError('invalid qualification target')
    if support.snapshot(target) != namespace_snapshot(stage['files']):
        raise ValueError('staged qualifier differs')
    if (not paths or any(not p.is_absolute() or not p.resolve(strict=True).is_relative_to(runtime)
                         for p in paths)):
        raise ValueError('invalid provider load paths')
    roots = ['RunSelftest', 'Qualification', 'testutils', 'Reference',
             'TrackedLoad', 'TieWitness', 'numLib']
    if set(loader['loaded']) & (set(roots) - {'testutils'}):
        raise ValueError('qualifier module was already loaded in the heap')
    files = set(closure.closure(runtime, target, [target, *paths], roots,
                                loader['loaded']))
    files.add(target / 'RunEntry.sml')
    for path in list(files):
        if path.name.endswith('Theory.sml'):
            data = path.with_suffix('.dat')
            if not data.is_file():
                raise ValueError('missing theory data: ' + str(data))
            files.add(data)
    links = {}
    for path in files:
        if not path.is_absolute() or not path.is_relative_to(runtime):
            raise ValueError('closure path escapes runtime: ' + str(path))
        current = runtime
        for component in path.relative_to(runtime).parts:
            current /= component
            if current.is_symlink():
                if not current.resolve(strict=True).is_relative_to(runtime):
                    raise ValueError('closure symlink escapes runtime: ' + str(current))
                links[str(current)] = str(current.readlink())
    identities = closure.identities(files)
    if support.snapshot(target) != namespace_snapshot(stage['files']):
        raise ValueError('staged qualifier changed')
    return {'roots': roots, 'files': identities, 'links': links,
            'scope': 'static qualifier closure; dynamic reads are not traced'}


def main():
    p = argparse.ArgumentParser()
    for key in ('runtime', 'target', 'paths', 'loader', 'stage', 'closure-source',
                'support-source', 'output'):
        p.add_argument('--' + key, type=Path, required=True)
    for key in ('paths-sha256', 'loader-sha256', 'stage-sha256', 'closure-sha256',
                'support-sha256'):
        p.add_argument('--' + key, required=True)
    a = p.parse_args()
    inputs = ((a.paths, a.paths_sha256), (a.loader, a.loader_sha256),
              (a.stage, a.stage_sha256))
    if any(path.is_symlink() or digest(path) != value for path, value in inputs):
        raise ValueError('qualifier graph input differs')
    closure = load(a.closure_source, a.closure_sha256, 'task07_qualifier_loader_closure')
    support = load(a.support_source, a.support_sha256, 'task07_qualifier_stage_support')
    paths = [Path(line) for line in a.paths.read_text().splitlines() if line]
    result = audit(a.runtime, a.target, paths, json.loads(a.loader.read_bytes()),
                   json.loads(a.stage.read_bytes()), closure, support)
    if any(digest(path) != value for path, value in inputs) or \
            digest(a.closure_source) != a.closure_sha256 or \
            digest(a.support_source) != a.support_sha256:
        raise ValueError('qualifier graph input changed')
    with a.output.open('x') as out:
        json.dump(result, out, indent=2, sort_keys=True)
        out.write('\n')


if __name__ == '__main__':
    main()
