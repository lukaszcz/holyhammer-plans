"""Fixed coarse V2 windows; inclusive CPU/GC and workers are not additive."""
from collections import Counter
from pathlib import Path
import json

EXPECTED = {
    'public-restore-total': 1, 'outer-io': 1, 'crc': 2, 'v2-total': 1,
    'v2-parse': 1, 'v2-layout': 1, 'v2-control-preflight': 1, 'v2-length-preflight': 2,
    'canonical-keys': 1, 'certificates-init': 1, 'rows-validate/rebind': 1,
    'checked-restore-total': 1, 'inert-retained-fold': 1,
    'active-projection-fold': 1, 'count-freeze': 1, 'source-keys': 1,
    'outer-projection': 1, 'serial-full-prepare': 1,
    'numeric-compile-worker': 1, 'model-attach': 1,
    'checked-identity-texts': 1}
FIELDS = {'phase', 'start_ns', 'finish_ns', 'wall_ns',
          'usr_ns', 'sys_ns', 'gc_ns'}


def need(condition, message):
    if not condition:
        raise ValueError(message)


def contains(parent, child):
    return (parent['start_ns'] <= child['start_ns'] <=
            child['finish_ns'] <= parent['finish_ns'])


def analyze_m(path):
    with Path(path).open() as stream:
        rows = [json.loads(line.split(' ', 1)[1]) for line in stream
                if line.startswith('COARSE_RESTORE ')]
    rows = [r for r in rows if '/' not in r['phase'] or
            r['phase'] == 'rows-validate/rebind']
    rows = [r for r in rows if r['phase'] != 'observed-restore-total']
    actual=Counter(r['phase'] for r in rows)
    expected=Counter(EXPECTED)
    text_calls=actual.pop('checked-identity-texts',0)
    expected.pop('checked-identity-texts')
    need(text_calls in (0,1) and actual == expected,
         'missing/extra fixed V2 phase samples')
    totals = Counter()
    for row in rows:
        need(set(row) == FIELDS and all(type(row[k]) is int and row[k] >= 0
             for k in FIELDS - {'phase'}) and
             row['finish_ns'] - row['start_ns'] == row['wall_ns'],
             'invalid coarse sample')
        totals[row['phase']] += row['wall_ns']
    single = {r['phase']: r for r in rows if EXPECTED[r['phase']] == 1}
    public = single['public-restore-total']
    decode = single['v2-total']
    parse = single['v2-parse']
    checked = single['checked-restore-total']
    crc = [r for r in rows if r['phase'] == 'crc']
    inner_crc = [r for r in crc if contains(parse, r)]
    need(len(inner_crc) == 1 and all(contains(decode, r) for r in crc),
         'outer/inner CRC placement')
    need(contains(public, single['outer-io']) and contains(public, decode),
         'public restore parent placement')
    children = ['v2-parse', 'v2-layout', 'v2-control-preflight', 'canonical-keys',
                'certificates-init', 'rows-validate/rebind',
                'checked-restore-total', 'outer-projection']
    need(all(contains(decode, single[name]) for name in children) and
         all(contains(decode, r) for r in rows
             if r['phase'] == 'v2-length-preflight'),
         'V2 children outside decoder')
    checked_children = ['inert-retained-fold', 'active-projection-fold',
                        'count-freeze', 'source-keys']
    need(all(contains(checked, single[n]) for n in checked_children),
         'checked restore child placement')
    outer_crc = [r for r in crc if not contains(parse, r)]
    timeline = outer_crc + [parse, single['v2-layout'], single['v2-control-preflight']] + sorted(
        [r for r in rows if r['phase'] == 'v2-length-preflight'],
        key=lambda r: r['start_ns']) + [single[n] for n in
        ['canonical-keys', 'certificates-init', 'rows-validate/rebind',
         'checked-restore-total', 'outer-projection']]
    need(single['outer-io']['finish_ns'] <= decode['start_ns'] and
         all(left['finish_ns'] <= right['start_ns']
             for left, right in zip(timeline, timeline[1:])),
         'serial exclusive windows overlap')
    need(all(single[left]['finish_ns'] <= single[right]['start_ns']
             for left, right in zip(checked_children, checked_children[1:])),
         'checked children overlap')
    crc_inner = inner_crc[0]['wall_ns']
    crc_outer = totals['crc'] - crc_inner
    v2_other = totals['v2-total'] - crc_outer - sum(
        totals[n] for n in children) - totals['v2-length-preflight']
    owner = (totals['public-restore-total'] - totals['outer-io'] -
             totals['v2-total'])
    buckets = {
        'outer-io/crc': totals['outer-io'] + totals['crc'],
        'syntax-layout-lengths': totals['v2-parse'] - crc_inner +
            totals['v2-layout'] + totals['v2-control-preflight'] + totals['v2-length-preflight'],
        'canonical-keys': totals['canonical-keys'],
        'certification-row-assembly': totals['certificates-init'] +
            totals['rows-validate/rebind'],
        'checked-state-publication': totals['checked-restore-total'],
        'outer-owner-projection': totals['outer-projection'],
        'decoder-bookkeeping-residual': v2_other,
        'public-owner/model-residual': owner}
    need(all(n >= 0 for n in buckets.values()) and
         sum(buckets.values()) == totals['public-restore-total'],
         'exclusive V2 attribution mismatch')
    checked_detail = {name: totals[name] for name in checked_children}
    checked_detail['other-df-publication-bookkeeping'] = (
        totals['checked-restore-total'] - sum(checked_detail.values()))
    need(checked_detail['other-df-publication-bookkeeping'] >= 0,
         'checked child attribution mismatch')
    numeric = single['numeric-compile-worker']
    prepare = single['serial-full-prepare']
    attach = single['model-attach']
    need(contains(public, prepare) and contains(public, numeric) and
         contains(public, attach) and
         single['outer-io']['finish_ns'] <= prepare['start_ns'] and
         prepare['finish_ns'] <=
         min(numeric['start_ns'], decode['start_ns']) and
         max(numeric['finish_ns'], decode['finish_ns']) <=
         attach['start_ns'], 'prepare/decode/attach overlap ordering')
    overlap = max(0, min(numeric['finish_ns'], decode['finish_ns']) -
                  max(numeric['start_ns'], decode['start_ns']))
    with Path(path).open() as stream:
        crc=[json.loads(line.split(" ",1)[1]) for line in stream
             if line.startswith("COARSE_CRC ")]
    need(len(crc)==1 and set(crc[0])=={"native","sml"} and
         all(type(n) is int and n>=0 for n in crc[0].values()) and
         sum(crc[0].values())==EXPECTED["crc"],
         "invalid actual CRC outcome counts")
    text=single.get("checked-identity-texts")
    need(text is None or (contains(decode,text) and text["finish_ns"] <=
         single["rows-validate/rebind"]["start_ns"]),
         "checked text construction placement")
    with Path(path).open() as stream:
        counts=[json.loads(line.split(" ",1)[1]) for line in stream
                if line.startswith("COARSE_CHECKED_TEXT ")]
    need(len(counts)==1 and set(counts[0])=={"count"} and
         type(counts[0]["count"]) is int and counts[0]["count"]>=0 and
         ((counts[0]["count"]>0) == (text is not None)),
         "checked text count")
    return dict(diagnostic_only=True, latency_acceptance=False,
        checked_text_count=counts[0]["count"],
        checked_text_inclusive_ns=0 if text is None else text["wall_ns"],
        crc_outcomes=crc[0],
        wall_ns=buckets, checked_restore_detail_ns=checked_detail,
        inclusive_samples=rows, numeric_decode_overlap_ns=overlap,
        note='Eight exclusive wall buckets only. Nested samples and NB '
             'prepare/numeric/attach are inclusive; do not add them. '
             'CPU/GC may include other threads and cannot be summed. '
             'Residuals include profiling bookkeeping. First-rank remains '
             'the unchanged candidate scalar; no extra ranking is invoked.')


def analyze(path, state):
    with Path(path).open() as stream:
        rows = [json.loads(line.split(' ',1)[1]) for line in stream
                if line.startswith('COARSE_RESTORE ')]
    for row in rows:
        need(set(row)==FIELDS and all(type(row[k]) is int and row[k]>=0
             for k in FIELDS-{'phase'}) and
             row['finish_ns']-row['start_ns']==row['wall_ns'], 'sample shape')
    observed=[r for r in rows if r['phase']=='observed-restore-total']
    public=[r for r in rows if r['phase']=='public-restore-total']
    need(len(observed)==len(public)==1 and contains(observed[0],public[0]),
         'actual outer/public restore intervals')
    if state=='M':
        result=analyze_m(path)
    else:
        restore=[r for r in rows if not r['phase'].startswith(('first/','warm/'))
                 and r['phase']!='observed-restore-total']
        expected={'public-restore-total':1,'outer-io':1,'crc':1,'v2-total':1,
                  'outer-projection':1,'serial-full-prepare':1,
                  'numeric-compile-worker':1,'model-attach':1}
        need(Counter(r['phase'] for r in restore)==Counter(expected),
             'exact empty restore shape')
        d={r['phase']:r for r in restore}; t={k:r['wall_ns'] for k,r in d.items()}
        need(all(contains(public[0],r) for r in restore) and
             contains(d['v2-total'],d['crc']) and
             contains(d['v2-total'],d['outer-projection']), 'empty placement')
        buckets={'outer-io/crc':t['outer-io']+t['crc'],
          'syntax-layout-lengths':0,'canonical-keys':0,
          'certification-row-assembly':0,'checked-state-publication':0,
          'outer-owner-projection':t['outer-projection'],
          'decoder-bookkeeping-residual':t['v2-total']-t['crc']-t['outer-projection'],
          'public-owner/model-residual':t['public-restore-total']-t['outer-io']-t['v2-total']}
        need(all(v>=0 for v in buckets.values()) and
             sum(buckets.values())==t['public-restore-total'],'empty eight buckets')
        result=dict(diagnostic_only=True,latency_acceptance=False,wall_ns=buckets,
                    inclusive_samples=restore)
    scoped=[r for r in rows if r['phase'].startswith(('first/','warm/'))]
    requests={}
    for scope in ['first']+['warm/'+str(i) for i in range(160)]:
        selected=[r for r in scoped if r['phase'].rsplit('/',1)[0]==scope]
        parents=[r for r in selected if r['phase'].endswith('/public-ranking')]
        need(len(parents)==1 and all(contains(parents[0],r) for r in selected),
             'request spans outside public call: '+scope)
        counts=Counter(r['phase'].rsplit('/',1)[1] for r in selected)
        need(counts['prepare']==counts['mepo-view']==counts['mepo']==
             counts['numeric']==counts['nb']==counts['knn']==counts['finish']==
             counts['pure-mesh']==counts['resolve']==1 and counts['freshness']>0,
             'actual provider call counts: '+scope)
        need(counts['mepo-context']==(1 if scope=='first' else 0),
             'cold context versus warm cache count')
        totals=Counter()
        for r in selected:totals[r['phase'].rsplit('/',1)[1]]+=r['wall_ns']
        requests[scope]=dict(call_counts=dict(counts),inclusive_wall_ns=dict(totals))
    need(len(scoped)==sum(sum(v['call_counts'].values()) for v in requests.values()),
         'extra scoped rows')
    result.update(observed_restore_ns=observed[0]['wall_ns'],
      actual_public_restore_ns=public[0]['wall_ns'],
      outside_public_restore_ns=observed[0]['wall_ns']-public[0]['wall_ns'],
      requests=requests,scoped_inclusive_samples=scoped,
      overlap_warning='Provider, freshness, numeric worker, CPU and GC spans are inclusive; never sum them or attribute worker time exclusively to the main thread.')
    with Path(path).open() as stream:
        details = [json.loads(line.split(' ',1)[1]) for line in stream
                   if line.startswith('COARSE_DETAIL ')]
    with Path(path).open() as stream:
        counters = [json.loads(line.split(' ',1)[1]) for line in stream
                    if line.startswith('COARSE_COUNTER ')]
    need(len({r['phase'] for r in details})==len(details), 'duplicate detail')
    need(all(set(r)=={'phase','calls','wall_ns','usr_ns','sys_ns','gc_ns'} and
         all(type(r[k]) is int and r[k]>=0 for k in r if k!='phase')
         for r in details), 'detail shape')
    need(len({r['name'] for r in counters})==len(counters) and
         all(set(r)=={'name','value'} and type(r['value']) is int and
             r['value']>=0 for r in counters), 'counter shape')
    counts={r['name']:r['value'] for r in counters}
    need(set(counts)==set(['outer-shared-world', 'active-bulk', 'active-fallback', 'retained-bulk', 'static-definition-count', 'goal-plan-nodes', 'goal-length-nodes', 'mepo-feature-profiles', 'mepo-score-profiles', 'mepo-score-miss', 'owner-index-work', 'owner-expansion-work', 'owner-scratch-peak']), 'fixed counter field presence')
    expected_counters=['outer-shared-world','active-bulk','retained-bulk',
                       'static-definition-count','goal-plan-nodes',
                       'goal-length-nodes']
    result.update(detail_inclusive_totals=details, actual_path_counters=counts,
      expected_route_observed={k:counts.get(k,0)>0 for k in expected_counters},
      zero_or_missing_route_counters=[k for k in expected_counters
                                      if counts.get(k,0)==0],
      missing_route_counters=[k for k in expected_counters if k not in counts])
    return result
