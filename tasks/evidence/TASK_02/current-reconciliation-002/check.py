"""Check TASK02 draft links, retained bodies and source identities."""
import hashlib
import json
from pathlib import Path
import re

root = Path('.agent-files')
draft = root / 'tasks/evidence/TASK_02/current-reconciliation-002'
manifest = json.loads((draft / 'MANIFEST.json').read_text())
errors = []
count = 0
for name, item in manifest['files'].items():
    original = (draft / item['original']).read_bytes()
    proposed = (draft / item['proposed']).read_bytes()
    if hashlib.sha256(original).hexdigest() != item['original_sha256']:
        errors.append([name, 'original hash'])
    if hashlib.sha256(proposed).hexdigest() != item['proposed_sha256']:
        errors.append([name, 'proposed hash'])
    if (root / name).read_bytes() != original:
        errors.append([name, 'live drift'])
    for ref in re.findall(r'\]\(([^)]+)\)', proposed.decode()):
        if '://' in ref:
            continue
        path, _, anchor = ref.partition('#')
        target = (root / name).parent / path if path else root / name
        if not target.exists():
            errors.append([name, ref, 'missing target'])
            continue
        count += 1
        if anchor and target.suffix == '.md':
            relative = str(target.relative_to(root))
            text = ((draft / manifest['files'][relative]['proposed']).read_text()
                    if relative in manifest['files'] else target.read_text())
            headings = re.findall(r'^#+\s+(.+?)\s*$', text, re.M)
            slugs = [re.sub(r'[^\w\- ]', '', h.lower()).replace(' ', '-')
                     for h in headings]
            if anchor not in slugs:
                errors.append([name, ref, 'missing anchor'])
    for line in proposed.decode().splitlines():
        if '\t' in line or line.rstrip() != line:
            # Only reject newly introduced whitespace, not preexisting history.
            if line not in original.decode().splitlines():
                errors.append([name, 'new whitespace violation'])
for name, marker in [
        ('PLAN_phase_4.md', '## Historical plan and previous implementation status'),
        ('tasks_phase_4/TASK_31_readiness_gate.md',
         '## Historical prepared-selector task specification')]:
    item = manifest['files'][name]
    old = (draft / item['original']).read_text().split(marker, 1)[1]
    new = (draft / item['proposed']).read_text().split(marker, 1)[1]
    if old != new:
        errors.append([name, 'historical body changed'])
result = {'scope': 'six draft documents; no builds or measurements',
          'local_links_checked': count, 'errors': errors}
(draft / 'CHECKS.json').write_text(json.dumps(result, indent=2) + '\n')
print(json.dumps(result, indent=2))
raise SystemExit(bool(errors))
