#!/usr/bin/env python3
"""Freeze checked anonymous workloads, NOT a learned-state file format."""
import argparse
import hashlib
import json
from pathlib import Path

SIZES = (1024, 4096, 8192)
MAX_FEATURES = 512
MAX_PREMISES = 128
MAX_PAIRS_PER_OBSERVATION = 4096
MAX_TOTAL_PAIRS = 16777216


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def construct(audit_path, goals_path, qualification_path):
    raw = [json.loads(s) for s in audit_path.read_text().splitlines()]
    qualified = [json.loads(s) for s in qualification_path.read_text().splitlines()]
    excluded = {f'{thy}Theory.{name}' for _, thy, name, _ in
                (s.split('\t') for s in goals_path.read_text().splitlines())}
    candidates = [r for r in raw if r['kind'] == 'candidate']
    qs = [r for r in qualified if r['kind'] == 'qualification']
    if [r['name'] for r in candidates] != [r['name'] for r in qs]:
        raise ValueError('qualification does not cover exact ordered population')
    byname = {r['name']: r for r in qs}
    rows = [r for r in qualified if r['kind'] == 'state_observation']
    if len(rows) != max(SIZES):
        raise ValueError(('wrong checked observation count', len(rows)))
    for r in rows:
        names, features = r['premises'], r['features']
        if not r['checked'] or not r['anonymous'] or len(names) != len(set(names)):
            raise ValueError('not a complete checked anonymous proof')
        if any(n in excluded or n not in byname or byname[n]['definition'] or
               not byname[n]['all_premises_resolved'] or
               byname[n]['original_dependency_count'] > 20 for n in names):
            raise ValueError('ineligible source proof')
        if (len(features) > MAX_FEATURES or len(names) > MAX_PREMISES or
                len(features)*len(names) > MAX_PAIRS_PER_OBSERVATION):
            raise ValueError('dimension limit')
        if features != sorted(set(features)):
            raise ValueError('noncanonical feature vector')
    summaries = {}
    for n in SIZES:
        prefix = rows[:n]
        pairs = sum(len(r['features']) * len(r['premises']) for r in prefix)
        if pairs > MAX_TOTAL_PAIRS:
            raise ValueError(('total pair limit', n, pairs))
        summaries[str(n)] = {
            'observations': n, 'unique_goal_documents': n,
            'feature_occurrences': sum(len(r['features']) for r in prefix),
            'unique_features': len({f for r in prefix for f in r['features']}),
            'premise_occurrences': sum(len(r['premises']) for r in prefix),
            'unique_premises': len({p for r in prefix for p in r['premises']}),
            'feature_premise_incidences': pairs,
            'max_features_per_observation': max(len(r['features']) for r in prefix),
            'max_premises_per_observation': max(len(r['premises']) for r in prefix)}
    return {'schema': 'task04-semantic-workload-v1',
        'audit_sha256': sha(audit_path), 'goals_sha256': sha(goals_path),
        'qualification_sha256': sha(qualification_path),
        'construction': 'admitted-order eligible non-definition non-pure human '
            'sources, intact complete resolution and original count <=20; '
            'exclude queries; consecutive cyclic supports of size '
            'max(2,min(20,source dependency count)); checked LIST_CONJ anonymous '
            'goal, not an ordinary/previous goal; dimension bounds; prefixes',
        'qualified_witness_total_before_nonpure_filter': sum(not r['definition'] and
            r['all_premises_resolved'] and r['original_dependency_count'] <= 20
            and bool(r['learned_premises']) and r['name'] not in excluded
            for r in qs),
        'sizes': summaries, 'ordered_observations': rows}


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    for name in ('audit', 'goals', 'qualification', 'output'):
        p.add_argument('--' + name, type=Path, required=True)
    a = p.parse_args()
    a.output.write_text(json.dumps(construct(a.audit, a.goals, a.qualification),
                                   indent=2, sort_keys=True) + '\n')
