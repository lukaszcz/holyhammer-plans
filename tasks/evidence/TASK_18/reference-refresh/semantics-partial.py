#!/usr/bin/env python3
"""Read-only blocker evidence; NEVER publishes a qualified fixture.

The partial file preserves the independent oracle for controller development,
not benchmark admission. Full semantics.py check remains fail-closed.
"""
import argparse
import importlib.util
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location('semantics', HERE / 'semantics.py')
s = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(s)


def check(out, diagnostic, fixture):
    manifest = s.verify_preparation(out)
    controls = manifest['native']
    runtime = Path(controls['epoch'])
    oracle, candidate = Path(controls['oracle']), Path(controls['candidate'])
    arms = [('E', m) for m in s.METHODS] + [('R', 'knn'), ('R', 'mepo')]
    s.check_native_receipts(out, oracle, candidate, runtime, arms=arms)
    result = s.check_candidate(out, oracle, candidate, arms=arms)
    s.require(result['native_qualified'] is False and
              result['comparisons'] == 48, 'partial coverage')
    dm = s.verify_preparation(diagnostic)
    dc = dm['native']
    receipt = runtime / 'qualification' / dc['labels']['R-nb']
    start = json.loads((receipt / 'started.json').read_text())
    end = json.loads((receipt / 'exit.json').read_text())
    s.require(end['returncode'] == 1 and end['output_sha256'] ==
              s.sha(receipt / 'output.log'), 'retained diagnostic failure')
    expected = [str(runtime / 'work/candidate/bin/hol'), 'run',
        '--holstate=' + str(runtime / 'runtime/candidate-clock.state'),
        '--minheap=4096', '--maxheap=4096', '--gcthreads=1',
        'candidate-selftest']
    s.require(start['inner_argv'] == expected and
              start['environment']['HHREF_PATHS'] == dc['paths'] and
              s.sha(dc['paths']) == dc['paths_sha256'] and
              start['cwd'] == str(diagnostic) and
              start['environment']['HHSEM_INPUTS'] ==
              str(Path(dm['source']) / 'inputs') and
              start['environment']['HHREF_STATE'] == 'R' and
              start['environment']['HHREF_METHOD'] == 'nb' and
              start['environment']['HHSEM_OUTPUT'] == dc['candidate'],
              'diagnostic command controls')
    root = Path(dc['candidate'])
    public = json.loads((root / 'R-nb-restore.json').read_text())
    live = json.loads((root / 'R-nb-descriptor.json').read_text())
    image = s.checkpoint((Path(dm['source']) / 'inputs/R.delta').read_bytes())
    old, = image['descriptors']
    s.require(public['result'] == 'loaded' and public['active'] == 0 and
              len(public['inactive_reasons']) == 1024 and
              all(reason == 'theory revision/closure or owning session changed'
                  for _, reason in public['inactive_reasons']),
              'actual all-inactive public result')
    s.require(live['portable'] is True and old['session'] is None and
              live['session'] is None, 'both contexts portable')
    s.require(all(old[k] == live[k] for k in old if k != 'namespace') and
              old['namespace'] != live['namespace'] and
              sorted(old['namespace']) == sorted(live['namespace']),
              'descriptor difference must be namespace ORDER ONLY')
    static = json.loads((out / 'static.json').read_text())
    directories = [oracle, candidate, root, receipt]
    for arm in ['oracle'] + [st + '-' + m for st, m in arms]:
        directories.append(runtime / 'qualification' / controls['labels'][arm])
    evidence = {str(p): s.sha(p) for directory in directories
                for p in directory.iterdir() if p.is_file()}
    for p in (out / 'manifest.json', diagnostic / 'manifest.json',
              Path(controls['paths']), Path(dc['paths'])):
        evidence[str(p)] = s.sha(p)
    value = dict(result, native_qualified=False, launch_ready=False,
        blocked=True, blocker='portable namespace descriptor is order-sensitive',
        checked_public_arms=[st + '-' + m for st, m in arms],
        required_public_arms=16, checked_public_arms_count=len(arms),
        partial_only=True, controller_admissible=False,
        rankings=s.check_oracle(out, oracle),
        snapshots={st: s.snapshot_projection(p)
                   for st, p in static['states'].items()},
        snapshot_status='independent intended projections; R/G/M public '
                        'activation NOT qualified',
        evidence=evidence, preparation_sha256=s.sha(out / 'manifest.json'),
        diagnostic_preparation_sha256=s.sha(diagnostic / 'manifest.json'),
        checker_sha256=s.sha(HERE / 'semantics.py'),
        partial_checker_sha256=s.sha(Path(__file__)))
    s.put(fixture, value)
    print(json.dumps({k: value[k] for k in ('native_qualified', 'launch_ready',
        'blocked', 'blocker', 'comparisons', 'checked_public_arms_count')},
        sort_keys=True))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--out', type=Path, required=True)
    p.add_argument('--diagnostic', type=Path, required=True)
    p.add_argument('--fixture', type=Path, required=True)
    a = p.parse_args()
    check(a.out.resolve(), a.diagnostic.resolve(), a.fixture.resolve())


if __name__ == '__main__':
    main()
