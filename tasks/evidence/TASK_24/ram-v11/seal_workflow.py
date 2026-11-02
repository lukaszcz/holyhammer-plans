#!/usr/bin/env python3
"""Seal the final prepared workflow before run.py verify/run."""
import ast
import hashlib
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
NAMES = ['admission.py', 'run.py', 'resume.py', 'prepare.py',
         'ram_materialize.py', 'qualify_ram.py', 'seal_workflow.py',
         'report_cold.py', 'test_retest.py', 'test_resume.py', 'test_ram.py',
         'PROTOCOL.md', 'REVIEW.md', 'tests.log', 'capacity.json',
         'capacity-initial-draft.json', 'materialization.json',
         'memory-qualification.json', 'native-root-layout.json',
         'native_root.py', 'test_native_root.py', 'test_namespace.py',
         'qualify_runtime.py', 'test_qualification.py',
         'qualification-plan.json', 'qualification-result.json',
         'prequalification-seal.json', 'seal_qualification.py',
         'QUALIFICATION_REVIEW.md', 'legacy-theory-alias.json',
         'post-qualification-memory.json', 'resource-amendment.json',
         'freeze.json', 'freeze-seal.json']


def main():
    identities = {}
    for name in NAMES:
        path = HERE/name
        data = path.read_bytes()
        if path.suffix == '.py':
            ast.parse(data)
        if path.suffix in ('.py', '.md'):
            text = data.decode()
            assert '\t' not in text
            assert all(line.rstrip() == line for line in text.splitlines())
        identities[name] = hashlib.sha256(data).hexdigest()
    target = HERE/'workflow-seal.json'
    with target.open('x') as stream:
        stream.write(json.dumps(identities, sort_keys=True,
                                separators=(',', ':')) + '\n')
    print('Workflow sealed; no native process launched.')


if __name__ == '__main__':
    main()
