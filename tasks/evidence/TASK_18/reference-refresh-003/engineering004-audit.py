#!/usr/bin/env python3
"""Read-only native-free benchmark-004 audit; all exports are exclusive."""
import contextlib
from decimal import Decimal, localcontext, ROUND_HALF_EVEN
import hashlib
import importlib.util
import itertools
import json
from pathlib import Path
import shutil
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
AGENT = next(p for p in HERE.parents if p.name == '.agent-files')
BASE = AGENT / 'artifacts/task31/reference-refresh'
ROOT = BASE / 'benchmark-004'
launch_attempts = []


def forbidden(*args, **kwargs):
    launch_attempts.append(repr(args)[:200])
    raise AssertionError('Popen disabled by independent audit')


subprocess.Popen = forbidden
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / 'tools'))
import controller as ctl
import checker
import validator


def sha(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(chunk)
    return h.hexdigest()


def load(path):
    return json.loads(Path(path).read_bytes())


def encode(value):
    return (json.dumps(value, sort_keys=True, separators=(',', ':'),
                       ensure_ascii=True) + '\n').encode()


def save(name, value):
    path = HERE / name
    with path.open('x') as stream:
        json.dump(value, stream, indent=2, sort_keys=True)
        stream.write('\n')
    return str(path.relative_to(AGENT))


def module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


def summary(values):
    xs = sorted(Decimal(str(x)) for x in values)
    n = len(xs)
    assert n and all(x.is_finite() and x > 0 for x in xs)
    return {'n': n, 'median': (xs[(n - 1) // 2] + xs[n // 2]) / 2,
            'p95': xs[(95 * n + 99) // 100 - 1]}


def values(rows, boundary, goal=None):
    if goal is None:
        return [r[boundary + '_seconds'] for r in rows]
    return [v for r in rows for v in r['warm_seconds'][goal]]


def decisions(rows, goals):
    # Deliberately not checker.compare/summarize/_decisions/_stability.
    refs = [r for r in rows if r['role'] == 'reference']
    latency, stability = [], []

    def comparison(meta, rvalues, cvalues, ceiling, stats, target):
        r, c = summary(rvalues), summary(cvalues)
        for stat in stats:
            target.append(dict(meta, statistic=stat,
                reference_n=r['n'], candidate_n=c['n'],
                reference=str(r[stat]), candidate=str(c[stat]),
                ratio=str(c[stat] / r[stat]), ceiling=str(ceiling),
                **{'pass': c[stat] <= ceiling * r[stat]}))

    for state in ('E', 'R', 'G', 'M'):
        for method in ('kNN', 'MePo', 'NB', 'MeSh'):
            arm = [r for r in rows if r['role'] == 'candidate' and
                   r['state'] == state and r['method'] == method]
            meta = dict(state=state, method=method, scope='pooled')
            for boundary, goal in [('parent', None), ('postload', None)] + [
                    ('warm', g) for g in goals]:
                comparison(dict(meta, boundary=boundary, goal=goal),
                    values(refs, boundary, goal), values(arm, boundary, goal),
                    Decimal('1.10'), ('median', 'p95'), latency)
            for rotation in range(3):
                rg = [r for r in refs if r['rotation'] == rotation]
                cg = [r for r in arm if r['rotation'] == rotation]
                for boundary in ('parent', 'postload'):
                    comparison(dict(meta, scope='first_goal',
                        boundary=boundary, goal=goals[rotation]),
                        values(rg, boundary), values(cg, boundary),
                        Decimal('1.10'), ('median', 'p95'), latency)
    boundaries = [('parent', None), ('postload', None)] + [
        ('warm', g) for g in goals]
    for left, right in itertools.combinations(range(3), 2):
        for boundary, goal in boundaries:
            sums = [summary(values([r for r in refs if r['block'] == b],
                                   boundary, goal)) for b in (left, right)]
            for stat in ('median', 'p95'):
                low, high = sorted(s[stat] for s in sums)
                comparison(dict(scope='block_pair', blocks=[left, right],
                    boundary=boundary, goal=goal), [low], [high],
                    Decimal('1.05' if stat == 'median' else '1.10'),
                    (stat,), stability)
    for rotation in range(3):
        for boundary in ('parent', 'postload'):
            xs = [Decimal(x) for x in values(
                [r for r in refs if r['rotation'] == rotation], boundary)]
            comparison(dict(scope='first_goal', boundary=boundary,
                goal=goals[rotation]), [min(xs)], [max(xs)], Decimal('1.10'),
                ('p95',), stability)
            stability[-1]['statistic'] = 'max/min'
    return latency, stability


def main():
    started = time.time()
    disk_before = shutil.disk_usage(ROOT).free
    frozen = ctl.verify_frozen(ROOT)
    original = load(ROOT / 'analysis.json')
    complete = load(ROOT / 'complete.json')
    execution = load(ROOT / 'execution.json')
    preservation = dict(complete['hashes'])
    preservation.update({n: sha(ROOT / n) for n in (
        'complete.json', 'manifest.json', 'frozen.json')})
    save('engineering004-first-receipts.json', preservation)
    assert all(sha(ROOT / n) == h for n, h in preservation.items())
    commands = []
    for action in ('verify', 'normalize', 'run'):
        argv = [action, str(ROOT)]
        if action == 'normalize':
            argv += ['--output', 'engineering004-audit-normalized.json']
        name = 'engineering004-frozen-' + action + '.json'
        with (HERE / name).open('x') as output:
            with contextlib.redirect_stdout(output):
                rc = ctl.main(argv)
        assert rc == 1, (action, rc)
        commands.append(dict(module=str((ROOT / 'tools/controller.py').
            relative_to(AGENT)), argv=argv, exit_code=rc, output=name))
        print(action, 'valid FAIL; no Popen', flush=True)
    normalized = load(ROOT / 'engineering004-audit-normalized.json')
    assert normalized == original['rows']
    checker_output = HERE / 'engineering004-frozen-checker.json'
    checker_argv = [str(ROOT / 'checker-manifest.json'),
                   str(ROOT / 'engineering004-audit-normalized.json'),
                   '--output', str(checker_output)]
    assert checker.main(checker_argv) == 1
    assert load(checker_output) == original['report']
    commands.append(dict(module=str((ROOT / 'tools/checker.py').
        relative_to(AGENT)), argv=checker_argv, exit_code=1,
        output=checker_output.name))

    with localcontext() as ctx:
        ctx.prec = 50
        ctx.rounding = ROUND_HALF_EVEN
        latency, stability = decisions(normalized, frozen['manifest']['goals'])
    assert latency == original['report']['latency']
    assert stability == original['report']['reference_stability']
    assert len(latency) == 512 and len(stability) == 66
    failed = [x for x in latency if not x['pass']]
    assert len(failed) == 1 and all(x['pass'] for x in stability)
    save('engineering004-independent-arithmetic.json', dict(
        latency=latency, reference_stability=stability))

    # Reconstruct every declared closure, not only compare opaque identity keys.
    binding_counts = {}
    for slot in frozen['manifest']['slots']:
        launch = frozen['launch'][slot['slot_id']]
        for key, paths in launch['identity_files'].items():
            identity = hashlib.sha256(encode(
                {p: frozen['files'][p] for p in paths})).hexdigest()
            assert identity == slot['identities'][key]
        binding_counts[slot['role']] = {
            k: len(v) for k, v in launch['identity_files'].items()}

    # Repeat the full independent read-only raw semantic validation in-process.
    # This checks all fresh reference corpus exports, fixture/oracle agreement,
    # preimport isolation, exact learned projections and final hook stability.
    per_row = []
    previous_end = None
    for slot, row in zip(frozen['manifest']['slots'], normalized):
        name = slot['slot_id']
        raw = ctl.read_row(ROOT, name, frozen)
        launch = frozen['launch'][name]
        receipt = validator.validate(ROOT, frozen, slot,
            ROOT / 'rows' / (name + '.log'), raw['outputs'])
        assert receipt == raw['validation']
        assert row == ctl.normalized(ROOT, frozen, raw)
        p, v = raw['process'], raw['validator_process']
        start = load(ROOT / 'rows' / (name + '.started'))['monotonic_ns']
        assert previous_end is None or previous_end <= start
        assert start <= p['started_ns'] < p['finished_ns'] <= v['started_ns']
        assert v['started_ns'] < v['finished_ns']
        previous_end = v['finished_ns']
        assert raw['preflight']['free_disk_bytes'] >= 8589934592
        assert raw['preflight']['available_memory_bytes'] >= 8589934592
        per_row.append(dict(slot_id=name, role=slot['role'],
            method=slot['method'], state=slot['state'], rotation=slot['rotation'],
            independent_semantics_readback=True, resources_valid=True,
            start_receipt_ns=start, child_start_ns=p['started_ns'],
            child_finish_ns=p['finished_ns'],
            validator_start_ns=v['started_ns'],
            validator_finish_ns=v['finished_ns'],
            child_max_rss_kib=p['max_rss_kib'],
            validator_max_rss_kib=v['max_rss_kib'],
            preflight=raw['preflight'], outputs=raw['outputs']))
        print(name, 'full semantics/resources/clock readback OK', flush=True)
    assert previous_end <= complete['finished_ns'] <= execution['deadline_ns']
    save('engineering004-per-row.json', per_row)

    # Reuse prior full runtime/semantic coverage only after identity readback.
    seal_checks = {}
    for epoch, filename in [('engineering-002', 'qualification-seal-v2.json'),
                            ('controller-integration-seal-004', 'manifest.json')]:
        root = BASE / epoch
        seal = load(root / filename)
        for name, record in seal['files'].items():
            expected = record['sha256'] if isinstance(record, dict) else record
            assert sha(root / name) == expected, (epoch, name)
            if isinstance(record, dict):
                assert (root / name).stat().st_size == record['bytes']
        externals = seal.get('external_evidence', seal.get('external_files', {}))
        for name, expected in externals.items():
            path = Path(name) if Path(name).is_absolute() else AGENT.parent / name
            assert sha(path) == expected, name
        seal_checks[epoch] = dict(sha256=sha(root / filename),
            files_read_back=len(seal['files']),
            external_evidence_read_back=len(externals))
        print(epoch, 'source/evidence seal OK', flush=True)

    # Preserve invalid003, including its original tools rather than newer tools.
    oldroot = BASE / 'benchmark-003'
    old = module('engineering004_old_controller', oldroot / 'tools/controller.py')
    old.verify_frozen(oldroot)
    old.verify_complete(oldroot)
    oldseal = load(oldroot / 'complete.json')
    oldfrozen = old.load(oldroot / 'manifest.json')
    for slot in oldfrozen['manifest']['slots']:
        if (oldroot / 'rows' / (slot['slot_id'] + '.started')).exists():
            old.read_row(oldroot, slot['slot_id'], oldfrozen)
    seal_checks['benchmark-003'] = dict(status=oldseal['status'],
        complete_sha256=sha(oldroot / 'complete.json'),
        manifest_sha256=sha(oldroot / 'manifest.json'),
        sealed_files=len(oldseal['hashes']))
    assert oldseal['status'] == 'INVALID'

    # Retained-only archive verifier streams, never recompresses or launches.
    retain = module('engineering004_retention', HERE / 'retain.py')
    with (HERE / 'engineering004-predecessor-readback.json').open('x') as output:
        with contextlib.redirect_stdout(output):
            retain.verify('predecessor-001')
    pred = load(HERE / 'engineering004-predecessor-readback.json')
    print('predecessor archive inventory/member readback OK', flush=True)

    ctl.verify_frozen(ROOT)
    ctl.verify_complete(ROOT)
    assert all(sha(ROOT / n) == h for n, h in preservation.items())
    assert not launch_attempts
    disk_after = shutil.disk_usage(ROOT).free
    save('engineering004-audit-data.json', dict(
        schema='independent-engineering004-audit-v1',
        status='VALID_FAILURE', task_complete=False, native_launches=0,
        popen_attempts=launch_attempts, commands=commands,
        frozen_files=len(frozen['files']), closure_binding_counts=binding_counts,
        manifest_sha256=sha(ROOT / 'manifest.json'),
        complete_sha256=sha(ROOT / 'complete.json'),
        config_sha256=sha(ROOT / 'config.json'),
        reference_revision=frozen['manifest']['reference_revision'],
        candidate_revision=frozen['manifest']['candidate_revision'],
        candidate_checks=512, candidate_pass=511, candidate_fail=1,
        failure=failed[0], reference_checks=66, reference_pass=66,
        process_rows=len(per_row), validator_receipts=len(per_row),
        per_row_full_semantic_readback=len(per_row),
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
        free_disk_before_bytes=disk_before, free_disk_after_bytes=disk_after,
        disk_floor_bytes=8589934592,
        audit_seconds=round(time.time() - started, 3)))
    print('AUDIT OK: VALID FAILURE; 57 rows; 512=511+1; 66/66; zero launches',
          flush=True)


if __name__ == '__main__':
    main()
