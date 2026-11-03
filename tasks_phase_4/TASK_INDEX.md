# Phase 4 implementation task index

**Historical availability:** unavailable old artifacts are not prerequisites
for local Task31. Qualify current inputs/evidence independently; the old
TASK32 runtime and state remain unlocated and cannot support same-epoch resume.

**Current scope:** autonomous local replacement execution is
specified in [PLAN_31_revised.md](../PLAN_31_revised.md). It supersedes the
prepared-selector architecture described below. Task 31 is incomplete;
Task 32 remains paused with its epoch identity recorded, while the original
runtime and state are unlocated. No task completion is implied by this plan.

## Active execution and dependency rules

Use [local TASK_01–27](../tasks/TASK_INDEX.md) for replacement Task 31 work.
[TASK_02 reconciliation](../tasks/evidence/TASK_02/DECISIONS.md) adopts minimum
learning/durability/concurrency policies autonomously. Local TASK_03–27 proceed
on accepted predecessor evidence without human approval or A1 resume receipt.
The sandbox-scoped common contract retires host ownership/worker-stop and
exclusive-machine duties; only task-launched processes are awaited. TASK_04
previously froze contract v1 at <=1.10x median/p95; requalify its evidence for
the current runtime without changing it. Neither the old 10-second/80-run gate
nor prepared artifacts, workers/
lifecycle or automatic legacy restoration are replacement duties. Explicit
save, single-writer use and volatile reset replace historical guarantees as
recorded in TASK_02; no approval request remains for those decisions.

- Historical TASK_31 depends on accepted local replacement milestones through
  TASK_27, with preserved fixed TASK_30 corpus/goals and applicable evidence.
- Historical TASK_32 stays paused at its exact C7 source/runtime epoch. A new
  learner experiment needs separate authorization, a declared new epoch and
  isolated stores; do not substitute it into the old run.
- TASK_33 still needs completed matched uninterrupted evidence, restarted
  equality, independent paired statistics and every-loss investigation.
- TASK_34 still needs accepted Task 31 and Task 33 and retains the final product/
  documentation/evidence audit and fresh-process user workflow. Local Task 31
  completion is not whole-phase closure. No experiment-scope change is approved.

## Historical task breakdown

**Everything below, including tables, scheduling and performance requirements,
is historical.** Completed acceptance/evidence remains historical; incomplete
old experiments remain incomplete. Current dependency/pause rules above and
active TASK_31–34 sections take precedence. Do not execute old instructions.

Source: [Phase 4 plan](../PLAN_phase_4.md), especially §13 (W1–W12).
Baseline: `ff9c30e5196532918da5edd54745f6244dda3717`, with completed
Phase 0–3 interfaces. Implementation branches start from
`origin/develop`, incorporate required predecessors, and target
`develop`. These files specify future work; their creation completes
none of the implementation tasks.

There are **34 bounded tasks**. Each includes a brief Context section,
focused reading, explicit scope, tests/acceptance, and handoff rules.
Whole-plan goals guide each task but are not its acceptance criteria.
Track execution in [PROGRESS.md](PROGRESS.md).

Owner redesign, 2026-10-19 extends TASK_31 to implement build-generated
selector artifacts, cheap attachment, indexed user recovery and separate
cold/warm measurements (plan §§7.4–7.5/12.2). This includes necessary
extensions of completed generation/cache/session/harness interfaces; their
historical completion does not certify the redesigned normal path. No new
task IDs or completion-log entries are introduced by this planning update.

Implementation lands in the existing `holyhammer` checkout. Keep sealed
runtime checkouts frozen; use isolated worktrees for review fixes or when
source changes would affect running consumers. Branch new work from
`origin/develop`, incorporating required predecessors before implementation.

## Tasks and dependencies

Dependencies mean landed interfaces/evidence, not permission checkpoints.
Numbers refer to task IDs. No predecessor's implementation needs to be
repeated; consume its signature and compact acceptance evidence.

| ID | Task | Package | Depends on |
|---|---|---|---|
| 01 | [Read-only logical-context snapshot APIs](TASK_01_snapshot_readers.md) | W1 | — |
| 02 | [Kernel-neutral explicit binder opening](TASK_02_binder_opener.md) | W1 | — |
| 03 | [Captured feature extraction and complete witnesses](TASK_03_captured_features.md) | W1 | 01, 02 |
| 04 | [Canonical identities and revision scopes](TASK_04_data_identities.md) | W2 | 03 |
| 05 | [Evidence records, exact merge, and versioned codecs](TASK_05_data_records_codecs.md) | W2 | 04 |
| 06 | [Pure candidates/documents/observations NB rebuild](TASK_06_nb_materialization.md) | W3 | 05 |
| 07 | [Pure incremental updates and exact retractions](TASK_07_nb_incremental.md) | W3 | 06 |
| 08 | [Shared validated built and runtime theory inventory](TASK_08_theory_inventory.md) | W4 | 05 |
| 09 | [Canonical per-theory base generation and resume](TASK_09_base_generation.md) | W4 | 08 |
| 10 | [Validated base reader, merge, and captured live fallback](TASK_10_base_loading.md) | W4 | 09 |
| 11 | [Framed journal codec and valid-prefix replay](TASK_11_journal_replay.md) | W5 | 05 |
| 12 | [Interprocess locking, synchronized commits, and repair](TASK_12_journal_commit.md) | W5 | 11 |
| 13 | [Durable reset epochs, compaction, and migration](TASK_13_journal_maintenance.md) | W5 | 12 |
| 14 | [Portable per-theory integer features and contributions](TASK_14_integer_caches.md) | W6 | 07, 10, 13 |
| 15 | [Validated base/delta composition and assembled model caches](TASK_15_assembled_cache.md) | W6 | 14 |
| 16 | [Separate immutable learning configuration](TASK_16_learning_config.md) | W7 | — |
| 17 | [Captured session views, hooks, and provisional promotion](TASK_17_session_capture.md) | W7 | 15, 16 |
| 18 | [Coalescing worker and immutable model publication](TASK_18_session_worker.md) | W7 | 17 |
| 19 | [Asynchronous controls, reset fencing, and shutdown](TASK_19_learning_controls.md) | W7 | 18 |
| 20 | [Portable heap lifecycle registration and wrappers](TASK_20_heap_runtime.md) | W7 | — |
| 21 | [Learning-service quiescence and real heap restart](TASK_21_heap_session.md) | W7 | 19, 20 |
| 22 | [Explicit captured selector constructors and lazy MePo](TASK_22_captured_selectors.md) | W8 | 17 |
| 23 | [Live hammer integration and unchanged TacticToe surface](TASK_23_public_hammer.md) | W8 | 21, 22 |
| 24 | [Reconstruction-owned minimized-proof consumer contract](TASK_24_checked_evidence.md) | W8 | 23 |
| 25 | [Standalone base command and both build-driver targets](TASK_25_build_command.md) | W9 | 14 |
| 26 | [Explicit evaluation training views and journal provenance](TASK_26_eval_training_views.md) | W10 | 24, 25 |
| 27 | [Deterministic held-out suite and paired chronological runner](TASK_27_eval_chronology.md) | W10 | 26 |
| 28 | [Durable paired checkpoints and restarted incremental replay](TASK_28_eval_checkpoint.md) | W10 | 27 |
| 29 | [Fresh-process readiness instrumentation and benchmark driver](TASK_29_readiness_harness.md) | W11 | 23, 25 |
| 30 | [Integrated correctness, platform checks, and sealed run inputs](TASK_30_validation_preflight.md) | W11 | 28, 29 |
| 31 | [Deliver prepared selectors and certify cold/warm readiness](TASK_31_readiness_gate.md) | W4, W6–W9, W11 | 30 |
| 32 | [Measure static versus incremental human proofs](TASK_32_heldout_paired_runs.md) | W11 | 30 |
| 33 | [Restart equality, paired statistics, and loss investigations](TASK_33_restart_comparison.md) | W11 | 32 |
| 34 | [User documentation and evidence-backed phase closure](TASK_34_exit_docs.md) | W12 | 31, 33 |

## Work-package coverage and context limits

| Plan package | Tasks | Split |
|---|---|---|
| W1 | 01–03 | Snapshot readers; kernel binder API; captured features/witnesses. |
| W2 | 04–05 | Exact identities; durable evidence, merge, and codecs. |
| W3 | 06–07 | Pure rebuild compatibility; incremental updates/retractions. |
| W4 | 08–10 | Shared inventory; generation/resume; validated read/fallback. |
| W5 | 11–13 | Framing/replay; locked commit/repair; reset/compaction/migration. |
| W6 | 14–15 | Per-theory integer caches; validated assembled composition. |
| W7 | 16–21 | Config; capture/promotion; worker; controls; runtime/session heaps. |
| W8 | 22–24 | Captured selectors; public APIs/TacticToe; checked consumer. |
| W9 | 25 | Standalone generator and both build-driver targets. |
| W10 | 26–28 | Training views/journal; chronology; durable paired restart. |
| W11 | 29–33 | Benchmark tooling; preflight; readiness; paired/restarted runs. |
| W12 | 34 | Documentation, release notes, and evidence-backed closure. |

Each task is sized around a bounded interface or validation deliverable
that one agent can implement and verify in a 200k context window.
In particular, storage framing is separate from commit and maintenance;
session capture, worker publication, controls, and heap lifecycle are
separate tasks; evaluation protocol work is separate from measured runs.

Read the source plan's common decisions once, then the task-specific
sections and relevant source regions. Do not load the whole historical
research archive, all prior task files, or bulk benchmark journals into
context. Keep raw outputs on disk and use compact manifest/digest
certificates. Long measurement tasks use resumable per-episode/process
batches; elapsed runtime does not imply accumulating an entire run in
context. A substantial discovered defect gets its own bounded follow-up
with an explicit dependency; never expand one task into the entire phase
or waive its acceptance criteria to fit the context window.

TASK_01, TASK_02, TASK_16, and TASK_20 have no Phase 4 dependencies.
TASK_01 is the recommended first task. After TASK_05, the pure learner,
inventory/base, and journal branches can advance independently. TASK_14
rejoins them only after their real contracts and storage are implemented.
TASK_22 and TASK_25 have earlier interface-level dependencies than the
complete W8/W9 packages; public integration still waits for the service
and heap contracts. TASK_31 and TASK_32 consume the same sealed preflight
independently. Run performance measurements without competing workloads
that would invalidate the sealed machine profile.

These are scheduling possibilities, not a requirement to spawn agents.
Shared-file changes (notably selftest.sml, signatures, and build rules)
must be integrated deliberately. The base-manifest lock in TASK_09 and
journal adapter in TASK_12 should share a narrow filesystem abstraction;
neither may temporarily replace advisory locking with unlocked writes.

## Contract and gate coverage

| Plan contract (§12.1 unless stated) | Primary tasks |
|---|---|
| Identity/codec and revision/variant distinctions | 03–05 |
| Snapshot/feature capture, both kernels | 01–03, 17, 22 |
| Dependencies, aliases, missing members, classification | 05–07, 09, 17 |
| Model counts, witnesses, IDF, retraction/rebuild | 06–07, 15 |
| Base coverage, concurrency, layout, fallback | 08–10, 14–15, 25 |
| Journal framing, commits, recovery, reset, maintenance | 11–13 |
| Lifecycle, restore, hooks, workers, shutdown, heap restart | 17–21 |
| Checked reconstruction/minimization boundary | 24 |
| Evaluation leakage, isolation, chronology, resume | 26–28, 32–33 |
| Correctness/build/platform checks (§§12.0, 12.3) | Narrow affected tasks; evidence/integration milestone 30; audit 34 |
| Readiness instrumentation and measured budget (§12.2) | 29, 31 |
| Held-out paired evidence and loss investigation (§11) | 27–28, 32–33 |
| Documentation and closure artifacts (§14) | 25, 34 |

Every implementation task lands its meaningful hermetic selftests.
Interprocess lock, crash, and restart contracts require real subprocesses
as well as injected failure tests; use bounded barriers/deadlines.
Run directory harnesses through Holmake with the repository heap bands:
portableML through src/1 use --poly_not_hol; other directories before
src/boss use --holstate=<repo-root>/bin/hol.state0; src/boss onward use
ordinary Holmake. Honor the configured build sequence and both-kernel
requirements. Follow the plan's §12.0 validation policy: batch edits,
freeze source/tests/runtime during execution, and run narrow checks for
changed behavior. At the affected compiled integration/dependency
milestone, use `bin/build -t --seq=tools/sequences/upto-parallel` when no
applicable passing result exists; it does not replace HolyHammer's
affected tests. Full builds use `-F` explicitly.

Retain passing results with their command, scope and relevant identities.
TASK_30 reuses earlier kernel, platform, prover and unchanged-component
evidence, checks changed integration, and completes one successful
full-corpus preparation and verified seal. That preparation produces the
fixed, outcome-independent inputs and resumable stores for TASK_31–33;
do not duplicate it or its integrated dry-run for another receipt.
TASK_34 audits acceptance evidence, exercises the final user workflow,
and checks documentation. Broad/expensive repeats require a relevant
change or failure that invalidates evidence, or missing required coverage.
Record the reason and rerun only affected checks/measurements; a new task
or documentation-only edit does not itself invalidate passing evidence.

Readiness is full requested context and ranking completion. TASK_31
requires 20 fresh processes per condition and p95 <=10 seconds for
conditions 1 and 2 on the sealed whole-stdlib profile. Neither a job
receipt nor unmeasured performance closes that gate. TASK_32/33 require
the bounded deterministic held-out suite, exact chronology, matched
conditions, restart equality, and honest paired outcomes; no positive
delta or significance gate is added. Unavailable required platform
coverage is unverified and remains a blocker.

Generated bases, journals, caches, and bulk benchmark outputs remain in
isolated ignored artifact directories. Compact reports link sealed
manifests and digests. TASK_34 writes
`.agent-files/reports/PHASE4_EXIT.md` and updates the parent phase
description only with verified evidence, preserving Phase 3 history.
The Phase 5 live producer, new ranking algorithms, selector retuning,
Phase 7 UX, and HolSmt changes are outside this task set.
