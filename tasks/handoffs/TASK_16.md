# TASK16 — selected persistence design and measured prototype

Landed in main commit `a867e3d81c` after independent design-stage review.

TASK16 selects one learned-delta snapshot and a caller-serialized, explicit
save/load boundary. The proposed specification and TASK17 fault plan are in
[README-persistence-design.md](../../../src/holyhammer/README-persistence-design.md).
This is design and prototype justification, not production persistence or
a full public restart certification. Implement and validate those separately
in TASK17 and TASK18.

The versioned, bounded snapshot stores exact learned document, proof,
premise and provenance identities, including inactive evidence, without a
theorem library, baseline database or derived count snapshot. CRC32 detects
accidental corruption only; bytes must come from an authorized prior save in
a trusted directory. Restore rebuilds derived counts and rebases only when
a trusted current-context witness establishes compatibility. Session serials
do not establish cross-process identity. Unsupported or uncertain evidence
remains inactive rather than being discarded or falsely activated.

The planned durable save uses an exclusive sibling temporary file, complete
write, file fsync and close, atomic same-filesystem rename and parent-directory
fsync. A success receipt follows directory sync. Before rename a failure
preserves the old target; after rename a sync failure reports publication with
uncertain durability and the complete new generation may be visible. These
guarantees assume a local filesystem and OS honoring rename and fsync, not
hardware failure immunity. Load validates privately before installing a fresh
fenced lineage; an empty successful load also invalidates earlier captures.
Failure preserves the previous state and handles. Updates and reset are
volatile until explicitly saved; one caller serializes mutation and storage.
Legacy stores are unsupported during normal startup, and ranking has no
storage call.

The reviewed [fixed R/M prototype round trip](../evidence/TASK_16/current-prototype-062/REPORT.md)
reconstructed its original inputs independently and checked complete entries,
provenance, counts and re-encoding. At 1,024 observations it wrote 11,859,422
bytes, saved in 0.230088 s and loaded/rebound in 2.550360 s after 2.733898 s
fixture-context setup. At 8,192 it wrote 108,286,043 bytes, saved in 2.156712 s
and loaded/rebound in 26.582277 s after 3.275980 s setup. Save included file
sync, read-back, rename and directory sync; the prototype helper is not the
production phase-aware exclusive-temp implementation.

The separate TASK15 MaSh screen leaves 13.658831362 s projected M headroom
after the entire fixture-context plus load sample. The independently reviewed
[instrumented M authority sample](../evidence/TASK_16/reader-certification-008/trial-001/REPORT.md)
measured 26.181343 s whole restore including 24.888200 s codec, yielding
1.293143 s non-codec elapsed work, plus 0.033639 s across 286 reader hashes
and 0.001517 s ledger seal. Adding these entire latter amounts to the earlier
projection leaves 12.330532362 s. This is a conservative-looking component
comparison across different single runs and fixture contexts, not a proven
upper bound, tail statistic or integrated restart. Timers and dependencies
have the limitations recorded in the linked reports.

Real fixed-M public restore, selection, check, resolution and post-result
oracles passed in the scoped
[prebuilt-heap](../evidence/TASK_16/public-consumer-current-011/trial-001/REPORT.md)
and [kernel-base](../evidence/TASK_16/public-cold-boundary-001/trial-001/REPORT.md)
diagnostics. The former omits earlier authority hashes; the latter's 76.494 s
upper bound charges ordinary base replay and exceeds the 63.4942 s TASK15
postload ceiling. The excess does not by itself prove a comparable budget
failure, and neither observation certifies complete startup. The two initial
kernel-import hashes were measured separately in the authority attribution;
local revision lineage, production transactional import and atomic publication,
verified-before-publication lifecycle, and p95 remain future work.

The independently reviewed [trace-producer-007 M diagnostic](../evidence/TASK_16/trace-producer-007/m-trial-001/REPORT.md)
recorded a 58.209750496 s partial charge, 5.284449504 s below the separate
63.4942 s TASK15 median postload ceiling. It combines a traced union from the
separate build of the exact heap with one current-process sample; it is not
a single-process elapsed time, statistical upper bound or p95. QUse hook
initialization in the parent image is unmeasured, and aggregate QUse/Context
counts do not prove complete event or unexecuted-path coverage. It does not
certify TASK18 or production startup.

The [local DB lineage fixture](../evidence/TASK_16/local-db-lineage-009/REPORT.md)
reproduced a saved proof and local entries in a restricted trusted replay,
reactivated a matching codec observation, and rejected delete/recreate and
tested unobserved mutations. It enumerates localmap separately from named
theory bindings, but does not enumerate the DB reverse index. Its Poly/ML weak
anchors may be collected, causing fail-closed capture; large pre-existing
local-map setup has no measured hard bound. Trusted installation and reader
root, observed deterministic replay, controlled inputs, serialized callers,
immutable fixture data and no raw bypass remain assumptions. This is not a
public installer, unrestricted lineage, or TASK18 certification.

TASK17 must implement the versioned boundary and production authority seams,
then exercise malformed framing, integrity, quotas, schema/revision changes,
inactive/reactivation, local and namespace mutation, read-only/missing paths,
stale captures, empty-load fencing, interruption and each pre/post-rename
failure. TASK18 must measure actual fresh-process public startup and enforce
the full current performance contract. No second format, background service,
baseline serialization or implicit legacy reconstruction is selected.
