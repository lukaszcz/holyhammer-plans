#!/usr/bin/env python3
"""Seal blocked semantic evidence; read-only inputs, no native launch."""
import importlib.util
import json
from pathlib import Path
import shutil

HERE = Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location(
    'semantics', HERE / 'semantics.py')
s = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(s)
BASE = s.DEFAULT.parent


def main():
    out = BASE / 'semantics-qualification-seal-010'
    out.mkdir(exist_ok=False)
    retained = out / 'sources'
    retained.mkdir()
    for name in ('semantics.py', 'semantics-native.py', 'semantics-partial.py',
                 'semantics-seal.py', 'test_semantics.py', 'qualification.sml',
                 'qualification-candidate.sml', 'semantics-audit.md',
                 'semantics-qualification-report.md'):
        shutil.copyfile(HERE / name, retained / name)
    manifests = {}
    for directory in sorted(BASE.glob('semantics-native-???')):
        s.verify_preparation(directory)
        manifests[str(directory / 'manifest.json')] = s.sha(
            directory / 'manifest.json')
    epoch = BASE / 'engineering-001'
    paths = list(retained.iterdir()) + list(HERE.glob('semantics*.log'))
    paths += [HERE / 'semantics-descriptor-difference-009.json']
    for directory in epoch.glob('qualification/semantics-*'):
        paths += [p for p in directory.rglob('*') if p.is_file()]
    for directory in epoch.glob('work/semantics*'):
        paths += [p for p in directory.rglob('*') if p.is_file()]
    s.require(not (epoch / 'work/semantics-n007/qualified-fixture.json').exists(),
              'qualified fixture must not exist')
    identities = {str(p): dict(sha256=s.sha(p), bytes=p.stat().st_size)
                  for p in sorted(set(paths))}
    s.put(out / 'manifest.json', dict(
        schema='TASK18-blocked-semantic-qualification-v1',
        native_qualified=False, launch_ready=False, blocked=True,
        preparations=manifests, files=identities,
        partial_fixture=str(epoch / 'work/semantics-n007/'
                            'independent-oracle-partial-fixture.json'),
        blocker='portable descriptor identity depends on namespace order'))
    print(json.dumps(dict(seal=str(out), manifest_sha256=s.sha(
        out / 'manifest.json'), native_qualified=False), sort_keys=True))


if __name__ == '__main__':
    main()
