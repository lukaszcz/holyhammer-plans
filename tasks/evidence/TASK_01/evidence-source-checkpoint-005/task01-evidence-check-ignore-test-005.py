#!/usr/bin/env python3
"""Exercise the actual runner Git helper in a disposable repository."""
import importlib.util
import os
from pathlib import Path
import subprocess
import tempfile

spec=importlib.util.spec_from_file_location('checkpoint',
    '/tmp/task01-evidence-checkpoint-execute-005.py')
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
with tempfile.TemporaryDirectory(prefix='task01-check-ignore-') as td:
    root=Path(td);repo=root/'repo';repo.mkdir();receipt=root/'receipt';receipt.mkdir()
    env={'PATH':'/usr/bin:/bin','HOME':'/tmp','LC_ALL':'C',
         'GIT_CONFIG_NOSYSTEM':'1','GIT_CONFIG_GLOBAL':'/dev/null',
         'GIT_OPTIONAL_LOCKS':'0'}
    os.environ.clear();os.environ.update(env)
    subprocess.run(['git','-C',str(repo),'init','-q'],check=True,env=env)
    (repo/'.gitignore').write_text('tasks/ignored\n')
    module.W=repo;module.R=receipt
    assert module.git('check-ignore','-z','--stdin',data=b'tasks/allowed\0',
                      ok=(0,1),literal=False)==b''
    assert module.git('check-ignore','-z','--stdin',data=b'tasks/ignored\0',
                      ok=(0,1),literal=False)==b'tasks/ignored\0'
    import json
    commands=[json.loads(x) for x in (receipt/'commands.jsonl').read_text().splitlines()]
    assert [x['exit'] for x in commands]==[1,0]
print('actual Git check-ignore helper returns exit 1 for allowed and 0 for ignored')
