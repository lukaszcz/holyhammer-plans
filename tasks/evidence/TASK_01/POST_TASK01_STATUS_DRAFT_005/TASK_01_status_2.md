# TASK_01 — preservation handoff


**Accepted landing:** nested source/evidence commit `b78aacfdf` and outer
receipt commit `eb2bd3087` were independently reviewed. Local commit-execution
receipts are retained in `evidence/TASK_01/nested-commit-execution-002/` and
`evidence/TASK_01/outer-commit-execution-001/` relative to the tasks directory.
These are concise task-owned receipts. The unrelated working-state baseline,
status and untracked-name list remain only in `/tmp/task01-commit-execution-002/`;
they are not claimed as durably retained or included in the nested commit.
**Current re-audit, 2026-11-03:** [CURRENT_REAUDIT.md](../evidence/TASK_01/CURRENT_REAUDIT.md)
supersedes the old present-tense claims below about paths and clean worktrees.
Original checkpoint refs still match, and seven formerly dirty task-owned
source snapshots now have independently verified WIP commits listed in that
re-audit. Historical `/tmp` roots remain absent or incompletely recovered;
see the reviewed [recovery-candidate audit](../evidence/TASK_01/RECOVERY_CANDIDATES.md).
The user authorizes proceeding without recovering unavailable historical
material; document gaps and do not claim its recovery. Necessary inputs
and evidence for new tasks remain subject to their own qualification. TASK01
acceptance is recorded in PROGRESS.md.
The older evidence and conclusions in the explicitly historical sections below
remain historical, not a current
host or runtime certification. Historical approval wording is superseded by
the current task index for the local task series.

**Current preservation disposition:** the original TASK01 handoff, re-audit
and checkpoint receipts were checkpointed in nested `.agent-files` commit
`3622e117e4eb40e610b066b4f15ea8b047f67815`. The newly reviewed TASK03 source
archive and TASK07 merge capture are described in
[CURRENT_REAUDIT.md](../evidence/TASK_01/CURRENT_REAUDIT.md). They preserve
local source state, not complete runtimes or off-host backups. Their receipts
and the amendment have reviewed path-limited retention;
preserve unrelated nested-repository changes. Active draft worktrees
are not claimed clean.

The earlier `--no-checkout` drafting worktree had an index containing staged
deletions for paths not checked out. Never use an unrestricted add or commit
against that index; this historical warning is not a claim that its original
TASK01 records are still untracked.

**Current scope note (TASK_02):** the common contract now delegates local
TASK_03–27 execution and policy adoption to agents after predecessor evidence
passes. Approval/resume restrictions below are historical and superseded for
that local series, not for old TASK_32 or out-of-scope effectiveness runs.
TASK_01's preservation facts and original evidence are unchanged.

**Historical 2026-10-21 conclusion: complete under the then-revised
sandbox-scoped TASK_01.** The task then explicitly
excludes host worker discovery, ownership and stop/join checks. That scope
supersedes the earlier host-visibility blocker; it is not a deferred acceptance
criterion. Historical receipts below remain unchanged and do not establish a
current host-wide stopped state. TASK_02 may begin documentation/decision work;
implementation, benchmarks and old TASK_32 remain unauthorized.

## Historical commit and interfaces

Documentation-only audit branch: `audit/task01-preservation-20261021`, based
on the actual local `origin/develop`
`cccaa27d7099cbadc886983020cbe745db7793f3`. The documentation commit containing
this handoff originally recorded the blocked audit. This acceptance review
uses the revised task scope and the existing preservation evidence. No product API,
source, build dependency, runtime or historical outcome changed. Main remains
`5652a314a9aa7990eed191f17f77a75bf9ac7ba3`; all stopped source refs remain intact.
Input task/plan/checkpoint documents are retained with the audit because they
were ignored, untracked local documentation, not already versioned inputs.

## Historical evidence and results

- [Inventory](../evidence/TASK_01/INVENTORY.md): exact retained locations,
  epochs, preservation gaps and unrelated dirt.
- [Raw audit receipt](../evidence/TASK_01/verification.json), timestamp
  2026-10-21T09:26:05Z, and [commands](../evidence/TASK_01/CHECKS.md).
- 20/20 durable checkpoint refs match; all 13 existing historical source
  worktrees are clean at their exact recorded HEADs. Seven missing old
  Task28/29 shells have intact source refs and historical retirement receipts.
- All eight retained roots exist. All 2,653 archived reports match originals
  (76,842,809 bytes); all five Task30 archived certificates match originals.
- Current Task31 registry/consumer hashes and old Task32 epoch/cohort/control
  tools/consumer/provider/checkpoint hashes match their pinned records.
  All 4,952 old cohort files exist; 110 source hashes and 169 byte-equal
  regular-file aliases match. No full data-tree traversal/backup/replay.
- Reuse the retained source and semantic evidence only within its original
  coverage. Old final Task31 cold 0/80, warm/reference unrun; latest diagnostic
  three of 32 rankings then MeSh workspace failure. Task32 remains incomplete
  at C7 ordinal 89 / generation 90, checkpoint `820878a2c7e84f…`.
- Plan §2 incorrectly says stopped `mlThmData.sml` is source-identical to
  develop/main. The inventory records actual blob identities and namespace
  changes. TASK_02 must reconcile this; TASK_03 must use the pinned reference,
  not silently import stopped capture helpers. `mlNearestNeighbor.sml` matches.
- Task32 PENDING exists but equals HEAD (not an unfinished distinct checkpoint).
  The historical “no PENDING” shorthand must not prompt marker deletion.

Only preservation/documentation checks were run. No implementation, new
benchmark, HOL build/test run, model/artifact production, Task32 restart or
reporter invocation occurred. Builds are unnecessary for this documentation
change. Old measurement failures and incomplete coverage are not invalidated
or relabelled; they simply are not replacement acceptance evidence.

## Historical commands are superseded, not authorization

Historical records remain unedited in the original main worktree:

- [Phase4 HANDOFF_30](../../tasks_phase_4/HANDOFF_30.md) and
  `W4/.phase4-preflight/HANDOFF-31-33.md`: old readiness `run/report`, paired
  `run`, and restarted `run` commands are historical only, not current tasks.
- [Phase4 HANDOFF_31](../../tasks_phase_4/HANDOFF_31.md): all image/query
  implementation, export, production, profiling and retry instructions below
  its stopped-state heading are superseded. In retained
  `prediction-supplement/`, `AFTER-*.py`, `RUN-*.py`, `RESUME-*.py`,
  `PROFILE-DIRECT.py` and `RUN-AFTER-REVIEW.txt` are historical executable
  records, **not commands to execute now**. Keep their raw failure/success
  records and source bindings; do not rerun them for another receipt.
- [Phase4 HANDOFF_32](../../tasks_phase_4/HANDOFF_32.md): all C5/C7 create,
  qualification, continuation, resume-at-90 and success-only reporting
  instructions are paused. `E32/rollback-paired.command.json`,
  `rollback-paired.result.json` and `rollback-checkpoint-stop-joined.json`
  identify the old run and actual joins, not current executable authority.

W4/E32 and other abbreviations resolve in the inventory. The unchanged
[revised plan](../../PLAN_31_revised.md) and
[task index](../TASK_INDEX.md) govern future work. TASK_01 can unblock only
specification reconciliation, never implementation/measurements. TASK_03+
requires explicit owner resume authorization; the numerical contract still
needs its separate approval. A replacement-learner experiment needs a new
explicit epoch, never substitution into C7.

## Historical watchlist: independent improvements to audit later

This is the preservation watchlist, not a completed port/disposition audit.
Audit focused diffs from pinned develop to main, plus the explicitly retained
Task30/32 leaves where relevant; split mixed commits rather than reverting
or importing the persistent selector platform wholesale.

- **TASK_05 — prover/translation:** prover registry/options, asynchronous
  process runner, output parsing, pipe inheritance and problem isolation;
  `hhProver`, `hhProblemGen`, `hhTptp`, `hhTptpProblem`, `hhTypeEnc`,
  `hhLamTrans`, `hhMonomorph` and export helpers. Preserve type/lambda encoding,
  bounded monomorphization and supported problem formats. History anchors
  include `81a3732f3`, `7cd437d00`, `74df461e0`, `3e01df6ec`, `39d270170`,
  `49ca273a0`, `4be14abd6`, `5f0fc3aa8`, `bfd12a343`, `b65bc4ec1`.
- **TASK_06 — scheduling/reconstruction/public support:** `hhConfig`,
  `hhSlice`, `hhSchedule`, `hhCache`, `hhPreparation`, `hhReconstruct`,
  `holyHammer` support call sites; option/identity correctness, scheduling,
  cancellation/exception handling, cancelled-slice cache behavior, checked
  proof reconstruction/minimization and supplied-premise evidence. History
  anchors include `ab7fe22b9`, `0e7587718`, `7ba8e60b3`, `efda17ddc`,
  `9451229c5`, `f7511d0d5`, `0a93d1d5d`. Keep shared TacticToe semantics.
- **TASK_20 — evaluation/tooling:** `hhEval*`, chronology and held-out discovery,
  isolated comparisons, durable checkpoint/restart and result/report coverage;
  process ownership, failure/interruption receipts, timeline/certificate
  checking, Python drivers, native process entry points and HolyHammer
  build/selftest/runtime docs. Audit independent Task26–30 commits and authored
  Task32 coordinator/report/consumer leaves, including `259103fc1`,
  `28cd8767a`, `2d90062be`, `c229d043e`, `5652a314a`, `dbda3c177`,
  `743458347`, `b2ef1fd13`, `01a60ce51`. Do not inherit their retired learning
  dependencies or reinterpret completed measurements under a new runtime.

## Historical acceptance review against revised TASK_01

The former host-ownership request is superseded by the task's explicit
sandbox-only scope. No host all-clear is inferred and no workers were managed.
The raw receipts' historical BLOCKED labels remain intact for provenance.

Narrow read-only Python/Git checks revalidated all 20 commit/tree refs, the
13 exact clean source worktrees, seven intentionally absent shells, eight
retained roots, and checkpoint/report-inventory SHA256 identities. All 33
recorded file size/mtime checks were unchanged; all 18 external/runtime
resources remain present. Prior byte comparisons of 2,653 archived reports,
five certificates and the bounded cohort/source/alias checks are reused;
no relevant invalidation was found, so expensive checks were not repeated.
Historical handoff links exist. The inventory records unrelated dirt,
preservation limits, exact old epochs and reusable evidence; the watchlist
above covers TASK_05/06/20. No required preservation material is missing.

All revised acceptance criteria pass. No implementation, build/selftest,
benchmark, artifact production or TASK_32 restart/report was performed.
TASK_02 is next for specification reconciliation and approval collection;
its approval requirements are not supplied by this review.

## Historical owned scratch / cleanup

Only owned landing scratch is `/tmp/holyhammer-task01-audit-20261021`, a sparse
documentation worktree on the audit branch. Remove that exact worktree after
its documentation commit and clean-status verification; retain the branch
and the audit documents in the main worktree's `.agent-files/tasks/`.
No other scratch, worker, source checkout, raw evidence, auth anchor or retained
runtime was removed. Unrelated dirt is listed separately in the inventory.
