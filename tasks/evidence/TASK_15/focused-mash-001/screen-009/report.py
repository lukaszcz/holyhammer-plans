import json, math, pathlib, statistics
from decimal import Decimal, getcontext
getcontext().prec = 50
out = pathlib.Path(__file__).parent
root = pathlib.Path('/home/lukasz/work/HOL/worktrees/holyhammer')
goals = [line.split('\t')[0] for line in (root / '.agent-files/tasks/evidence/TASK_07/population-work-current-candidate-001/qualification/goals.tsv').read_text().splitlines()]
if len(goals) != 8 or len(set(goals)) != 8:
 raise ValueError('fixed goal input invalid')

def number(value, label):
 value = Decimal(str(value).replace('~', '-'))
 if not value.is_finite() or value <= 0:
  raise ValueError(f'{label}: timing must be finite and positive')
 return value

def percentile(values):
 values = sorted(values)
 return values[math.ceil(.95 * len(values)) - 1]

def read(method, state, rotation):
 slot = out / f'{method}-{state}-{rotation}'
 result = json.loads((slot / 'result.json').read_text(), parse_float=Decimal)
 if (result['exit'] or result['timed_out'] or not result['start_marker'] or
     result['markers'] != {'start': 1, 'preload': 1, 'posttheory': 1} or
     result['process_first'] is None):
  raise ValueError(f'{slot}: process failed or timed out')
 clock = result['clock']
 if not clock['monotonic'] or clock['adjustable']:
  raise ValueError(f'{slot}: owner clock is not monotonic')
 process = number(result['process_first'], slot)
 elapsed = number(result['elapsed'], slot)
 start, first_at, end = (number(result[k], slot) for k in
                         ('started_at', 'first_at', 'finished_at'))
 if process > elapsed or not start < first_at <= end:
  raise ValueError(f'{slot}: process clock moved backwards')
 lines = (slot / 'output.log').read_text().splitlines()
 rows = [line.split('\t') for line in lines if line.startswith('TASK12_RESULT\t')]
 first = [r for r in rows if r[1] == 'first']
 warm = [r for r in rows if r[1] == 'warm']
 if len(first) != 1 or len(warm) != 160 or len(rows) != 161:
  raise ValueError(f'{slot}: expected one first and 160 warm rows')
 ordered = goals[rotation:] + goals[:rotation]
 if first[0][2] != ordered[0] or [r[2] for r in warm] != ordered * 20:
  raise ValueError(f'{slot}: goal rotation/order differs')
 rankings = {}
 previous = Decimal(0)
 for row in rows:
  if method == 'natural':
   _, _, goal, duration, post, names = row
   post = number(post, slot)
   if post < previous:
    raise ValueError(f'{slot}: HOL real timer moved backwards')
   previous = post
  else:
   _, _, goal, duration, names = row
  number(duration, slot)
  names = names.split(',') if names else []
  if len(names) > 128 or len(names) != len(set(names)):
   raise ValueError(f'{slot}: invalid selected names')
  if goal in rankings and rankings[goal] != names:
   raise ValueError(f'{slot}: ranking changed for {goal}')
  rankings[goal] = names
 if method == 'candidate' and 'TASK12_RESTORED_STATE_OK' not in lines:
  raise ValueError(f'{slot}: restored state validation missing')
 if method == 'candidate' and any(marker not in lines for marker in
     ('TASK13_SHARING_OK', 'TASK13_ORACLE_OK')):
  raise ValueError(f'{slot}: public sharing or independent blend missing')
 resources = [line.split('\t', 1)[1] for line in lines
              if line.startswith('TASK12_RESOURCE\t')]
 for key in ('VmHWM:', 'VmRSS:', 'rchar:', 'wchar:', 'read_bytes:', 'write_bytes:'):
  found = [line for line in resources if line.startswith(key)]
  if len(found) != 1 or int(found[0].split()[1]) < 0:
   raise ValueError(f'{slot}: missing or invalid resource {key}')
 return {'process': process, 'postload': number(first[0][4] if method == 'natural' else result['charged_postload'], slot),
         'rankings': rankings, 'resources': resources,
         'warm': [(r[2], number(r[3], slot)) for r in warm]}

def main():
 natural = [read('natural', 0, i) for i in range(3)]
 if any(x['rankings'] != natural[0]['rankings'] for x in natural[1:]):
  raise ValueError('natural rankings differ between fresh processes')
 report = {}
 resources = {'scope': 'end-of-process snapshots; VmHWM is the reported peak RSS',
              'natural': [x['resources'] for x in natural]}
 for state in (0, 1024, 4096, 8192):
  candidate = [read('candidate', state, i) for i in range(3)]
  resources[str(state)] = [x['resources'] for x in candidate]
  if any(x['rankings'] != candidate[0]['rankings'] for x in candidate[1:]):
   raise ValueError(f'state {state}: rankings differ between fresh processes')
  values = {}
  for key in ('process', 'postload'):
   values[key] = ([x[key] for x in natural], [x[key] for x in candidate])
  for goal in goals:
   values['warm:' + goal] = ([t for x in natural for g,t in x['warm'] if g == goal],
                            [t for x in candidate for g,t in x['warm'] if g == goal])
  for key, (ref, cur) in values.items():
   for label, f in [('median', statistics.median), ('p95', percentile)]:
    baseline, measured = f(ref), f(cur)
    report[f'{state}:{key}:{label}'] = {'reference': str(baseline),
        'candidate': str(measured), 'ratio': str(measured / baseline),
        'pass': measured <= Decimal('1.10') * baseline}
 (out / 'screen-report.json').write_text(json.dumps(report, indent=2, sort_keys=True) + '\n')
 (out / 'screen-resources.json').write_text(json.dumps(resources, indent=2) + '\n')
 failed = [key for key, value in report.items() if not value['pass']]
 print(f'{len(report) - len(failed)}/{len(report)} comparisons pass')
 for key in failed: print(key, report[key])
 raise SystemExit(bool(failed))

if __name__ == "__main__":
 main()
