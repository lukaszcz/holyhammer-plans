#!/usr/bin/env python3
"""Extend unchanged base workflow producer with observational delivery receipts.

No qualified source is edited. Keep base seal, bind its digest and append flat
entries accepted by the existing run.py verifier. All before first final start.
"""
import ast
import hashlib
import json
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent
EXTRA = ('seal_delivery.py', 'launch_final.py', 'monitor_live.py',
         'final_scope.sh', 'test_final_scope.py', 'final-scope-tests.log',
         'prelaunch_gate.py', 'launch_scope.sh',
         'retain_final.py', 'test_retain_final.py', 'retain-final-tests.log',
         'test_monitor_barrier.py', 'test_monitor_identity.py',
         'monitor-tests.log',
         'archive_qualification.py', 'test_delivery.py', 'delivery-tests.log',
         'archive-receipt.json', 'qualification-execution.json',
         'preparation-capacity.md')


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    base = HERE/'workflow-seal-base.json'
    assert not base.exists(), 'never overwrite an existing delivery seal'
    subprocess.run([sys.executable, '-B', str(HERE/'seal_workflow.py')],
                   check=True)
    path = HERE/'workflow-seal.json'
    path.rename(base)
    result = json.loads(base.read_text())
    extras = {}
    for name in EXTRA:
        data = (HERE/name).read_bytes()
        if name.endswith('.py'):
            ast.parse(data)
            assert '\t' not in data.decode()
            assert all(x.rstrip() == x for x in data.decode().splitlines())
        extras[name] = sha(HERE/name)
    receipt = dict(base_sha256=sha(base), additions=extras,
                   reason='Post-qualification delivery/supervision/retention; '
                          'qualified/native source unchanged', timing_credit=0)
    with (HERE/'delivery-seal.json').open('x') as stream:
        json.dump(receipt, stream, sort_keys=True)
        stream.write('\n')
    result.update(extras)
    result['workflow-seal-base.json'] = sha(base)
    result['delivery-seal.json'] = sha(HERE/'delivery-seal.json')
    with path.open('x') as stream:
        json.dump(result, stream, sort_keys=True)
        stream.write('\n')
    print('FULL_DELIVERY_WORKFLOW_SEALED; no native launched')


if __name__ == '__main__':
    main()
