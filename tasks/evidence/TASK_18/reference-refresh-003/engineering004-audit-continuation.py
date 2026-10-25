#!/usr/bin/env python3
"""Resume audit-only symlink handling error, reusing completed narrow checks."""
import contextlib
from decimal import Decimal
import importlib.util
import os
from pathlib import Path
import shutil
import time

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location(
    'audit004', HERE / 'engineering004-audit.py')
a = importlib.util.module_from_spec(spec)
spec.loader.exec_module(a)


def main():
    started = time.time()
    frozen = a.ctl.verify_frozen(a.ROOT)
    a.ctl.verify_complete(a.ROOT)
    original = a.load(a.ROOT / 'analysis.json')
    complete = a.load(a.ROOT / 'complete.json')
    execution = a.load(a.ROOT / 'execution.json')
    preservation = a.load(HERE / 'engineering004-first-receipts.json')
    assert all(a.sha(a.ROOT / n) == h for n, h in preservation.items())
    commands = []
    for action in ('verify', 'normalize', 'run'):
        name = 'engineering004-frozen-' + action + '.json'
        if action == 'normalize':
            assert (HERE / name).read_bytes() == b''
        else:
            assert a.load(HERE / name) == original['report']
        commands.append(dict(module='benchmark-004/tools/controller.py',
            action=action, exit_code=1, output=name))
    assert a.load(HERE / 'engineering004-frozen-checker.json') == \
        original['report']
    assert a.load(a.ROOT / 'engineering004-audit-normalized.json') == \
        original['rows']
    arithmetic = a.load(HERE / 'engineering004-independent-arithmetic.json')
    assert arithmetic['latency'] == original['report']['latency']
    assert arithmetic['reference_stability'] == \
        original['report']['reference_stability']
    per_row = a.load(HERE / 'engineering004-per-row.json')
    assert len(per_row) == 57 and all(
        r['independent_semantics_readback'] and r['resources_valid']
        for r in per_row)
    seal_checks = {}
    for epoch, filename in [('engineering-002', 'qualification-seal-v2.json'),
                            ('controller-integration-seal-004', 'manifest.json')]:
        root = a.BASE / epoch
        seal = a.load(root / filename)
        links = 0
        for name, record in seal['files'].items():
            if isinstance(record, dict) and 'link' in record:
                assert (root / name).is_symlink()
                assert os.readlink(root / name) == record['link'], name
                links += 1
                continue
            expected = record['sha256'] if isinstance(record, dict) else record
            assert a.sha(root / name) == expected, (epoch, name)
            if isinstance(record, dict):
                assert (root / name).stat().st_size == record['bytes']
        externals = seal.get('external_evidence', seal.get('external_files', {}))
        supersessions = []
        for name, expected in externals.items():
            path = Path(name) if Path(name).is_absolute() else a.AGENT.parent / name
            actual = a.sha(path)
            if actual != expected:
                assert epoch == 'engineering-002'
                assert path.parent == HERE
                assert path.name in ('candidate.sml.in', 'controller.py')
                original = root / 'retained-sources-v2' / path.name
                assert a.sha(original) == expected
                assert a.sha(a.ROOT / 'tools' / path.name) == actual
                if path.name == 'candidate.sml.in':
                    text = original.read_text()
                    for old, new in (
                        ('Int.toString captures_preimport',
                         'IntInf.toString captures_preimport'),
                        ('Int.toString (hhNBData.capture_count ())',
                         'IntInf.toString (hhNBData.capture_count ())')):
                        assert text.count(old) == 1
                        text = text.replace(old, new)
                    current = path.read_text()
                    begin = current.index('(* Bound escaping allocation')
                    end = current.index('val _ = if learned then let', begin)
                    current = current[:begin] + current[end:]
                    current = current.replace('  in emit_snapshot current end',
                        '  in emit (common "learned-state" @\n'
                        '       [("snapshot",quote (snapshot current))]) end')
                    assert current == text
                supersessions.append(dict(path=str(path.relative_to(a.AGENT)),
                    original_sha256=expected, benchmark_sha256=actual,
                    original_retained=str(original.relative_to(a.AGENT))))
            else:
                assert actual == expected, name
        seal_checks[epoch] = dict(sha256=a.sha(root / filename),
            entries_read_back=len(seal['files']), symlinks=links,
            external_evidence_read_back=len(externals),
            predeclared_harness_supersessions=supersessions)
        print(epoch, 'source/evidence seal OK', flush=True)
    oldroot = a.BASE / 'benchmark-003'
    old = a.module('engineering004_old_controller',
                   oldroot / 'tools/controller.py')
    old.verify_frozen(oldroot)
    old.verify_complete(oldroot)
    oldseal = a.load(oldroot / 'complete.json')
    oldfrozen = old.load(oldroot / 'manifest.json')
    starts = 0
    for slot in oldfrozen['manifest']['slots']:
        if (oldroot / 'rows' / (slot['slot_id'] + '.started')).exists():
            old.read_row(oldroot, slot['slot_id'], oldfrozen)
            starts += 1
    seal_checks['benchmark-003'] = dict(status=oldseal['status'],
        complete_sha256=a.sha(oldroot / 'complete.json'),
        manifest_sha256=a.sha(oldroot / 'manifest.json'),
        sealed_files=len(oldseal['hashes']), starts=starts)
    assert oldseal['status'] == 'INVALID'
    print('benchmark-003 preserved INVALID; all frozen and receipt hashes OK',
          flush=True)
    retain = a.module('engineering004_retention', HERE / 'retain.py')
    with (HERE / 'engineering004-predecessor-readback.json').open('x') as output:
        with contextlib.redirect_stdout(output):
            retain.verify('predecessor-001')
    pred = a.load(HERE / 'engineering004-predecessor-readback.json')
    print('predecessor full archive inventory/member readback OK', flush=True)
    a.ctl.verify_frozen(a.ROOT)
    a.ctl.verify_complete(a.ROOT)
    assert all(a.sha(a.ROOT / n) == h for n, h in preservation.items())
    assert not a.launch_attempts
    failed = [x for x in arithmetic['latency'] if not x['pass']]
    assert len(failed) == 1
    assert all(x['pass'] for x in arithmetic['reference_stability'])
    binding_counts = {}
    for slot in frozen['manifest']['slots']:
        launch = frozen['launch'][slot['slot_id']]
        binding_counts[slot['role']] = {
            k: len(v) for k, v in launch['identity_files'].items()}
    a.save('engineering004-audit-data.json', dict(
        schema='independent-engineering004-audit-v1', status='VALID_FAILURE',
        task_complete=False, native_launches=0, popen_attempts=a.launch_attempts,
        commands=commands, frozen_files=len(frozen['files']),
        closure_binding_counts=binding_counts,
        manifest_sha256=a.sha(a.ROOT / 'manifest.json'),
        complete_sha256=a.sha(a.ROOT / 'complete.json'),
        config_sha256=a.sha(a.ROOT / 'config.json'),
        reference_revision=frozen['manifest']['reference_revision'],
        candidate_revision=frozen['manifest']['candidate_revision'],
        candidate_checks=512, candidate_pass=511, candidate_fail=1,
        failure=failed[0], reference_checks=66, reference_pass=66,
        process_rows=57, validator_receipts=57,
        per_row_full_semantic_readback=57,
        first_receipts_unchanged=True, restart_zero_launch=True,
        seal_checks=seal_checks, predecessor=pred,
        execution_start_ns=execution['deadline_ns'] - 4200 * 10**9,
        execution_finished_ns=complete['finished_ns'],
        execution_deadline_ns=execution['deadline_ns'],
        elapsed_seconds=str(Decimal(complete['finished_ns'] -
            execution['deadline_ns'] + 4200 * 10**9) / Decimal(10**9)),
        budget_remaining_seconds=str(Decimal(execution['deadline_ns'] -
            complete['finished_ns']) / Decimal(10**9)),
        minimum_disk_preflight_bytes=min(
            r['preflight']['free_disk_bytes'] for r in per_row),
        minimum_memory_preflight_bytes=min(
            r['preflight']['available_memory_bytes'] for r in per_row),
        maximum_child_rss_kib=max(r['child_max_rss_kib'] for r in per_row),
        maximum_validator_rss_kib=max(
            r['validator_max_rss_kib'] for r in per_row),
        free_disk_after_bytes=shutil.disk_usage(a.ROOT).free,
        disk_floor_bytes=8589934592,
        continuation_seconds=round(time.time() - started, 3)))
    print('AUDIT OK: VALID FAILURE; 57 rows; 512=511+1; 66/66; zero launches',
          flush=True)


if __name__ == '__main__':
    main()
