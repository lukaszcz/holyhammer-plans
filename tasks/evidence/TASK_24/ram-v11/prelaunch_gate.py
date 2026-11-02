#!/usr/bin/env python3
"""Check actual execution-scope identity and capacity before final launch."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
AGENT = HERE.parents[3]
sys.path.insert(0, str(HERE.parent / 'storage-v2/driver'))
import resources

GIB = 1024 ** 3
load = lambda p: json.loads(p.read_text())
freeze = load(HERE / 'freeze.json')
root = Path(freeze['epoch'])
assert not (root / 'execution.json').exists()
assert not any((root / 'rows').iterdir())
observation = resources.check(resources.observe(root),
                              load(root / 'controls/resource-identity.json'))
identity = resources.identity(observation)
assert identity['memory_max'] == 45 * GIB
caps = [Path(name).parent for name, value in observation['limits'].items()
        if name.endswith('/memory.max') and value == str(45 * GIB)]
assert caps
scope = max(caps, key=lambda p: len(p.parts))
for name, value in observation['limits'].items():
    if name.endswith('/memory.max') and Path(name).parent != scope:
        assert value == 'max', 'unexpected bounded memory ancestor'
stats = {k: int(v) for k, v in (line.split() for line in
                                 (scope / 'memory.stat').read_text().splitlines())}
current = int((scope / 'memory.current').read_text())
clean = max(0, stats['file'] - stats['shmem'] - stats['file_dirty'] -
            stats['file_writeback'])
material = load(HERE / 'materialization.json')
# Roots were restored in another scope: charge all non-reclaimable current.
extra = max(0, current - clean)
old_roots = [Path('/dev/shm/.agent-files/task24-certification-ram-v9'),
             Path('/dev/shm/.agent-files/task24-qualification-ram-v9')]
assert all(p.is_dir() for p in old_roots)
old_bytes = sum(int(subprocess.check_output(
    ['du', '-s', '-B1', str(p)], text=True).split()[0]) for p in old_roots)
projection = material['memory_budget_bytes'] + extra + old_bytes
assert projection <= 45 * GIB, 'combined memory projection exceeds scope'
assert observation['available_memory_bytes'] >= (
    material['memory_budget_bytes'] - material['actual_unique_allocated_bytes'])
assert observation['free_disk_bytes'] >= freeze['required_free_bytes']
persistent_free = shutil.disk_usage(HERE).free
v8_archive = AGENT / 'artifacts/task31/task24-ram-v8-cold-failed.tar.gz'
cost = load(HERE.parent / 'storage-v2/cost.json')
evidence_bytes = int(subprocess.check_output(
    ['du', '-s', '-b', str(HERE)], text=True).split()[0])
persistent_required = max(2 * v8_archive.stat().st_size + 8 * GIB,
    2 * (material['copied_bytes'] + cost['retained_budget_bytes'] +
         evidence_bytes) + 2 * GIB)
assert persistent_free >= persistent_required
receipt = dict(status='PASS_PRELAUNCH_CAPACITY', monotonic_ns=time.monotonic_ns(),
               scope=str(scope), identity=identity, scope_current_bytes=current,
               clean_reclaimable_bytes=clean, extra_scope_bytes=extra,
               retained_v9_allocated_bytes=old_bytes, projection_bytes=projection,
               available_memory_bytes=observation['available_memory_bytes'],
               tmpfs_free_bytes=observation['free_disk_bytes'],
               tmpfs_required_bytes=freeze['required_free_bytes'],
               persistent_free_bytes=persistent_free,
               persistent_required_bytes=persistent_required,
               workflow_seal_sha256=hashlib.sha256(
                   (HERE / 'workflow-seal.json').read_bytes()).hexdigest(),
               gate_sha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest())
with (HERE / 'prelaunch-capacity.json').open('x') as stream:
    json.dump(receipt, stream, sort_keys=True, indent=2)
    stream.write('\n')
    stream.flush()
    os.fsync(stream.fileno())
print(json.dumps(receipt, sort_keys=True), flush=True)
