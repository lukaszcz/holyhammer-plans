#!/usr/bin/env python3
"""Explicit producer for fixed prequalification source/plan/resource seal."""
import ast
import hashlib
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
NAMES = ('prepare.py', 'native_root.py', 'ram_materialize.py', 'run.py',
         'resume.py', 'admission.py', 'qualify_ram.py', 'qualify_runtime.py',
         'seal_qualification.py', 'seal_workflow.py', 'report_cold.py',
         'test_native_root.py', 'test_namespace.py', 'test_qualification.py',
         'test_ram.py', 'test_retest.py', 'test_resume.py', 'tests.log',
         'PROTOCOL.md', 'QUALIFICATION_REVIEW.md',
         'legacy-theory-alias.json',
         'qualification-plan.json',
         'native-root-layout.json', 'resource-amendment.json',
         'materialization.json', 'memory-qualification.json', 'freeze.json',
         'freeze-seal.json')


def main():
    identities = {}
    for name in NAMES:
        data = (HERE/name).read_bytes()
        if name.endswith('.py'):
            ast.parse(data)
        if name.endswith(('.py', '.md')):
            text = data.decode()
            assert '\t' not in text
            assert all(line.rstrip() == line for line in text.splitlines())
        identities[name] = hashlib.sha256(data).hexdigest()
    with (HERE/'prequalification-seal.json').open('x') as stream:
        stream.write(json.dumps(identities, sort_keys=True)+'\n')
    print('Fixed zero-credit qualification sealed; no HOL launched')


if __name__ == '__main__':
    main()
