#!/usr/bin/env python3
"""Publish cold-only decisions from the unchanged frozen full checker.

No native launch, alternate baseline, data filtering, or adjusted arithmetic.
"""
import collections
import json
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
AGENT = HERE.parents[3]
sys.path.insert(0, str(HERE.parent / 'storage-v2/driver'))
import controller as c


def location(epoch):
    return (str(epoch.relative_to(AGENT)) if epoch.is_relative_to(AGENT)
            else str(epoch))


def main():
    epoch = AGENT / c.load(HERE / 'freeze.json')['epoch']
    c.verify_complete(epoch)
    analysis = c.load(epoch / 'analysis.json')
    full = analysis['report']
    rows = analysis['rows']
    cold = [x for x in full['latency'] if x['boundary'] != 'warm']
    valid = (full['valid'] and len(rows) == 360 and len(cold) == 720 and
             all(r['status'] == 'complete' for r in rows))
    failures = [x for x in cold if not x['pass']]
    status = 'INVALID' if not valid else 'FAIL' if failures else 'PASS'
    counts = collections.Counter((r['role'], r['method'], r['state'])
                                 for r in rows if r['status'] == 'complete')
    arms = []
    for state in ('E', 'R', 'G', 'M'):
        for method in ('kNN', 'MePo', 'NB', 'MaSh', 'MeSh'):
            decisions = [x for x in cold if (x['method'], x['state']) ==
                         (method, state)]
            physical_state = 'E' if method in ('kNN', 'MePo') else state
            arms.append(dict(method=method, state=state,
                valid_observations=counts['candidate', method, physical_state],
                expected_observations=24,
                shared_physical_state=physical_state,
                pooled=[x for x in decisions if x['scope'] == 'pooled'],
                first_goal_failures=[x for x in decisions
                    if x['scope'] == 'first_goal' and not x['pass']],
                passed=sum(x['pass'] for x in decisions),
                decisions=len(decisions)))
    result = dict(status=status, collection_complete=len(rows) == 360 and
                  all(r['status'] == 'complete' for r in rows),
        cold_accepted=status == 'PASS', normal_rows=len(rows),
        valid_rows=sum(counts.values()), required_rows=360,
        reference_observations=counts['reference', 'kNN', 'E'],
        cold_passed=sum(x['pass'] for x in cold), cold_decisions=len(cold),
        cold_failures=failures, arms=arms,
        reference_passed=sum(x['pass'] for x in full['reference_stability']),
        reference_decisions=len(full['reference_stability']),
        reference_stability=full['reference_stability'], errors=full['errors'],
        source=c.load(HERE / 'freeze.json')['source'],
        raw_location=location(epoch),
        exact_outputs='row log.gz contains every ranked list and exact learned '
            'snapshot; reference work/slot/corpus.jsonl.gz preserves full '
            'raw/admitted/context/dependency audit; original raw hashes in '
            'sealed rows/*.json; storage-v2/driver/retained.py reads archives',
        populations='natural and matched reference share only the identical '
            'audited ordinary corpus/order/features/dependencies (TASK23 proof)',
        caches='qualified native ordinary filesystem/payload/outputs tmpfs; '
            'proc/sys/dev live; outside bootstrap caches UNKNOWN; '
            'cold means fresh process',
        warm='collected for TASK25 reuse; no warm acceptance claimed',
        failed_attempts=[r for r in analysis['raw_rows']
                         if r['status'] != 'complete'])
    c.put(HERE / 'cold-report.json', result)
    print(json.dumps({k: v for k, v in result.items() if k not in
        ('arms', 'reference_stability', 'cold_failures', 'failed_attempts')},
        sort_keys=True))
    return {'PASS': 0, 'FAIL': 1, 'INVALID': 2}[status]


if __name__ == '__main__':
    sys.exit(main())
