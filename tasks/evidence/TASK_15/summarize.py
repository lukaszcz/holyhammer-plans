import json
import statistics
from pathlib import Path

for method, states in [('mash', (0, 1024, 4096, 8192)), ('mepo', (0,))]:
    root = Path(__file__).parent / f'focused-{method}-001/screen-009'
    report = json.loads((root / 'screen-report.json').read_text())
    summary = {}
    for state in states:
        subset = {k: v for k, v in report.items() if k.startswith(f'{state}:')}
        maxkey = max(subset, key=lambda k: float(subset[k]['ratio']))
        slots = []
        for i in range(3):
            path = root / f'candidate-{state}-{i}'
            result = json.loads((path / 'result.json').read_text())
            lines = (path / 'output.log').read_text().splitlines()
            warm = [line.split('\t') for line in lines
                    if line.startswith('TASK12_RESULT\twarm\t')]
            resources = {}
            for line in lines:
                if line.startswith('TASK12_RESOURCE\t'):
                    entry = line.split('\t', 1)[1]
                    key, value = entry.split(':', 1)
                    resources[key] = int(value.split()[0])
            batches = [sum(float(r[3].replace('~', '-'))
                           for r in warm[j:j + 8])
                       for j in range(0, 160, 8)]
            slots.append({
                'process_first': result['process_first'],
                'postload': result['charged_postload'],
                'whole_process_after_start': result['elapsed'],
                'warm_batch_sum_median': statistics.median(batches),
                'resources': resources,
            })
        summary[str(state)] = {
            'pass': all(v['pass'] for v in subset.values()),
            'gates': len(subset), 'max_ratio_boundary': maxkey,
            'max_ratio': subset[maxkey]['ratio'], 'slots': slots,
        }
    (root.parent / 'SUMMARY.json').write_text(
        json.dumps(summary, indent=2, sort_keys=True) + '\n')
