"""Read closed actual receipts; import no benchmark tools and launch nothing.

Usage: python3 -B audit_actual_003.py EPOCH OUTPUT_JSON [RECOVERY_RESULT_DIRECTORY]
Normal completion requires the reviewed accounting002 clock transport.
The original audit_actual.py and legacy/recovery evidence remain unchanged.
Arithmetic follows reference-refresh-004/audit_arithmetic.py, preserving
failed decisions instead of requiring a historical all-PASS outcome.
"""
from decimal import Decimal, localcontext, ROUND_HALF_EVEN
from itertools import combinations, product
from pathlib import Path
import hashlib
import json
import sys


def read(path):
    return json.loads(Path(path).read_text(), parse_float=Decimal)


def sha(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for part in iter(lambda: stream.read(1048576), b''):
            h.update(part)
    return h.hexdigest()


def stat(values, name):
    xs = sorted(Decimal(x) for x in values)
    assert xs and all(x.is_finite() and x > 0 for x in xs)
    n = len(xs)
    return ((xs[(n-1)//2] + xs[n//2])/2 if name == 'median'
            else xs[(95*n+99)//100-1])


def obs(group, boundary, goal):
    return ([Decimal(x) for r in group for x in r['warm_seconds'][goal]]
            if boundary == 'warm' else
            [Decimal(r[boundary+'_seconds']) for r in group])


def audit(root, recovery=None):
    seal_path = (root/'complete.json' if recovery is None else recovery/'seal.json')
    analysis_path = (root/'analysis.json' if recovery is None else recovery/'analysis.json')
    seal = read(seal_path)
    frozen = read(root/'manifest.json')
    assert sha(root/'manifest.json') == read(root/'frozen.json')['sha256']
    if recovery is None:
        # Only this reviewed normalizer may change raw Decimal clock values
        # to strings. Legacy/recovery receipts keep their original audit.
        controller_hash = ('cc625b23d661a0ccdb031c033f5278d95'
                           'e45d361d8db8e7ed946eb3bb82fb5db')
        assert frozen['version'] == 'task18-postcold-controller-enumtype-v2'
        assert frozen['manifest']['schema_version'] == 'task18-postcold-enumtype-v2'
        assert frozen['files']['tools/controller.py'] == controller_hash
        assert sha(root/'tools/controller.py') == controller_hash
        for name, digest in seal['hashes'].items():
            assert sha(root/name) == digest, name
        actual = {str(p.relative_to(root)) for p in (root/'rows').iterdir()}
        assert set(seal['hashes']) == actual | {'analysis.json', 'execution.json'}
    else:
        assert seal['original_root'] == str(root)
        assert seal['original_primitive_exit'] == 2
        assert seal['original_completion_missing'] is True
        assert not (root/'complete.json').exists() and not (root/'analysis.json').exists()
        assert seal['analysis_sha256'] == sha(analysis_path)
        assert seal['original_failure_sha256'] == sha(recovery.parent/'ORIGINAL-FAILURE.json')
        assert seal['recovery_source_sha256'] == sha(recovery.parent/'recover.py')
        assert seal['original_deadline_ns'] == read(root/'execution.json')['deadline_ns']
        assert seal['native_children'] == seal['validator_children'] == 0
        assert seal['serialized_clock_fields'] == [
            'rows[%d].clock.%s'%(i,k) for i in range(57)
            for k in ['elapsed_seconds','excluded_seconds','ordinary_seconds']]
        for name, digest in seal['original']['files'].items():
            assert sha(root/name) == digest, name
        assert set(seal['original']['rows']) == {'slot-%02d'%i for i in range(57)}
        for name, pins in seal['original']['rows'].items():
            assert pins['raw_sha256'] == sha(root/'rows'/(name+'.json'))
            assert pins['done_sha256'] == sha(root/'rows'/(name+'.done'))
            for filename, digest in pins['validator_hashes'].items():
                assert sha(root/'rows'/filename) == digest
    analysis = read(analysis_path)
    rows, report = analysis['rows'], analysis['report']
    manifest = frozen['manifest']
    assert analysis['manifest'] == manifest
    slots = manifest['slots']
    goals = manifest['goals']
    assert len(slots) == 57 and len(goals) == 8
    assert report['status'] == seal['status']
    deadline_met = (seal['finished_ns'] <= read(root/'execution.json')['deadline_ns']
                    and seal.get('original_clock_epoch_matches', True))
    if not deadline_met:
        assert any(error in report['errors'] for error in [
            'hard serial deadline exceeded',
            'recovery outside original serial deadline/clock epoch'])
        assert report['status'] == 'INVALID' and not report['valid']
    result = dict(epoch=manifest['epoch'], reported_status=report['status'],
                  closed=True, rows=len(rows), raw_rows=len(analysis['raw_rows']),
                  independent_of_benchmark_tools=True,
                  deadline_met=deadline_met,
                  analysis_sha256=sha(analysis_path),
                  closure_path=str(seal_path), closure_sha256=sha(seal_path),
                  original_controller_exit=2 if recovery is not None else None,
                  manifest_sha256=sha(root/'manifest.json'))
    # A failed/incomplete epoch is retained, never treated as a smaller cohort.
    if len(rows) != 57 or any(r['status'] != 'complete' for r in rows):
        assert report['status'] == 'INVALID' and not report['valid']
        result.update(audit='INCOMPLETE_COHORT_RETAINED',
                      errors=report['errors'], arithmetic_evaluated=False)
        return result
    assert len(analysis['raw_rows']) == 57
    previous = 0
    noise = {}
    preloads = set()
    for slot, row, raw in zip(slots, rows, analysis['raw_rows']):
        name = slot['slot_id']
        launch = frozen['launch'][name]
        assert all(row[k] == v for k, v in slot.items())
        assert raw['slot_id'] == name and raw['status'] == 'complete'
        assert raw == read(root/'rows'/(name+'.json'))
        assert sha(root/'rows'/(name+'.json')) == read(
            root/'rows'/(name+'.done'))['sha256']
        started = read(root/'rows'/(name+'.started'))
        assert started['slot'] == slot and started['launch'] == launch
        assert started['epoch'] == raw['epoch'] == manifest['epoch']
        for filename, digest in raw['hashes'].items():
            assert sha(root/'rows'/filename) == digest, filename
        for suffix, key in [('', 'process'), ('.validation', 'validator_process')]:
            p = raw[key]
            assert p['returncode'] == 0 and not any(
                p[k] for k in ['timed_out', 'interrupted', 'oom'])
            assert 0 < p['finished_ns']-p['started_ns'] <= 600*10**9
            assert 0 < p['max_rss_kib'] <= frozen['policy']['max_rss_kib']
            transcript = [json.loads(s, parse_float=Decimal) for s in
                (root/'rows'/(name+suffix+'.resources')).read_text().splitlines()]
            spec = launch['validator' if suffix else 'command']
            assert transcript[0]['argv'] == spec['argv']
            assert transcript[0]['cwd'] == spec['cwd']
            assert all(transcript[0]['env'].get(k) == v
                       for k, v in spec['env'].items())
            assert transcript[1] == dict(event='launch', ns=p['started_ns'])
            assert transcript[-1] == dict(event='exit', **p)
        p, v = raw['process'], raw['validator_process']
        assert previous <= started['monotonic_ns'] <= p['started_ns']
        assert p['finished_ns'] <= v['started_ns']
        previous = v['finished_ns']
        assert raw['preflight']['free_disk_bytes'] >= frozen['policy']['min_free_disk_bytes']
        assert raw['preflight']['available_memory_bytes'] >= frozen['policy']['min_available_memory_bytes']
        assert set(raw['outputs']) == set(launch['outputs'])
        for path, digest in raw['outputs'].items():
            assert sha(root/path) == digest, path
        expected = dict(valid=True, epoch=manifest['epoch'], slot_id=name,
            log_sha256=raw['hashes'][name+'.log'],
            oracle_sha256=frozen['files'][launch['oracle']],
            identities=slot['identities'], outputs=raw['outputs'])
        assert raw['validation'] == expected == read(
            root/'rows'/(name+'.validation.log'))
        oracle = read(frozen['assets'][launch['oracle']])
        assert sha(frozen['assets'][launch['oracle']]) == frozen['files'][launch['oracle']]
        lines = (root/'rows'/(name+'.log')).read_bytes().splitlines(keepends=True)
        assert len(lines) == len(p['events']) and lines[-1].endswith(b'\n')
        events, offset, last, other = [], 0, p['started_ns'], 0
        for line, stamp in zip(lines, p['events']):
            offset += len(line)
            assert stamp['end'] == offset
            assert last <= stamp['ns'] <= p['finished_ns']
            last = stamp['ns']
            if line.startswith((b'HHREF ', b'REFRESH ')):
                prefix, text = line.decode().split(' ', 1)
                event = json.loads(text, parse_float=Decimal)
                entry = event['event'] == slot['role']+'-entered'
                assert prefix == ('HHREF' if entry or slot['role']=='candidate'
                                  else 'REFRESH')
                events.append((event, last))
            else:
                other += 1
        noise[name] = other
        learned = slot['role']=='candidate' and slot['method'] in ['NB','MeSh']
        assert len(events) == 164+int(learned)
        assert events[0][0] == {'event': slot['role']+'-entered'}
        common = dict(epoch=manifest['epoch'], row=name,
            method={'kNN':'knn','MePo':'mepo','NB':'nb','MeSh':'mesh'}[slot['method']],
            state=slot['state'], rotation=slot['rotation'], n=128)
        assert all(all(event.get(k) == v for k,v in common.items())
                   for event,_ in events[1:])
        order = goals[slot['rotation']:] + goals[:slot['rotation']]
        first, first_ns = events[1]
        clock, cold_ns = events[2][0]['clock'], events[2][1]
        assert set(row['clock']) == set(clock)
        if recovery is None:
            # Match the declared serializer exactly, without accepting other
            # numeric spellings or conversions anywhere else in the clock.
            expected_clock = dict(clock)
            for key in ('elapsed_seconds', 'excluded_seconds', 'ordinary_seconds'):
                if isinstance(clock[key], Decimal):
                    expected_clock[key] = str(clock[key])
            assert row['clock'] == expected_clock
        for key, value in clock.items():
            assert (Decimal(row['clock'][key]) == Decimal(value)
                    if key in ['elapsed_seconds','excluded_seconds','ordinary_seconds']
                    else row['clock'][key] == value)
        assert first['event']=='public-first' and first['goal']==order[0]
        assert first['ranking']==oracle['rankings'][order[0]]
        restore = 'loaded' if learned else ('none' if slot['role']=='reference' else 'skipped')
        assert first['load_result']==restore
        if slot['role']=='candidate':
            assert first['active_expected']=={'E':0,'R':1024,'G':4096,'M':8192}[slot['state']]
            assert first['preloaded_calls']==14
            preloads.add(str(first['preloaded_seconds']))
            assert Decimal(first['restore_seconds'])+Decimal(first['rank_seconds']) <= Decimal(first['post_seconds'])+Decimal('0.000001')
        warm = {g:[] for g in goals}
        for i,(event,_) in enumerate(events[3:163]):
            goal = order[i%8]
            assert event['event']=='warm' and event['round']==i//8
            assert event['goal']==goal and event['ranking']==oracle['rankings'][goal]
            warm[goal].append(Decimal(event['seconds']))
        assert all(warm[g]==[Decimal(x) for x in row['warm_seconds'][g]] for g in goals)
        if learned:
            expected_state=oracle['learned_snapshot']
            if isinstance(expected_state,dict):
                expected_state=Path(frozen['assets'][expected_state['path']]).read_text()
            assert events[163][0]['event']=='learned-state'
            assert events[163][0]['snapshot']==expected_state
        end=events[-1][0]
        assert end['event']=='complete' and end['warm_calls']==160 and end['cold_calls']==1
        assert end['nb_captures']==oracle['nb_captures']
        assert clock['domain']=='linux-clock-monotonic-polyml-foreign-v1'
        assert clock['valid'] and clock['main_thread'] and clock['pools_empty']
        assert clock['threads_total']==2 and clock['signal_wait_threads']==1
        assert clock['active']==0
        assert clock['ordinary_begins']==clock['ordinary_ends']==(279 if slot['role']=='candidate' else 280)
        assert clock['charge_begins']==clock['charge_ends']>0
        if slot['role']=='reference':
            assert clock['ordinary_ledger']==dict(preparation='EnumType',preparation_scopes=1,theory_scopes=279)
        elapsed,excluded,ordinary=map(Decimal,[clock['elapsed_seconds'],clock['excluded_seconds'],clock['ordinary_seconds']])
        assert 0<excluded<=ordinary<=elapsed<=Decimal(cold_ns-p['started_ns'])/10**9
        preload=Decimal(first.get('preloaded_seconds','0'))
        parent=Decimal(first_ns-p['started_ns'])/10**9+preload
        post=Decimal(events[0][1]-p['started_ns'])/10**9+elapsed-excluded+preload
        assert parent==Decimal(row['parent_seconds']) and post==Decimal(row['postload_seconds'])
        assert row['first_goal']==order[0] and row['warm_goal_order']==order
    assert len(preloads)==1
    refs=[r for r in rows if r['role']=='reference']
    assert len(refs)==9
    decisions=report['latency']
    expected=set()
    for method,state,statistic in product(['kNN','MePo','NB','MeSh'],['E','R','G','M'],['median','p95']):
        for boundary in ['parent','postload']:
            expected.add((method,state,'pooled',boundary,None,statistic))
            expected.update((method,state,'first_goal',boundary,g,statistic) for g in goals[:3])
        expected.update((method,state,'pooled','warm',g,statistic) for g in goals)
    actual={(d['method'],d['state'],d['scope'],d['boundary'],d['goal'],d['statistic']) for d in decisions}
    assert len(decisions)==len(actual)==512 and actual==expected
    for d in decisions:
        cs=[r for r in rows if r['role']=='candidate' and r['method']==d['method'] and r['state']==d['state']]
        rs=refs
        if d['scope']=='first_goal':
            cs=[r for r in cs if r['first_goal']==d['goal']]
            rs=[r for r in rs if r['first_goal']==d['goal']]
        c,r=obs(cs,d['boundary'],d['goal']),obs(rs,d['boundary'],d['goal'])
        cv,rv=stat(c,d['statistic']),stat(r,d['statistic'])
        assert (len(c),len(r))==(d['candidate_n'],d['reference_n'])
        assert cv==Decimal(d['candidate']) and rv==Decimal(d['reference'])
        assert Decimal(d['ratio'])==cv/rv and Decimal(d['ceiling'])==Decimal('1.10')
        assert d['pass']==(cv<=Decimal('1.10')*rv)
    stability=report['reference_stability']
    expected={(tuple(bs),'block_pair',b,g,s) for bs in combinations(range(3),2)
        for b,g in [('parent',None),('postload',None)]+[('warm',g) for g in goals]
        for s in ['median','p95']}
    expected.update(((),'first_goal',b,g,'max/min') for b in ['parent','postload'] for g in goals[:3])
    actual={(tuple(d.get('blocks',[])),d['scope'],d['boundary'],d['goal'],d['statistic']) for d in stability}
    assert len(stability)==len(actual)==66 and actual==expected
    for d in stability:
        if d['scope']=='block_pair':
            xs=[stat(obs([r for r in refs if r['block']==b],d['boundary'],d['goal']),d['statistic']) for b in d['blocks']]
            ceiling=Decimal('1.05' if d['statistic']=='median' else '1.10')
        else:
            xs=obs([r for r in refs if r['first_goal']==d['goal']],d['boundary'],d['goal'])
            assert len(xs)==3
            ceiling=Decimal('1.10')
        lo,hi=min(xs),max(xs)
        assert Decimal(d['reference'])==lo and Decimal(d['candidate'])==hi
        assert Decimal(d['ratio'])==hi/lo and Decimal(d['ceiling'])==ceiling
        assert d['pass']==(hi<=ceiling*lo)
    latency_pass=sum(d['pass'] for d in decisions)
    stability_pass=sum(d['pass'] for d in stability)
    status=('INVALID' if stability_pass<66 or report['errors'] or not deadline_met
            else 'PASS' if latency_pass==512 else 'FAIL')
    assert report['status']==status
    result.update(audit='MATCH',arithmetic_evaluated=True,status=status,
        reported_errors=report['errors'],
        latency_pass=latency_pass,latency_required=512,
        reference_validity_pass=stability_pass,reference_validity_required=66,
        warm_calls=57*160,noise_lines=noise,preload_seconds=list(preloads),
        failed_latency=[d for d in decisions if not d['pass']],
        failed_reference=[d for d in stability if not d['pass']])
    return result


if __name__=='__main__':
    with localcontext() as context:
        context.prec=50
        context.rounding=ROUND_HALF_EVEN
        result=audit(Path(sys.argv[1]).resolve(),
                     Path(sys.argv[3]).resolve() if len(sys.argv)>3 else None)
    result['audit_source_sha256']=sha(__file__)
    with Path(sys.argv[2]).open('x') as stream:
        json.dump(result,stream,indent=2)
        stream.write('\n')
    print(json.dumps({k:v for k,v in result.items()
                     if k not in ['failed_latency','failed_reference','noise_lines']}))
