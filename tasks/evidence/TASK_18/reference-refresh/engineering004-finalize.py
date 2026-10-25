#!/usr/bin/env python3
"""Publish exclusive compact audit report, binding all supporting evidence."""
from decimal import Decimal
import hashlib
import json
from pathlib import Path
import shutil
import sys

H = Path(__file__).resolve().parent
A = next(p for p in H.parents if p.name == '.agent-files')
B = A / 'artifacts/task31/reference-refresh/benchmark-004'
sys.dont_write_bytecode = True
sys.path.insert(0, str(B / 'tools'))
import semantics


def sha(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b''):
            h.update(chunk)
    return h.hexdigest()


def load(path):
    return json.loads(path.read_bytes())


def main():
    data = load(H / 'engineering004-audit-data.json')
    frozen = load(B / 'manifest.json')
    original = load(B / 'analysis.json')
    assert data['status'] == 'VALID_FAILURE' and not data['task_complete']
    inputs = {}
    for path in sorted((B / 'inputs').iterdir()):
        actual = sha(path)
        assert actual == frozen['files']['inputs/' + path.name]
        if path.name != 'paths.txt':
            assert actual == semantics.HASHES[path.name]
        inputs[path.name] = dict(sha256=actual, bytes=path.stat().st_size,
            fixed_original=path.name != 'paths.txt')
    rows = list((B / 'rows').iterdir())
    outputs = [B / n for n in {
        n for r in original['raw_rows'] for n in r['outputs']}]
    seal = load(B / 'complete.json')
    assert len(rows) == 399 and len(seal['hashes']) == 401
    first = load(H / 'engineering004-first-receipts.json')
    assert all(sha(B / name) == h for name, h in first.items())
    identities = {}
    for role in ('candidate', 'reference'):
        s = next(s for s in frozen['manifest']['slots'] if s['role'] == role)
        identities[role] = s['identities']
    artifacts = sorted(H.glob('engineering004-*'))
    artifacts += [B / 'engineering004-audit-normalized.json']
    inventory = {str(p.relative_to(A)): dict(sha256=sha(p),
        bytes=p.stat().st_size) for p in artifacts if p.is_file()}
    result = dict(data)
    result.pop('predecessor')
    pred = data['predecessor']
    result['predecessor_readback'] = {k: v for k, v in pred.items()
        if k != 'gaps_requiring_regenerate_or_exact_recovery'}
    result['predecessor_readback']['primary_gap_count'] = len(
        pred['gaps_requiring_regenerate_or_exact_recovery'])
    result.update(
        report='tasks/evidence/TASK_18/reference-refresh/engineering004-audit.md',
        benchmark='artifacts/task31/reference-refresh/benchmark-004',
        final_certification=False, engineering_reaccepted=False,
        failure_discardable_as_noise=False, unchanged_retry_allowed=False,
        source_checker_or_product_modified=False,
        independent_arithmetic_matches_all_fields=True,
        independent_arithmetic_calls_checker_statistics=False,
        candidate_decision_formula='16 * (4 + 16 + 12) = 512',
        reference_decision_formula='3 * 10 * 2 + 3 * 2 = 66',
        observations=dict(cold=57, warm=9120, total=9177,
            candidate_processes=48, reference_processes=9,
            candidate_warm_per_goal_per_arm=60,
            reference_warm_per_goal=180, candidate_cold_per_arm=3,
            learned_state_full_snapshots=24),
        failure_p95_candidate_rank=57, failure_p95_reference_rank=171,
        failure_candidate_ceiling_seconds=str(Decimal('1.10') *
            Decimal(data['failure']['reference'])),
        consumed_inputs=inputs,
        representative_closure_identities=identities,
        qualified_fixture_sha256=frozen['files']['qualification/fixture.json'],
        retained_inventory=dict(row_files=len(rows),
            completion_inventory_entries=len(seal['hashes']),
            row_bytes=sum(p.stat().st_size for p in rows),
            reference_corpus_exports=len(outputs),
            reference_corpus_bytes=sum(p.stat().st_size for p in outputs)),
        resource_policy=frozen['policy'],
        heap_resources=frozen['manifest']['resources'],
        disk_closure_free_bytes=shutil.disk_usage(B).free,
        disk_space_dynamic=True, compression_performed=False,
        deletion_performed=False, off_host_backup=False,
        storage_failure_domain='local same-filesystem retained files/hardlinks',
        coverage_gaps=[
            dict(id='latency', status='OPEN',
                action='Implementation fix, affected validation, then a new '
                       'frozen comparison epoch; no unchanged retry.'),
            dict(id='R4-current-runtime', status='REGENERATE',
                historical_public_assertions=50,
                missing_historical_task22_generated_objects=124,
                missing_old_foundation_logs=1,
                action='Run volatile Duplicate provenance absent/existing, '
                       'non-mutation and save-refusal controls on actual '
                       'current frozen runtime, with complete retained receipts.'),
            dict(id='legacy-loss-record', status='PRESERVED_NOT_RECOVERED',
                historical_missing_reference_originals=26,
                missing_older_repair_heap=1,
                action='Do not claim recovered raw history or complete old '
                       'executable closure; amendment waives recovery-only gate.'),
            dict(id='actual-final-user-workflow', status='NOT_RUN_BY_AUDIT',
                action='Exercise final documented workflow on eventual accepted '
                       'frozen implementation/runtime and reconcile documentation.'),
            dict(id='final-certification-and-downstream', status='BLOCKED',
                final_sample_credit=0,
                action='TASK11/18 latency acceptance, TASK22 reconciliation, '
                       'TASK23+ final protocol remain outstanding.')],
        audit_only_failed_logs=[
            'engineering004-audit-run-001.log',
            'engineering004-audit-run-002.log',
            'engineering004-audit-run-003.log'],
        passing_continuation_log='engineering004-audit-run-004.log',
        evidence_inventory=inventory)
    path = H / 'engineering004-audit.json'
    with path.open('x') as f:
        json.dump(result, f, sort_keys=True, indent=2)
        f.write('\n')
    assert load(path)['candidate_fail'] == 1
    for name, item in inventory.items():
        assert sha(A / name) == item['sha256']
    print('Published', str(path.relative_to(A)))
    print('VALID FAILURE; 57 full rows; 511/512; reference 66/66; no task complete')


if __name__ == '__main__':
    main()
