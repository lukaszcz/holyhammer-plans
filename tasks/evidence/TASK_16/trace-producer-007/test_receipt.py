#!/usr/bin/env python3
import hashlib
from pathlib import Path
from tempfile import TemporaryDirectory
import trial

with TemporaryDirectory() as directory:
    base = Path(directory)
    data = base / 'data'
    manifest = base / 'inputs'
    log = base / 'log'
    data.write_text('original\n')
    def write_manifest():
        manifest.write_text(hashlib.sha256(data.read_bytes()).hexdigest() +
                            '  ' + str(data) + '\n')
    write_manifest()
    trial.MANIFEST_SHA256 = hashlib.sha256(manifest.read_bytes()).hexdigest()
    trial.verify_inputs(manifest, log)
    data.write_text('tampered\n')
    try:
        trial.verify_inputs(manifest, log)
    except Exception:
        pass
    else:
        raise AssertionError('changed input accepted')
    write_manifest()
    try:
        trial.verify_inputs(manifest, log)
    except RuntimeError:
        pass
    else:
        raise AssertionError('changed manifest accepted')
print('input and manifest tampering rejected: PASS')
