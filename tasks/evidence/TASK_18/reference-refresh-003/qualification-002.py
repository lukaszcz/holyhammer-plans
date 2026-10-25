#!/usr/bin/env python3
"""Seal/read back fixed-runtime qualification. Never launch native code.

seal is exclusive. verify rehashes retained evidence, does not rerun expensive
independent semantic algorithms or republish a fixture. No matrix authority.
"""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import shutil

HERE = Path(__file__).resolve().parent


def module(name):
    spec = importlib.util.spec_from_file_location(name, HERE / (name + '.py'))
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


s = module('semantics')
r = module('runtime')
BASE = r.BASE
EPOCH = BASE / 'engineering-002'
PREP = BASE / 'semantics-native-010'
SEAL = EPOCH / 'qualification-seal-v2.json'
TOOLS = [
    'runtime.py', 'runtime.sh.in', 'runtime-selftest.sml',
    'runtime-hook-selftest.sml', 'test_runtime.py', 'semantics.py',
    'semantics-native.py', 'test_semantics.py', 'qualification.sml',
    'qualification-candidate.sml', 'qualification-002.py',
    'candidate.sml.in', 'reference.sml.in', 'controller.py', 'checker.py',
    'runtime-semantics-report-002.md', 'matrix-setup-002.md',
    'semantics-errors-002.json']


def check():
    r.verify(EPOCH)
    r.verify(BASE / 'engineering-001')
    manifest = s.verify_preparation(PREP)
    c = manifest['native']
    s.check_native_receipts(PREP, Path(c['oracle']), Path(c['candidate']),
                            EPOCH)
    fixture = json.loads((EPOCH / 'qualified-fixture.json').read_text())
    s.require(fixture['native_qualified'] is True and
              fixture['comparisons'] == 128 and
              fixture['independent_all_method_ranking_parity'] is True and
              fixture['launch_ready'] is False, 'qualified semantic fixture')
    s.require(fixture['checker_sha256'] == s.sha(HERE / 'semantics.py') and
              fixture['preparation_sha256'] == s.sha(PREP / 'manifest.json')
              and fixture['receipt_controls'] == c, 'fixture identities')
    for path, digest in fixture['evidence'].items():
        s.require(s.sha(path) == digest, 'fixture output changed: ' + path)
    source = json.loads((EPOCH / 'candidate-source.json').read_text())
    s.require(source['commit'] == r.PINNED_CANDIDATE, 'candidate commit')
    checked, omitted = 0, []
    for name, row in source['files'].items():
        if name.startswith('.agent-files/'):
            omitted.append(name)
            continue
        path = EPOCH / 'work/candidate' / name
        data = (str(path.readlink()).encode() if path.is_symlink()
                else path.read_bytes())
        if name == r.SOURCE:
            data = r.inverse(data)
        s.require(hashlib.sha256(data).hexdigest() == row['sha256'],
                  'pinned source readback: ' + name)
        checked += 1
    return dict(candidate_commit=source['commit'],
        checked_tracked_sources=checked,
        deliberately_omitted_tracked_agent_evidence=omitted,
        native_qualified=True, comparisons=128, public_processes=16,
        oracle_processes_relaunched=0, timed_matrix_launched=False,
        fixture_sha256=s.sha(EPOCH / 'qualified-fixture.json'))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('action', choices=['seal', 'verify'])
    args = p.parse_args()
    result = check()
    if args.action == 'seal':
        s.require(not SEAL.exists(), 'seal already exists')
        retained = EPOCH / 'retained-sources-v2'
        retained.mkdir(exist_ok=False)
        for name in TOOLS:
            shutil.copyfile(HERE / name, retained / name)
        evidence = {}
        for pattern in ['*-002.log', '*-002-final.log', '*-010.log',
                        '*-010-v2.log']:
            for path in HERE.glob(pattern):
                # Closure's own redirected stdout is still being written.
                # Never hash a log while its producing harness consumes it.
                if not path.name.startswith('qualification-'):
                    evidence[str(path)] = s.sha(path)
        fix = BASE / 'namespace-fix-001'
        for name in ['REPORT.md', 'readback.json', 'source-final.json',
                     'commit.patch', 'seal.json']:
            evidence[str(fix / name)] = s.sha(fix / name)
        evidence[str(PREP / 'manifest.json')] = s.sha(PREP / 'manifest.json')
        for name in TOOLS:
            evidence[str(HERE / name)] = s.sha(HERE / name)
        s.put(SEAL, dict(result, schema='TASK18-fixed-qualification-v1',
            files=r.inventory(EPOCH), external_evidence=evidence,
            semantic_receipts='qualification/semantics-*-n010',
            independent_oracle=manifest_oracle(),
            broad_validation_reuse=str(fix / 'REPORT.md')))
    else:
        seal = json.loads(SEAL.read_text())
        for name, identity in seal['files'].items():
            path = EPOCH / name
            if 'link' in identity:
                good = (path.is_symlink() and
                        str(path.readlink()) == identity['link'])
            else:
                good = path.is_file() and s.sha(path) == identity['sha256']
            s.require(good, 'sealed qualification changed: ' + str(path))
        for path, digest in seal['external_evidence'].items():
            s.require(s.sha(path) == digest, 'sealed evidence: ' + path)
    summary = {k: v for k, v in result.items()
               if k != 'deliberately_omitted_tracked_agent_evidence'}
    summary['omitted_agent_evidence_files'] = len(
        result['deliberately_omitted_tracked_agent_evidence'])
    print(json.dumps(dict(action=args.action, **summary), sort_keys=True))


def manifest_oracle():
    return s.verify_preparation(PREP)['native']['oracle_reuse']


if __name__ == '__main__':
    main()
