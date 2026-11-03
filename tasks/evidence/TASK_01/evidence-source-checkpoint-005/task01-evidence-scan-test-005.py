#!/usr/bin/env python3
"""Exercise fail-closed receipt traversal using a synthetic tree only."""
import hashlib
import importlib.util
import tempfile
from pathlib import Path
from unittest import mock

spec=importlib.util.spec_from_file_location('checkpoint',
    '/tmp/task01-evidence-checkpoint-execute-005.py')
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
with tempfile.TemporaryDirectory(prefix='task01-evidence-scan-') as td:
    base=Path(td);module.W=base;module.DIRS=['fixture'];module.DOCS=['tasks/handoffs/TASK_01.md']
    doc=base/module.DOCS[0];doc.parent.mkdir(parents=True);doc.write_bytes(b'doc');doc.chmod(0o664)
    root=base/'tasks/evidence/TASK_01/fixture';root.mkdir(parents=True)
    items=[]
    def item(p):
        b=p.read_bytes();return {'path':str(p.relative_to(base)),'size':len(b),
                                 'sha256':hashlib.sha256(b).hexdigest()}
    items.append(item(doc))
    for i in range(134):
        p=root/('f%03d'%i);p.write_bytes(str(i).encode());p.chmod(0o664);items.append(item(p))
    module.check_files(items)
    def reject(label):
        try:module.check_files(items)
        except (RuntimeError,OSError):return
        raise AssertionError('accepted '+label)
    extra=root/'extra';extra.mkdir();reject('added directory');extra.rmdir()
    root.rename(root.with_name('saved'));reject('missing directory')
    root.symlink_to(root.with_name('saved'),target_is_directory=True);reject('root symlink');root.unlink()
    root.with_name('saved').rename(root)
    with mock.patch.object(module.os,'scandir',side_effect=PermissionError('injected')):
        reject('scan error')
    module.check_files(items)
print('matching tree accepted; added/missing/root-symlink/scan-error rejected')
