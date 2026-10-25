#!/usr/bin/env python3
"""Seal final documentation/tools and check zero-start handoff; no launch."""
from pathlib import Path
from unittest import mock

import controller as c
import screen

HERE = Path(__file__).resolve().parent
BASE = screen.ROOT / '.agent-files/artifacts/task31/reference-refresh'
EPOCH = BASE / 'benchmark-005'
RUNTIME = BASE / 'engineering-003'

with mock.patch.object(c.subprocess, 'Popen',
                       side_effect=AssertionError('launch forbidden')):
    evidence = c.load(HERE / 'launch-preflight-005.json')
    c.require(evidence['launch_ready'] and evidence['benchmark_starts'] == 0,
              'passing frozen preflight absent')
    c.verify_frozen(EPOCH)
    c.require(not list((EPOCH / 'rows').iterdir()) and
              not (EPOCH / 'execution.json').exists(), 'matrix start detected')
    count = 0
    for path in (RUNTIME / 'work/candidate').rglob('*'):
        if path.is_file() and not path.is_symlink():
            c.require(path.stat().st_nlink == 1,
                      'writable runtime hardlink: ' + str(path))
            count += 1
    # Documentation-only publication does not invalidate the qualification.
    # Rehash its external tool/source evidence to ensure no post-seal edit.
    for path, digest in c.load(RUNTIME /
                               'qualification-seal-v2.json')[
                                   'external_evidence'].items():
        c.require(c.sha(path) == digest, 'post-qualification source/tool edit')
    sources = {str(p): c.sha(p) for p in sorted(HERE.iterdir())
               if p.is_file() and p.suffix in ('.py', '.sml', '.in', '.md')}
    receipts = {str(p): c.sha(p) for p in [
        HERE / 'launch-preflight-005.json',
        HERE / 'all-tests-final-003.log',
        RUNTIME / 'handoff.json', RUNTIME / 'qualification-seal-v2.json',
        RUNTIME / 'main-semantics-reuse.json',
        RUNTIME / 'native-driver-reuse.json',
        RUNTIME / 'lifecycle-counters.json',
        RUNTIME / 'documented-workflow.json']}
    resources = c.preflight(EPOCH, screen.POLICY)
    projected = (resources['free_disk_bytes'] -
                 evidence['projected_output_bytes'] -
                 evidence['estimated_additional_archive_bytes'])
    c.require(projected >= screen.POLICY['min_free_disk_bytes'],
              'closure resource headroom')
    c.put(HERE / 'publication-seal.json', dict(
        schema='TASK18-new-source-preflight-publication-v1',
        launch_ready=True, matrix_launched=False, benchmark_starts=0,
        performance_acceptance=False, source_revision=evidence['source_revision'],
        immutable_sources=sources, receipts=receipts,
        independent_writable_runtime_files=count,
        resource_readback=resources,
        projected_free_after_outputs_and_archive=projected,
        frozen_manifest_sha256=c.sha(EPOCH / 'manifest.json'),
        frozen_config_sha256=c.sha(EPOCH / 'config.json')))
print('preflight published; parent launch authority still required')
