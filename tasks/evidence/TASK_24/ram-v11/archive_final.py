#!/usr/bin/env python3
"""Retain the complete valid FAIL; replay without resampling before RAM release."""
import gc
import hashlib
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

ROOT = Path('/dev/shm/.agent-files/task24-certification-ram-v11')
QUAL = Path('/dev/shm/.agent-files/task24-qualification-ram-v11')
ARCHIVE = HERE.parents[3]/'artifacts/task31/task24-ram-v11-final.tar.gz'


def identities():
    frozen = c.verify_frozen(ROOT)
    native_root.verify(ROOT, c.load(ROOT/'controls/native-root-layout.json'))
    files = {str(p.relative_to(ROOT)): c.sha(p)
             for p in sorted((ROOT/'rows').iterdir()) if p.is_file()}
    for name in ('manifest.json', 'execution.json', 'analysis.json',
                 'complete.json', 'admission-seal.json',
                 'reference-guard-0.json', 'reference-guard-1.json',
                 'reference-guard-2.json'):
        files[name] = c.sha(ROOT/name)
    del frozen
    gc.collect()
    return files


def compare(index):
    with (HERE/('final-archive-compare-%d.log' % index)).open('xb') as stream:
        subprocess.run(['tar', '--compare', '--gzip', '--file', str(ARCHIVE),
                        '--directory', str(ROOT.parent)], stdout=stream,
                       stderr=subprocess.STDOUT, check=True)


def main():
    c.require((HERE/'run.exit').read_text().strip() == '1' and
              (HERE/'supervisor.exit').read_text().strip() == '1',
              'require terminal valid candidate FAIL')
    audit = c.load(HERE/'final-audit.json')
    c.require(audit['audit_agrees'] and audit['full_status'] == 'FAIL' and
              not audit['task24_cold_accepted'] and
              audit['physical_rows'] == audit['raw_reconstructed_rows'] == 360,
              'independent complete failure audit required')
    c.require(c.load(ROOT/'complete.json')['status'] == 'FAIL',
              'immutable completion must remain FAIL')
    original = identities()
    c.require(sum(n.endswith('.done') for n in original) == 360 and
              sum(n.endswith('.started.gz') for n in original) == 360,
              'require exactly360 terminal native rows')
    c.put(HERE/'final-prearchive-identities.json', original)
    c.require(not ARCHIVE.exists(), 'never overwrite retained evidence')
    subprocess.run(['tar', '--create', '--use-compress-program=gzip -1',
                    '--file', str(ARCHIVE), '--directory', str(ROOT.parent),
                    ROOT.name], check=True)
    with ARCHIVE.open('rb') as stream:
        os.fsync(stream.fileno())
    directory = os.open(ARCHIVE.parent, os.O_RDONLY | os.O_DIRECTORY)
    try:
        os.fsync(directory)
    finally:
        os.close(directory)
    compare(1)
    shutil.rmtree(ROOT)  # Only after fsync + full retained comparison.
    subprocess.run(['tar', '--extract', '--gzip', '--file', str(ARCHIVE),
                    '--directory', str(ROOT.parent), '--same-permissions'],
                   check=True)
    compare(2)
    c.require(identities() == original, 'restored inputs/rows/decisions drift')
    with (HERE/'restored-final-restart.log').open('xb') as stream:
        replay = subprocess.run([sys.executable, '-B', str(HERE/'run.py'),
                                 'run'], stdout=stream,
                                stderr=subprocess.STDOUT)
    c.require(replay.returncode == 1,
              'restored complete cohort must reproduce FAIL without native')
    c.require(identities() == original, 'replay changed rows/receipt/deadline')
    compare(3)
    digest = hashlib.sha256()
    with ARCHIVE.open('rb') as stream:
        for block in iter(lambda: stream.read(1024*1024), b''):
            digest.update(block)
    # Qualification was durably archived/replayed before final execution.
    # Prove its raw row inventory still agrees before dropping that duplicate.
    qual_receipt = c.load(HERE/'archive-receipt.json')
    qual_rows = {p.name: c.sha(p) for p in sorted((QUAL/'rows').iterdir())
                 if p.is_file()}
    c.require(qual_rows == qual_receipt['identities'][QUAL.name]['rows'] and
              c.sha(QUAL/'manifest.json') == qual_receipt['identities'][
                  QUAL.name]['manifest_sha256'], 'qualification drift')
    c.put(HERE/'final-archive-receipt.json', dict(
        status='RETAINED_VALID_COLD_FAIL_NOT_TASK24_PASS',
        archive=str(ARCHIVE), archive_sha256=digest.hexdigest(),
        archive_size=ARCHIVE.stat().st_size, fsync=True, full_comparisons=3,
        restored_documented_restart_exit=replay.returncode,
        native_rows_before_and_after=360, new_native_or_validator=0,
        execution_sha256=original['execution.json'],
        analysis_sha256=original['analysis.json'],
        complete_sha256=original['complete.json'],
        qualification_retention_sha256=c.sha(HERE/'archive-receipt.json'),
        ram_released=True, no_retry_or_replacement=True))
    shutil.rmtree(ROOT)
    shutil.rmtree(QUAL)
    print('VALID_COLD_FAIL_RETAINED_REPLAYED_NO_NEW_NATIVE_RAM_RELEASED')


if __name__ == '__main__':
    main()
