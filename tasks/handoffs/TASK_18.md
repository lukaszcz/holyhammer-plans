# TASK18 — current implementation in progress

User requested a **partial commit and stop**. TASK18 remains open; the
[checkpoint](../evidence/TASK_18/partial-checkpoint-001/CHECKPOINT.md) records the main source correspondence, scoped tests,
remaining work and excluded unfinished optimization. Last measured M018 is
source717e48f591; current45250 also includes reviewed control-length bounds5,
whose realistic timing remains unmeasured. No Task19 work is authorized.

Current integration source is `45250d08c6`: reviewed dependency-index57,
native SHA known-answer/differential, feature-hash4 and mandatory fresh-process
training-view split, parsed-term packing5 and owned-stream fusion6. Their
owned worktrees/stages are removed after retention.
See the [acceptance map](../evidence/TASK_18/reference-refresh/ACCEPTANCE-CURRENT.md).

Affected kernel/library+HH functional coverage has a reviewed composed PASS:
upstream components, unchanged whole training fixture62, completed ordinary
functions before readiness, unchanged whole readiness/suffix145/Python48, and
the original5/0 guards. Original failed process exits remain1; canonical E3.2.5 and
PATH including configured Poly repair execution. No target log was fabricated.
The [composed review](../evidence/TASK_18/installed-e-smoke-001/default-main-after-split/COMPOSED-REVIEW.md)
retains the exact source/runtime/coverage limits.

Normal026 recovery/public workflow28/restart33 and final candidate/reference
bindings remain pending. Prefix004 passed4/4 phases and5 clock checks/review.
M018's five candidate phases/fullM semantics pass, but child-clock net
11.471307s versus retained R0179.820258s leaves a gap before the saved.073968s
reader charge. Driver11.543727s is a separate diagnostic; see its
[actual review](../evidence/TASK_18/restore-cache-use-018/ACTUAL-REVIEW.md).
Further restore optimization is pending; work stopped at the user request.
Full57 epoch012 has not launched or passed; complete epoch011 remains validFAIL
470/512 latency+66/66 reference/all57 semantics. See the
[current ledger](../evidence/TASK_18/reference-refresh/CURRENT.md).
TASK18 stays open until the current public workflow and all512/66/semantic
gates pass, followed by the main commit. Stop before TASK19.

The maintained public workflow is documented in
[src/holyhammer/README-observations.md](../../../src/holyhammer/README-observations.md).
From a configured writable checkout, build and start a new learning heap:

```sh
src/holyhammer/learning-heap/build.sh /path/to/learning.state
src/holyhammer/learning-heap/repl.sh /path/to/learning.state
```

Start observation with `holyHammer.hh_learning_start ()` as the first clean
command. Lifecycle calls run through `hh_learning_after_command`; load uses
`{path, recorder, methods}` and save uses `{path, recorder}`. Ordinary kNN/MePo
requests skip learned restoration. Only explicit `Saved` acknowledges durable
publication; memory acceptance, `NotPublished` and `PublishedUncertain` are
distinct outcomes. Serialize the owning caller's readers, writers, learning
operations and HOL/namespace mutations; concurrent sharing is unsupported.
Reset is volatile until explicitly saved. No migration, state discovery,
automatic save or ranking-time persistence is introduced.

## Historical accepted epoch

The remainder records the earlier source/runtime only. Its completion,
commands and measurements do not certify the current implementation.

Implementation: `003065a55e249324f1242a52619dfbb8cf31ee66`, preceded by
`aa88cdfe87b14ef4dd166fa2e37172c5f9c0a5dd`, existing branch
`task18-bounded-integration`. Product source is in the donor worktree
`/tmp/holyhammer-task18-repair`; complete consumed source/runtime and evidence
are retained under the receiving checkout's `.agent-files/`. No sole `/tmp`
dependency. Receiving `holyhammer` and paused old experiment are unchanged.

[Acceptance and coverage/identity map](../evidence/TASK_18/reference-refresh-004/ACCEPTANCE.md).
**57/57 processes, 512/512 latency and66/66 reference-validity PASS**. Frozen
verify/normalize/checker and independent Decimal50 arithmetic pass. Actual
completed-run restart launches ZERO children/validators and preserves402
original receipt files. Final full retention inventory passes TWO path/byte
readbacks:25,821 files/8,276,212,505 logical bytes; gzip inventory readback exact.
This is engineering acceptance, NOT final certification or final sample credit.

## Public workflow and policies

From a fresh writable checkout/copy at source `003065a55` (never build in a
frozen retained runtime/source root):

```sh
(cd src/holyhammer/runtime && ../../../bin/Holmake)
bin/hol --holstate=src/holyhammer/runtime/holyHammer.state
```

Public SML controls: `holyHammer.hh_learning_load requests path`,
`hh_learning_capture`, `hh_observe_human`/`hh_observe_checked`,
`hh_learning_info`, `hh_learning_state`, `hh_learning_save path`, `hh_unlearn`.
Explicit requested methods precede restore: ordinary kNN/MePo skip learned
setup/path handling. Learned methods charge bootstrap/imports/compatibility/
actual file restore and first rank. Only explicit save reports durable `Saved`;
`NotPublished` and `PublishedUncertain` are distinct, not lost observations
called success. Memory acceptance alone is not persistence. Missing/malformed/
corrupt/incompatible/read-only/exception cases preserve the documented memory
and publication outcomes. Unsaved reset is volatile; reset+save durable.
Caller-serialized single owning writer; concurrent path sharing unsupported.
No automatic legacy migration/save, old-store recovery, library database,
background platform or ranking-time file access.

Exact supported examples/errors are in retained
`artifacts/task31/reference-refresh/engineering-003/work/candidate/`
`src/holyhammer/{README-persistence.md,runtime/README.md}` (relative to
`.agent-files/`). The actual final documented six-process normal-heap workflow
passed60 assertions on this unchanged epoch. Current runtime/lifecycle143,
R4 provenance22, realistic public operations24 and all128 independent rankings
pass. Applicable TASK17 faults and real uncached E/checked-proof workflow are
mapped in the acceptance report; no extra host-crash guarantee is claimed.

## Raw timings, identities and read-only replay

From the RECEIVING checkout root, all retained paths under `.agent-files/`:

- Full raw rows, logs, starts, resource/validator receipts, inputs, tools and
  consumed source/runtime: `artifacts/task31/reference-refresh/benchmark-006/`.
- Complete manifests, initial/renewed preflights, commands/exit receipts,
  independent arithmetic/restart/audits:
  `tasks/evidence/TASK_18/reference-refresh-004/`.
- Full twice-read inventory:
  `artifacts/task31/reference-refresh/benchmark-006-audit/`.
- Current qualification/independent fixtures: `engineering-003` and
  `semantics-native-011` under the same artifacts root.
- Shared TASK11/R1-R6 preservation/reuse map: acceptance report,
  `reference-refresh/retention-report.md` and predecessor `manifest-v2.json`.
  Main13716/55 new pure checks are credited; four unexecuted tentative public
  assertions and historical missing generated objects are not credited.

```sh
B="$PWD/.agent-files/artifacts/task31/reference-refresh/benchmark-006"
python3 -B "$B/tools/controller.py" verify "$B"
python3 -B "$B/tools/checker.py" "$B/checker-manifest.json" \
  "$B/normalized.json"
# Completed restart only: rehashes original receipts, launches ZERO children.
python3 -B "$B/tools/controller.py" run "$B"
```

Do NOT rematerialize/prepare or republish exclusive normalized.json. Manifest
SHA256:`a451ba8d155e08bae472e9b77c0369a30a46689cbd3ca1c3972815a7932e39f4`;
completion:`046c71948e3f7514b0c6fca2d9e903631196c22872b314ee51808fc2b5c27b7f`;
compressed inventory:
`02a70eb1cf11a72a0e0fa6517c110555d8f4c7cdfc86fa594640535def3fdb1a`.
The full report binds remaining sources/runtime/executable/theory/checkpoint
and control hashes. Run2674.634s <4200s; all fixed resources/noise controls pass.
All task-owned processes finished. New preparation/audit/runtime/failed staging
is deliberately retained reproducibility material, not disposable scratch.
Local retention/hardlinks share one failure domain; no off-host backup claimed.

Historical TASK22 503/560 FAILURE, benchmark003 INVALID,004 valid511/512
FAILURE,005 disk INVALID and missing26 losses remain unchanged. Historical
large originals are verified gzip objects in `storage-archive-001/`; its
WORKFLOW.md gives exact original-path restore/cleanup, never checker bypasses.
The passing006 is the ONE replacement of005 after renewed stable capacity,
not recovered historical evidence. Initial blocked snapshots below are history.

TASK11 shared repair and TASK18 are complete. TASK22 is unblocked for its own
reconciliation/removal map, not silently completed. TASK23-27 still require
final freeze/sampling/certification/workflow gates. Old TASK32 remains paused.

## Historical pre-acceptance handoff (superseded; preserved)

The following blocked account predates benchmark006 completion and is NOT the
current status.

Current implementation: `003065a55e249324f1242a52619dfbb8cf31ee66`, preceded by
namespace portability fix `aa88cdfe87b14ef4dd166fa2e37172c5f9c0a5dd`, on existing
`task18-bounded-integration`. Original paused `holyhammer` epoch is unchanged.
[Current acceptance/resource ledger](../evidence/TASK_18/reference-refresh/CURRENT.md).

## Current commands, evidence and outcome

All following paths are relative to `.agent-files/`.

- Public commands/policies: retained source
  `artifacts/task31/reference-refresh/engineering-003/work/candidate/`
  `src/holyhammer/{README-persistence.md,runtime/README.md}`. Actual final
  documented six-process normal-heap workflow passed 60 assertions. Explicit
  load precedes ranking; only explicit successful save claims durability;
  caller-serialized single writer; concurrent path sharing unsupported.
- Current runtime/independent fixture/commands:
  `tasks/evidence/TASK_18/reference-refresh-003/READY.md`; source 003065,
  runtime `engineering-003`, semantics `semantics-native-011`. All 16 public
  arms/128 exact rankings, 143 runtime/lifecycle, 22 current R4 and 24 operation
  assertions pass. No final-certification credit is claimed.
- Shared TASK11/R1–R6 preservation map and exact archive identities:
  `tasks/evidence/TASK_18/reference-refresh/retention-report.md` and
  `artifacts/task31/reference-refresh/predecessor-001/manifest-v2.json`.
  Historical generated-object losses are documented; current R4 was renewed.
- Raw timing epochs: `artifacts/task31/reference-refresh/benchmark-00{3,4,5}`.
  003 INVALID (driver compile); 004 valid FAILURE, 511/512 latency and 66/66
  reference-validity checks; 005 current-source INVALID (disk floor at slot34).
  The original 503/560 historical failure and missing26 loss record remain.
- Large historical bytes are verified lossless gzip objects under
  `artifacts/task31/reference-refresh/storage-archive-001/`. Its `WORKFLOW.md`
  gives exact original-path extraction/readback/cleanup commands; unchanged
  old checkers must not be run against absent raw paths or patched to bypass
  their hashes. `REPORT.md` records original/archived hashes and inventories.
  Current required runtime/oracle inputs remain live. No sole `/tmp` dependency
  and no off-host backup are claimed.

**Current continuation:** [replacement readiness](../evidence/TASK_18/reference-refresh-004/READINESS.md).
Gate014 renewed ALL dependencies with 109,456,404,480 bytes free. Full archive
readback passed (1,584 streams, 53,508 protected entries). New materials008 and
benchmark006 are now PREPARED: full zero-start preflight, exact 57 slots/17
oracles, semantic/source/runtime/control/heap/resource checks pass. Manifest
SHA256 is `a451ba8d155e08bae472e9b77c0369a30a46689cbd3ca1c3972815a7932e39f4`.
Nine new synthetic archive-preservation tests pass; unchanged 100-test driver/
controller/checker evidence remains applicable. Historical 003/004/005 frozen
and completion hashes were fully verified, including lossless archived bytes.
Interrupted staging007 is retained, not resumed; it launched no native process.

**Blocker:** sustained unexplained retained-filesystem allocation, not current
failure of the scalar 22.303 GiB gate. With all task preparers/auditors finished,
a fixed five-minute window lost 4,754,214,912 bytes, leaving 47,143,546,880 bytes.
That observed rate cannot support the unchanged 4200s run/output/archive/floor
plan. This projection is not a forecast bound; the existing requirement to
resolve continuing allocation before launch is unsatisfied. No suitable extra
persistent volume is exposed, and no other user's/predecessor files were
cleaned. Resource decline must stop or sufficient stable durable headroom must
be supplied, then both prepared checks renewed. Exact commands/raw observations
are in the new readiness report; do NOT rematerialize benchmark006. It has ZERO
native starts and remains the unspent sole replacement. All task-owned processes
finished; new artifacts/scripts/failed staging remain retained. No sole `/tmp`
dependency, off-host backup, current timing verdict or completion commit is
claimed. TASK11/18/22 remain incomplete; TASK23–27 stay blocked. No completion
entry was added.

## Historical handoff (superseded policy; preserved context)

The following original account predates REFERENCE_REFRESH.md. Its requirement
for both missing historical groups is superseded, not a current prerequisite.

Current implementation `fc999e037`, evidence `a68889577`, branch
`task18-bounded-integration`, W=/tmp/holyhammer-task18-repair.
Raw E=/tmp/holyhammer-task18-allocation-evidence.
[Current verification/blocker](../evidence/TASK_18/VERIFICATION-repair.md).
Full API/policy/history and reports are committed on that branch:
`.agent-files/tasks/{handoffs/TASK_18.md,evidence/TASK_18/allocation-followup/}`.
Original holyhammer source/paused experiments remain unchanged.

## Interfaces / public workflow

From W:

```
(cd src/holyhammer/runtime && ../../../bin/Holmake)
bin/hol --holstate=src/holyhammer/runtime/holyHammer.state
```

Public SML: `holyHammer.hh_learning_load requests path`,
`hh_learning_capture`, `hh_observe_human`/`hh_observe_checked`,
`hh_learning_info`, `hh_learning_state`, `hh_learning_save path`, `hh_unlearn`.
Load chooses requested methods before restoration: kNN/MePo skip all learned
setup/path handling. Learned methods charge bootstrap/imports/restore/first rank.
Memory acceptance is not successful persistence. Only explicit save can return
`Saved`, `NotPublished` or `PublishedUncertain`; no automatic load/save or old
store recovery. Missing/error preserves memory/epoch. Unsaved reset is volatile;
reset+save is durable. One caller-serialized owning mutating session per path;
concurrent path sharing is unsupported. No background platform is introduced.
See W/src/holyhammer/README-persistence.md and runtime/README.md.

## Evidence / remaining acceptance

Main13661, affected upto-parallel build, runtime tests and117 fresh public
lifecycle/real-checked-proof assertions pass. NEW public E/R/G/M charged startup
is1.332836/1.891429/2.026522/2.280531s with exact retained output parity. One
sample/state is NOT engineering acceptance; earlier failures stay retained.

Read-only audit (no native launch):
`python3 -B W/.agent-files/tasks/evidence/TASK_18/allocation-followup/verify.py`.
It verifies raw receipts, consumed runtime archives and source identities,
explicitly reporting NOT COMPLETE. Keep E, W and all predecessor/failed epochs;
all task-owned children have finished, scratch is retained for reproducibility.

Missing26 exact original natural3 raw reference files prevent validation of
the mandatory560 parent/postload/warm inequalities. Required paths/hashes are
in W/.agent-files/tasks/evidence/TASK_18/repair/reference-recovery.json. Both
reference groups remain mandatory; no fabricated raw or denominator replacement.
TASK11/18/22 remain incomplete; TASK23–27 blocked. No new completion entry.
