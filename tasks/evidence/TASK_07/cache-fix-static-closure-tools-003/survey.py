#!/usr/bin/env python3
"""Conservative private-stage descriptor survey, not dynamic load proof.

Phase boundaries model only explicitly preloaded roots. Other dependencies are
traversed again, making this an overapproximation rather than a Meta.loadPlan
trace. The caller independently binds all inputs, approved roots and outputs.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path


def physical(path):
    path = Path(path)
    theory = len(path.stem) > len('Theory') and path.stem.endswith('Theory')
    if path.parent.name != 'sigobj' and (path.suffix in ('.ui', '.uo') or
            theory and path.suffix in ('.sig', '.sml', '.dat')):
        return path.parent / '.hol' / 'objs' / path.name
    return path


def canonical_dir(path):
    p = Path(path)
    if not p.is_absolute() or p.resolve(strict=True) != p or not p.is_dir():
        raise ValueError('directory must be canonical: ' + str(p))
    return p


def survey(request):
    runtime = canonical_dir(request['runtime'])
    module = canonical_dir(request['module_dir'])
    qualifier = canonical_dir(request['qualifier_dir'])
    adapter = canonical_dir(request['adapter_target'])
    if adapter != runtime / 'src/holyhammer/reference-direct':
        raise ValueError('adapter target differs')
    roots = (runtime, module, qualifier)
    if len(set(roots)) != 3 or any(a.is_relative_to(b) for a in roots for b in roots if a != b):
        raise ValueError('approved roots overlap')
    paths = [canonical_dir(p) for p in request['paths']]
    if not paths or paths[0] != qualifier or any(
            not p.is_relative_to(runtime) for p in paths[1:]):
        raise ValueError('provider path outside runtime')
    loaded = request['initial_loaded']
    if not isinstance(loaded, list) or any(not isinstance(x, str) for x in loaded):
        raise ValueError('invalid initial modules')
    required = ['mlFeature', 'mlThmData', 'mlNearestNeighbor', 'RunSelftest',
                'Qualification', 'Reference', 'TrackedLoad', 'TieWitness', 'numLib',
                'hhSlice', 'hhDirectKnn', 'DirectReference']
    if set(loaded) & set(required):
        raise ValueError('required module initially loaded')
    skip = set(loaded)
    files = {}
    source_map = {}
    phases = []

    def expand(text):
        s = text.replace('$(HOLDIR)', str(runtime))
        if '$(' in s or not s:
            raise ValueError('unsupported descriptor path: ' + text)
        return s

    def checked(path):
        logical = Path(path)
        resolved = logical.resolve(strict=True)
        if not logical.is_absolute() or not any(logical.is_relative_to(r) for r in roots):
            raise ValueError('logical path outside roots: ' + str(logical))
        if not any(logical.is_relative_to(r) and resolved.is_relative_to(r)
                   for r in roots) or not resolved.is_file():
            raise ValueError('physical path outside roots: ' + str(logical))
        raw = resolved.read_bytes()
        item = {'path': str(resolved), 'sha256': hashlib.sha256(raw).hexdigest()}
        files[str(logical)] = item
        return resolved

    def traverse(phase, phase_roots):
        queue = list(phase_roots)
        visited = set()
        before = set(files)
        while queue:
            name = queue.pop()
            expanded = expand(name)
            if Path(expanded).name in skip:
                continue
            for suffix in ('.ui', '.uo'):
                raw = Path(expanded + suffix)
                candidates = [raw] if raw.is_absolute() else [p / raw for p in [qualifier, *paths]]
                chosen = next((physical(c) for c in candidates if physical(c).is_file()), None)
                if chosen is None:
                    raise ValueError('missing descriptor: ' + expanded + suffix)
                real = checked(chosen)
                if real in visited:
                    continue
                visited.add(real)
                for line in chosen.read_text().splitlines():
                    if not line:
                        continue
                    value = expand(line)
                    if value.endswith(('.sig', '.sml')):
                        src = Path(value)
                        if not src.is_absolute():
                            src = qualifier / src
                        actual = physical(src)
                        checked(actual)
                        item = files[str(actual)]
                        for key in (line, value):
                            if key in source_map and source_map[key] != item:
                                raise ValueError('ambiguous source: ' + key)
                            source_map[key] = item
                    else:
                        queue.append(value)
        phases.append({'name': phase, 'new_paths': sorted(set(files) - before)})
        skip.update(Path(x).name for x in phase_roots)

    for name in ('mlFeature', 'mlThmData', 'mlNearestNeighbor'):
        traverse(name, [str(module / name)])
    traverse('RunSelftest', [str(qualifier / 'RunSelftest')])
    traverse('qualification', ['Qualification', 'testutils', 'numLib'])
    # These qualifier dependencies were observed loaded in the diagnostic;
    # the candidate entry independently requires them immediately before loads.
    skip.update({'Reference', 'TrackedLoad', 'TieWitness'})
    dynamic = [str(runtime / 'src/holyhammer/hhSlice'),
               str(runtime / 'src/holyhammer/hhDirectKnn'),
               str(adapter / 'DirectReference')]
    if request['dynamic_roots'] != dynamic:
        raise ValueError('candidate dynamic roots differ')
    for root in dynamic:
        traverse(Path(root).name, [root])
    callbacks = request['callbacks']
    if not isinstance(callbacks, list) or any(not isinstance(x, str) for x in callbacks):
        raise ValueError('invalid callbacks')
    mapped = {}
    for raw in callbacks:
        expanded = Path(expand(raw))
        if not expanded.is_absolute():
            raise ValueError('relative callback')
        logical = physical(expanded)
        if str(logical) not in files:
            raise ValueError('callback not in static closure: ' + raw)
        item = files[str(logical)]
        if raw in mapped and mapped[raw] != item:
            raise ValueError('ambiguous callback: ' + raw)
        mapped[raw] = item
    return {'schema': 'task07-private-static-closure-candidate-v3', 'phases': phases,
            'files': files, 'sources': source_map, 'callbacks': mapped,
            'scope': 'conservative static descriptor survey; not a dynamic loader trace'}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--request', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    a = parser.parse_args()
    request = json.loads(a.request.read_bytes())
    output = a.output
    if (not output.is_absolute() or output.parent.resolve(strict=True) != output.parent or
            output.exists() or output.is_symlink()):
        raise ValueError('unsafe or existing output')
    for root in (request['runtime'], request['module_dir'], request['qualifier_dir']):
        if output.is_relative_to(Path(root)):
            raise ValueError('output inside input root')
    result = survey(request)
    data = (json.dumps(result, sort_keys=True, indent=2) + '\n').encode()
    fd = os.open(output, os.O_WRONLY | os.O_CREAT | os.O_EXCL | getattr(os, 'O_NOFOLLOW', 0), 0o600)
    with os.fdopen(fd, 'wb') as stream:
        stream.write(data)


if __name__ == '__main__':
    main()
