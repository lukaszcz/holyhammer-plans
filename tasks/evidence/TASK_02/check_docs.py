#!/usr/bin/env python3
"""Validate TASK_02 documentation only; never load HOL or experimental state."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--retained-checkout', type=Path, required=True)
args = parser.parse_args()
root = Path(__file__).resolve().parents[3]
repo = root.parent
retained = args.retained_checkout.resolve() / '.agent-files'
baseline = 'a4993acf9'
names = [
    'PLAN_31_revised.md', 'PLAN_phase_4.md', 'PLAN_sledgehammer_parity.md',
    'tasks/PROGRESS.md', 'tasks/handoffs/TASK_01.md',
    'tasks/handoffs/TASK_02.md', 'tasks/evidence/TASK_02/DECISIONS.md',
    'tasks/evidence/TASK_02/CHECKS.md',
    'tasks_phase_4/TASK_31_readiness_gate.md',
    'tasks_phase_4/TASK_32_heldout_paired_runs.md',
    'tasks_phase_4/TASK_33_restart_comparison.md',
    'tasks_phase_4/TASK_34_exit_docs.md',
    'tasks_phase_4/TASK_INDEX.md', 'tasks_phase_4/PROGRESS.md',
]
names += [str(p.relative_to(root))
          for p in sorted((root / 'tasks').glob('TASK_*.md'))]
errors, links, external, identities = [], 0, [], {}
for name in names:
    path = root / name
    data = path.read_bytes()
    identities[name] = hashlib.sha256(data).hexdigest()
    text = data.decode()
    for number, line in enumerate(text.splitlines(), 1):
        if '\t' in line or line.rstrip() != line:
            errors.append([name, number, 'whitespace'])
    for ref in re.findall(r'\]\(([^)]+)\)', text):
        if '://' in ref:
            continue
        target, _, anchor = ref.partition('#')
        dest = (path.parent / target).resolve() if target else path
        links += 1
        if not dest.exists() and dest.is_relative_to(repo):
            dest = retained.parent / dest.relative_to(repo)
            external.append([name, ref])
        if not dest.exists():
            errors.append([name, ref, 'missing target'])
        elif anchor and dest.suffix == '.md':
            headings = re.findall(r'^#+\s+(.+?)\s*$',
                                  dest.read_text(), re.M)
            anchors = [re.sub(r'[^\w\- ]', '', h.lower())
                       .replace(' ', '-') for h in headings]
            if anchor not in anchors:
                errors.append([name, ref, 'missing heading'])


def prior(name):
    return subprocess.check_output(
        ['git', '-C', str(repo), 'show', f'{baseline}:.agent-files/{name}'],
        text=True)


# Historical protocol/acceptance bodies must not be rewritten by reconciliation.
boundaries = {
    'PLAN_phase_4.md': '## Historical plan and previous implementation status',
    'tasks_phase_4/TASK_31_readiness_gate.md':
        '## Historical prepared-selector task specification',
    'tasks_phase_4/TASK_33_restart_comparison.md':
        '## Historical sealed-run specification',
    'tasks_phase_4/TASK_34_exit_docs.md': '## Historical closure specification',
    'tasks_phase_4/TASK_INDEX.md': '## Historical task breakdown',
    'tasks_phase_4/PROGRESS.md': '## 3. Completion log',
}
for name, boundary in boundaries.items():
    before = prior(name).split(boundary, 1)[1]
    after = (root / name).read_text().split(boundary, 1)[1]
    # Phase 4's preamble describes the supersession; numbered history starts §1.
    if name == 'PLAN_phase_4.md':
        before = before.split('## 1. Outcome and phase boundary', 1)[1]
        after = after.split('## 1. Outcome and phase boundary', 1)[1]
    if before != after:
        errors.append([name, 'historical body changed'])

name = 'PLAN_sledgehammer_parity.md'
before, after = prior(name), (root / name).read_text()
# Introductory supersession wording may change, not the old architecture.
start = 'Historical owner redesign, 2026-10-19'
end = '### Phase 5'
if before.split(start, 1)[1].split(end, 1)[0] != \
        after.split(start, 1)[1].split(end, 1)[0]:
    errors.append([name, 'historical Phase 4 architecture changed'])

for name in ['tasks_phase_4/TASK_32_heldout_paired_runs.md',
             'tasks_phase_4/REASSESSMENT_CHECKPOINT.json',
             'tasks/evidence/TASK_02/validation.json']:
    if prior(name) != (root / name).read_text():
        errors.append([name, 'historical record changed'])

old_decisions = prior('tasks/evidence/TASK_02/DECISIONS.md')
decisions = (root / 'tasks/evidence/TASK_02/DECISIONS.md').read_text()
epoch_tokens = re.findall(r'`([a-f0-9]{12,64})`', old_decisions)
for token in epoch_tokens:
    if token not in decisions:
        errors.append(['DECISIONS.md', token, 'lost old epoch identity'])
progress = (root / 'tasks/PROGRESS.md').read_text().split(
    '## 3. Completion log', 1)[1]
if len(re.findall(r'^- TASK_02 —', progress, re.M)) != 1:
    errors.append(['tasks/PROGRESS.md', 'TASK_02 completion line count'])

identities['tasks/evidence/TASK_02/check_docs.py'] = hashlib.sha256(
    Path(__file__).read_bytes()).hexdigest()
report = dict(scope='documentation only; no product/runtime validation',
              baseline=baseline, files=len(names), local_links=links,
              retained_checkout=str(retained.parent),
              retained_historical_links=external,
              historical_body_checks=len(boundaries) + 4,
              preserved_epoch_tokens=epoch_tokens, errors=errors,
              sha256=identities)
(root / 'tasks/evidence/TASK_02/acceptance-validation.json').write_text(
    json.dumps(report, indent=2) + '\n')
print(json.dumps({k: v for k, v in report.items() if k != 'sha256'}, indent=2))
raise SystemExit(bool(errors))
