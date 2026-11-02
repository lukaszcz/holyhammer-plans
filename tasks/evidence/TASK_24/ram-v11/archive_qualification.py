#!/usr/bin/env python3
"""Durable qualified twin packet; restored complete replay launches no native."""
import gc
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent/'storage-v2/driver'))
import native_root
import controller as c

BASE = Path('/dev/shm/.agent-files')
ROOTS = [BASE/'task24-certification-ram-v11',
         BASE/'task24-qualification-ram-v11']
ARCHIVE = HERE.parents[3]/'artifacts/task31/task24-ram-v11-qualified.tar.gz'


def identities():
    result = {}
    for root in ROOTS:
        frozen = c.verify_frozen(root)
        native_root.verify(root, c.load(root/'controls/native-root-layout.json'))
        rows = {p.name: c.sha(p) for p in sorted((root/'rows').iterdir())
                if p.is_file()}
        result[root.name] = dict(manifest_sha256=c.sha(root/'manifest.json'),
            rows=rows, native_starts=sum(name.endswith('.started.gz') or
                name.endswith('.started') for name in rows),
            final_execution_created=(root/'execution.json').exists())
        del frozen
        gc.collect()
    return result


def compare(index):
    with (HERE/('archive-compare-%d.log' % index)).open('xb') as stream:
        subprocess.run(['tar', '--compare', '--gzip', '--file', str(ARCHIVE),
                        '--directory', str(BASE)], stdout=stream,
                       stderr=subprocess.STDOUT, check=True)


def main():
    c.require(not (HERE/'qualification-stop.json').exists(),
              'qualification stopped')
    c.require(c.load(HERE/'qualification-result.json')['status'] == 'PASS',
              'only successful qualification may be archived here')
    result_sha = c.sha(HERE/'qualification-result.json')
    execution_sha = c.sha(HERE/'qualification-execution.json')
    original = identities()
    c.require(original[ROOTS[0].name]['native_starts'] == 0 and
              original[ROOTS[1].name]['native_starts'] == 15,
              'unexpected native start inventory')
    c.require(not any(v['final_execution_created'] for v in original.values()),
              'no final cohort is authorized')
    c.put(HERE/'prearchive-identities.json', original)
    ARCHIVE.parent.mkdir(parents=True, exist_ok=True)
    c.require(not ARCHIVE.exists(), 'never overwrite existing retention')
    subprocess.run(['tar', '--create', '--use-compress-program=gzip -1',
                    '--file', str(ARCHIVE), '--directory', str(BASE),
                    *[p.name for p in ROOTS]], check=True)
    with ARCHIVE.open('rb') as stream:
        os.fsync(stream.fileno())
    directory = os.open(ARCHIVE.parent, os.O_RDONLY | os.O_DIRECTORY)
    try:
        os.fsync(directory)
    finally:
        os.close(directory)
    compare(1)  # Full decompressed byte/metadata comparison before deletion.
    for root in ROOTS:
        shutil.rmtree(root)
    subprocess.run(['tar', '--extract', '--gzip', '--file', str(ARCHIVE),
                    '--directory', str(BASE), '--same-permissions'], check=True)
    compare(2)
    c.require(identities() == original, 'restored identity/inventory drift')
    with (HERE/'restored-qualification-restart.log').open('xb') as stream:
        restart = subprocess.run([sys.executable, '-B',
                                  str(HERE/'qualify_runtime.py')],
                                 stdout=stream, stderr=subprocess.STDOUT)
    c.require(restart.returncode == 0,
              'restored completed qualification must replay without native')
    c.require(c.sha(HERE/'qualification-result.json') == result_sha and
              c.sha(HERE/'qualification-execution.json') == execution_sha,
              'restored result/deadline drift')
    c.require(identities() == original, 'restart changed native inventory')
    compare(3)
    value = hashlib.sha256()
    with ARCHIVE.open('rb') as stream:
        for block in iter(lambda: stream.read(1024*1024), b''):
            value.update(block)
    c.put(HERE/'archive-receipt.json', dict(status='RETAINED_QUALIFICATION_PASS',
        archive=str(ARCHIVE), archive_sha256=value.hexdigest(),
        archive_size=ARCHIVE.stat().st_size, fsync=True, full_comparisons=3,
        restored_restart_exit=restart.returncode, identities=original,
        qualification_result_sha256=result_sha,
        qualification_execution_sha256=execution_sha,
        qualification_credit=0, final_credit=0, ram_released=False,
        reason='Restored roots retained for independent review/final gate; '
               'archive/readback precedes any later release'))
    print('QUALIFICATION_RETAINED_RESTORED_PASS_NO_NEW_NATIVE')


if __name__ == '__main__':
    main()
