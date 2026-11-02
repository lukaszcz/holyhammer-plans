#!/usr/bin/env python3
"""Post-preparation scoped memory check; no native workload or host census."""
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / 'storage-v2/driver'))
import controller as c
import resources


def main():
    freeze = c.load(HERE / 'freeze.json')
    root = Path(freeze['epoch'])
    material = c.load(HERE / 'materialization.json')
    expected = c.load(root / 'controls/resource-identity.json')
    observation = resources.check(resources.observe(root), expected)
    limit = resources.identity(observation)['memory_max']
    caps = [Path(name).parent for name, value in observation['limits'].items()
            if name.endswith('/memory.max') and value == str(limit)]
    c.require(bool(caps), 'bounded memory ancestor unavailable')
    scope = max(caps, key=lambda p: len(p.parts))
    stats = {k: int(v) for k, v in (line.split() for line in
                                   (scope/'memory.stat').read_text().splitlines())}
    current = int((scope/'memory.current').read_text())
    # No forced cache eviction: clean disk-backed cache is reclaimable; tmpfs,
    # dirty/writeback pages, anonymous and kernel charges remain accounted.
    clean = max(0, stats['file'] - stats['shmem'] - stats['file_dirty'] -
                stats['file_writeback'])
    extra = max(0, current - clean - material['actual_unique_allocated_bytes'])
    projected = material['memory_budget_bytes'] + extra
    c.require(projected <= limit, 'contemporaneous RAM envelope exceeds scope')
    name = sys.argv[1] if len(sys.argv) == 2 else 'memory-qualification.json'
    c.require(Path(name).name == name and name.endswith('.json'),
              'flat JSON output name required')
    c.put(HERE/name, dict(
        no_native_launched=True, scope=str(scope), scope_limit=limit,
        current_bytes=current, clean_reclaimable_bytes=clean,
        existing_extra_nonreclaimable_bytes=extra, projected_bytes=projected,
        materialization=material, resource_observation=observation,
        memory_events=(scope/'memory.events').read_text(),
        preparation_identity='See prepare.time/log/exit for measured peak/cost.'))
    print('RAM envelope verified:', projected, '<=', limit)


if __name__ == '__main__':
    main()
