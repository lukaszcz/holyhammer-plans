#!/usr/bin/env python3
"""Test the pinned Git identities in an isolated temporary repository."""
import importlib.util
import os
from pathlib import Path
import subprocess
import tempfile

spec=importlib.util.spec_from_file_location('checkpoint',
    '/tmp/task01-evidence-checkpoint-execute-005.py')
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
with tempfile.TemporaryDirectory(prefix='task01-identity-') as td:
    root=Path(td);repo=root/'repo';repo.mkdir();receipt=root/'receipt';receipt.mkdir()
    os.environ.clear();os.environ.update(module.ENV)
    subprocess.run(['git','-C',str(repo),'init','-q'],check=True,env=module.ENV)
    module.W=repo;module.R=receipt
    author=module.git('var','GIT_AUTHOR_IDENT')
    committer=module.git('var','GIT_COMMITTER_IDENT')
    module.verify_identities(author,committer)
    for a,c in ((b'Other <other@example.invalid> 1 +0000',committer),
                (author,b'Other <other@example.invalid> 1 +0000')):
        try:module.verify_identities(a,c)
        except RuntimeError:pass
        else:raise AssertionError('wrong identity accepted')
print('actual Git author and committer match pinned identity; substitutions rejected')
