#!/usr/bin/env python3
"""Exercise witness marker parser without timing HOL."""
import json
from pathlib import Path
import subprocess
import tempfile

here = Path(__file__).resolve().parent
valid = '''WITNESS_BASE\t2\t20\t1\t2\t3
PUBLIC_POSTTHEORY
PUBLIC_FIRST_RESOLVED\tintegral/gauge'
WITNESS_READER\t286\t300\t10\t20\t30\t5\t2\t2\t3
WITNESS_AUTHORITY\t8534\t1\t2\t3\t4\t11
PUBLIC_POST_ORACLE_OK
'''
with tempfile.TemporaryDirectory() as d:
    path = Path(d)
    (path / 'result.json').write_text(json.dumps({'ok': True}))
    def run(text):
        (path / 'output.log').write_text(text)
        return subprocess.run([str(here / 'analyze.py'), d],
                              stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode
    assert run(valid) == 0
    assert run(valid.replace('WITNESS_BASE', 'MISSING_BASE')) != 0
    assert run(valid.replace('WITNESS_AUTHORITY\t8534', 'WITNESS_AUTHORITY\t8533')) != 0
    assert run(valid + 'WITNESS_BASE\t2\t20\t1\t2\t3\n') != 0
print('analysis marker acceptance and rejection: OK')
