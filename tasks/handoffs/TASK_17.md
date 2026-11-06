# TASK17 — learned-delta persistence handoff

Main commit: `d64f90b20c`.

This records the TASK17 implementation, validation and remaining TASK18
public lifecycle integration.

## Representation and interfaces

`HHDLTA01` version 1 is the single production snapshot representation. It has
an outer length/CRC32 envelope, at most 64 independently retained owners and a
bounded representative-stamp table. Each owner has a canonical, independently
checksummed string/descriptor/proof payload, preserving exact identities,
provenance and the selected representative. Compatible owners project to a
deduplicated active state; incompatible or unproved evidence remains retained
and inactive. CRC32 detects accidental corruption; it is not authentication.
No baseline library, aggregate model, ranking or worker queue is serialized.
See [design](../../../src/holyhammer/README-persistence-design.md) for framing,
canonical validation, quotas and operational budgets.

`hhLearnDelta.encode_snapshot`, `decode_snapshot`, `encode_retained`,
`stored_add`, `stored_reset` and `snapshot_projection` implement the pure
boundary. Decode builds a private candidate before returning it. Errors use
`CodecFailure`, including `Resource`; bounded in-memory states may still hit
explicit wire, scratch or work limits and must not be silently pruned.
`persistence_context` and `persistence_context_of` add the live context and
namespace fences required for `capture_authority`. `hhAuthority` supplies an
opaque witness from the trusted reader/bootstrap and observed replay; an
ordinary context alone cannot issue one. The caller is responsible for
atomically installing a successful candidate and its lifecycle fence. Public
restart/install wiring remains TASK18.

`hhDeltaIO.load` reads a bounded regular file; only ENOENT means missing.
`save` accepts an already encoded immutable snapshot and read-back validator.
The caller must validate the read-back by actually decoding it with the codec
under the appropriate context and authority; any `CodecFailure` must reject
the candidate before rename. Never acknowledge unchecked bytes as saved.
A successful `Saved` requires exclusive sibling creation, complete write,
file fsync and close, validated read-back, same-filesystem rename, parent
fsync and close. Pre-rename failure reports `NotPublished` and preserves the
previous target; a post-rename failure reports `PublishedUncertain`, with a
complete new generation possibly visible. `save_with_completion` runs
completion masked and returns its exception separately from the publication
outcome. An outer mask is needed if a pending asynchronous interrupt must not
preempt the caller's result handoff. Final symlinks are followed for trusted
loads but rejected for saves.

These guarantees assume a trusted existing durable local directory, a local
filesystem/OS honoring atomic rename and file and directory fsync, and a
serialized caller. Callers serialize all delta operations against every codec
operation, plus HOL, namespace and path mutation; there are process-global
codec meters/hooks and no concurrent-writer protocol. Portable activation
also assumes trusted snapshot bytes, loader and installation, SHA-256
collision resistance, deterministic observed replay and no raw namespace,
compiler or loader bypass. A lost weak lineage anchor and unknown/unobserved
contexts fail closed. Unacknowledged updates may be lost; external deletion,
hardware corruption and host power-loss behavior are not certified by tests.

## Validation and measurements

- [Filesystem faults](../evidence/TASK_17/fs-review-001/receipt.txt) cover
  create/write/partial writes, read-back, validation, close, file and
  directory sync, rename, cleanup, missing/read-only paths, real post-rename
  uncertainty, interruption and task-owned SIGKILL children. The receipt
  retains the exact build/run commands and matching earlier runtime identity.
- [Maintained selftest entry points](../evidence/TASK_17/maintained-selftests-001/REPORT.md)
  run the filesystem fault suite and actual authority/bootstrap/replay tests
  with the appropriate heaps, and add the SHA vectors to the postkernel
  `HOLSELFTESTLEVEL` target. The focused Poly/ML workflows and a separate
  Moscow ML SHA compilation and test passed. The
  [ordered selftests](../evidence/TASK_17/maintained-selftests-002/REPORT.md)
  also passed against the final codec. The integration target's
  [source binding](../evidence/TASK_17/source-binding-001/REPORT.md) was
  separately checked with the runtime and tested sources in different paths.
- [Grouped and real-authority integration](../evidence/TASK_17/startup-integrated-001/REPORT.md)
  retains the five-process real namespace/restart/promotion regression:
  exact namespace ABA, pending and committed command fences, same- and
  cross-command extensions, failed-command discard and escaped-witness
  revocation. [Iteration 001](../evidence/TASK_17/integration-001/REPORT.md)
  contains exact count/ranking oracles, corrupt-load preservation, pre- and
  post-publication failures, reset fencing, the diagnosed wrong-HOLDIR build
  failure, corrected main selftest and observation result. The later NB alias
  failure is retained in [iteration 002](../evidence/TASK_17/integration-002/REPORT.md);
  the corrected NB suite passed in
  [iteration 003](../evidence/TASK_17/integration-003/REPORT.md).
- [Real-authority 279-theory M sample](../evidence/TASK_17/startup-integrated-001/REPORT.md)
  restored 8,192 active observations into the public MaSh initializer and
  matched the complete 128-name oracle after selection/check/resolve. One
  sample was 36.008 s post-theory and 63.45 s whole-process, below the separate
  TASK15 median ceilings 63.4942 s and 93.113855 s; peak RSS was 2,666,608
  KiB. It used a prebuilt heap with 44 imports and is not p95 or TASK18
  certification. Its codec source predates the later per-owner incidence scan
  credit change; no full startup rerun with that final source is claimed.
- [Payload boundary](../evidence/TASK_17/boundary-integrated-001/REPORT.md)
  accepted exactly 134,217,728 semantic bytes, rejected an additional update,
  and saved/restored exact counts: 134,217,920 wire bytes; 2.235 s encode,
  1.944 s save/validation, 1.896 s read/decode; 1,824,388 KiB peak RSS. The
  separate incidence fixture initially failed read-back scan metering at its
  exact 16,777,216 limit. The
  [incidence-credit rerun](../evidence/TASK_17/incidence-credit-001/REPORT.md)
  passed that fixture's rejection, durable save, exact restore and reset with
  the revised codec: 33,723,331 wire bytes, 12.714 s save/validation,
  12.137 s read/decode. Both are single synthetic samples using a test-only
  authority, not bounds for all permitted combinations.
- [R/M codec samples](../evidence/TASK_17/final-perf-001/REPORT.md) predate
  subsequent codec optimization and scan-credit work; their individual
  timings characterize those earlier sources only. No baseline is read from
  the persisted snapshot. The combined exact-quota and operational-work
  policy does not prove all semantically bounded pathological states fit the
  operational budget.

For a fresh rerun, configure and build a matching runtime if one does not
already exist. The recorded `/tmp/task17-authority-fix-kernel` runtime and its
task-owned staging directories are temporary and must not be assumed to
survive cleanup. From the repository root, the maintained integration tests
can then run against that rebuilt runtime:

```sh
task17_repo=$PWD
HOLDIR="$task17_repo" src/holyhammer/persistence-test/run.sh
src/holyhammer/persistence-test/signal-selftest.sh
(cd src/postkernel && HOLDIR="$task17_repo" HOLSELFTESTLEVEL=1 \
  ../../bin/Holmake postkernel-selftest.log)

HOLDIR="$PWD" HHDELTA_SOURCE="$PWD/src/holyhammer" \
HHDELTA_AUTHORITY_SOURCE="$PWD/src/holyhammer" \
  src/holyhammer/delta-integration-test/run-restart.sh

HOLDIR="$PWD" HHDELTA_SOURCE="$PWD/src/holyhammer" \
  src/holyhammer/delta-integration-test/run.sh

# One boundary per process, with a fresh task-owned staging directory.
task17_stage=$(mktemp -d /tmp/task17-boundary-XXXXXXXX)
HOLDIR="$PWD" HH17_SOURCE="$PWD/src/holyhammer" \
HH17_STAGE="$task17_stage" HH17_BOUNDARIES=payload \
  .agent-files/tasks/evidence/TASK_17/boundary-integrated-001/source/run.sh
```

The retained [startup source and launcher](../evidence/TASK_17/startup-integrated-001/source/)
record the measured command and fixed inputs. The launcher contains the
historical integration worktree and runtime paths: adapt those paths and the
qualified theory mounts for a rebuilt runtime before rerunning it. The
[boundary source and runner](../evidence/TASK_17/boundary-integrated-001/source/)
record the independent quota fixtures; set `HH17_BOUNDARIES=incidence` for
the incidence case. The incidence-credit report records the final-source
rerun separately.

The prior full integration build stopped at the wrong-HOLDIR child check;
its passing components and narrowly rerun targets are identified in the
integration reports. Do not represent that invocation as a full passing
build. For a fresh checkout, configure with `poly < tools/smart-configure.sml`;
the normal affected integration command is
`bin/build -t --seq=tools/sequences/upto-parallel` with `HOLDIR` set to the
matching runtime. Reuse still-applicable passing results when a rebuild is
not needed.

## Test sources

The maintained repository tests are in
[`src/holyhammer/persistence-test/`](../../../src/holyhammer/persistence-test/),
[`src/holyhammer/delta-integration-test/`](../../../src/holyhammer/delta-integration-test/),
[`src/holyhammer/delta-codec-test/`](../../../src/holyhammer/delta-codec-test/),
[`hhLearnDeltaSelftest.sml`](../../../src/holyhammer/hhLearnDeltaSelftest.sml),
[`hhDeltaIOSelftest.sml`](../../../src/holyhammer/hhDeltaIOSelftest.sml), and
[`nb-test/selftest.sml`](../../../src/holyhammer/nb-test/selftest.sml).
The authority tests are
[`src/prekernel/selftest.sml`](../../../src/prekernel/selftest.sml),
[`src/postkernel/selftest.sml`](../../../src/postkernel/selftest.sml),
[`authority-selftest.sml`](../../../src/holyhammer/authority-selftest.sml),
[`authority-bootstrap-selftest.sml`](../../../src/holyhammer/authority-bootstrap-selftest.sml),
and [`authority-replay-selftest.sml`](../../../src/holyhammer/authority-replay-selftest.sml).
Startup and quota benchmark sources remain in the retained evidence
directories linked above.
