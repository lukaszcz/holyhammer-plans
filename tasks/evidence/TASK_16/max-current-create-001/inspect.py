#!/usr/bin/env python3
"""Read-only structural and hash pairing check; not an authority verifier."""
import hashlib
from pathlib import Path

base = Path(__file__).resolve().parent

def frames(data):
    pos = 0
    result = []
    while pos < len(data):
        colon = data.index(b':', pos)
        digits = data[pos:colon]
        if not digits.isdigit() or str(int(digits)).encode() != digits:
            raise ValueError('invalid length')
        start = colon + 1
        end = start + int(digits)
        if end > len(data):
            raise ValueError('truncated frame')
        result.append(data[start:end])
        pos = end
    return result

snapshot = base / 'current-M.snapshot'
h = hashlib.sha256()
with snapshot.open('rb') as f:
    for block in iter(lambda: f.read(1024 * 1024), b''):
        h.update(block)
snapshot_hash = h.hexdigest().encode()
receipt = frames((base / 'current-M.receipt').read_bytes())
if len(receipt) != 6 or receipt[0] != b'all-binding-receipt-v2':
    raise ValueError('receipt format')
_, root, chain, expected_hash, compatibility, encoded = receipt
expected_root = b'8ab8fa6c9c65a15849d017567ee7dbd87945eff1b288e2c73f59cbacdfa6840b'
if root != expected_root or snapshot_hash != expected_hash:
    raise ValueError('root or snapshot hash differs')
if compatibility != b'TASK16/current-M/source-v1' or len(chain) != 64:
    raise ValueError('compatibility or command lineage')
records = [frames(item) for item in frames(encoded)]
if any(len(item) != 3 for item in records):
    raise ValueError('binding record format')
names = [item[0] for item in records]
if names != sorted(set(names)):
    raise ValueError('binding ordering or duplication')
if any(item[1] != b'import' for item in records):
    raise ValueError('unexpected non-import reference')
oracle = frames((base / 'current-M.oracle').read_bytes())
if len(oracle) != 9 or oracle[0] != b'current-max-source-oracle-v2':
    raise ValueError('oracle format')
_, oroot, workload, goal_id, goal_thy, goal_name, goal, entries, counts = oracle
if (oroot != root or workload !=
    b'7c9a1facc33a145b5c072bb0f1089be994bf166039ea54dbacc292295b30da6b'
    or (goal_id, goal_thy, goal_name) !=
       (b"integral/gauge'", b'integral', b"gauge'")
    or not goal or len(entries) != 64 or len(counts) != 64):
    raise ValueError('oracle fields')
print('snapshot_bytes=' + str(snapshot.stat().st_size))
print('snapshot_sha256=' + snapshot_hash.decode())
print('receipt_bytes=' + str((base / 'current-M.receipt').stat().st_size))
print('oracle_bytes=' + str((base / 'current-M.oracle').stat().st_size))
print('referenced_bindings=' + str(len(records)))
print('import_theories=' + str(len({name.split(b'Theory.', 1)[0] for name in names})))
print('bootstrap_root=' + root.decode())
print('command_lineage=' + chain.decode())
print('entry_oracle=' + entries.decode())
print('count_oracle=' + counts.decode())
print('fixed_goal=' + goal_id.decode())
