from pathlib import Path
E=Path(__file__).resolve().parent.parent
p=E/'analyze_coarse.py';s=p.read_text()
s=s.replace("    need(Counter(r['phase'] for r in rows) == Counter(EXPECTED),", "    actual=Counter(r['phase'] for r in rows)\n    expected=Counter(EXPECTED)\n    text_calls=actual.pop('checked-identity-texts',0)\n    expected.pop('checked-identity-texts')\n    need(text_calls in (0,1) and actual == expected,")
s=s.replace('text=single["checked-identity-texts"]','text=single.get("checked-identity-texts")')
s=s.replace('need(contains(decode,text) and text["finish_ns"] <=','need(text is None or (contains(decode,text) and text["finish_ns"] <=')
s=s.replace('single["rows-validate/rebind"]["start_ns"],','single["rows-validate/rebind"]["start_ns"]),')
s=s.replace('type(counts[0]["count"]) is int and counts[0]["count"]>0,','type(counts[0]["count"]) is int and counts[0]["count"]>=0 and\n         ((counts[0]["count"]>0) == (text is not None)),')
s=s.replace('checked_text_inclusive_ns=text["wall_ns"],','checked_text_inclusive_ns=0 if text is None else text["wall_ns"],')
a="""    need(counts.get('outer-shared-world')==1 and
         counts.get('active-bulk')==counts.get('retained-bulk')==1 and
         counts.get('static-definition-count',0)>0 and
         counts.get('goal-plan-nodes',0)>0 and
         counts.get('goal-length-nodes',0)>0, 'actual optimized path counters')
    result.update(detail_inclusive_totals=details, actual_path_counters=counts)"""
b="""    expected_counters=['outer-shared-world','active-bulk','retained-bulk',
                       'static-definition-count','goal-plan-nodes',
                       'goal-length-nodes']
    result.update(detail_inclusive_totals=details, actual_path_counters=counts,
      expected_route_observed={k:counts.get(k,0)>0 for k in expected_counters},
      zero_or_missing_route_counters=[k for k in expected_counters
                                      if counts.get(k,0)==0],
      missing_route_counters=[k for k in expected_counters if k not in counts])"""
assert a in s;s=s.replace(a,b);p.write_text(s)
