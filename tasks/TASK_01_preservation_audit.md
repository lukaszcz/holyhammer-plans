# TASK_01 — Verify preservation

Milestone: M0. Dependencies: none. Scope: preservation/documentation audit only.

This task is sandbox-scoped. Host process discovery, worker/run ownership
verification, and stopping/joining pre-existing workers are not required.
No host-side receipt or proof that no workers remain is an acceptance gate.
This scope supersedes broader M0 worker-stop wording for TASK_01; earlier
handoff/progress blockers based solely on host visibility no longer apply.
The user also authorizes proceeding without recovering unavailable historical
artifacts. Document gaps without claiming recovery.
Inputs and evidence required by new tasks still need qualification, or fresh
inputs meeting applicable representativeness and comparison rules. Old TASK32
cannot resume the same epoch without
its original runtime, checkpoint and journal.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

- [Task index and common agent contract](TASK_INDEX.md).
- [Revised plan](../PLAN_31_revised.md), especially §§2, 5–8.
- `../tasks_phase_4/REASSESSMENT_CHECKPOINT.json` and its referenced compact
  report inventory. Inspect actual refs/worktree metadata as needed;
  do not traverse or copy all 41+ GB of retained data.

## Work

1. Verify the recorded durable refs, source HEADs, retained input/result
   locations. Distinguish existing checkpoints from missing
   temporary worktrees. Do not silently substitute a newer source revision.
2. Check worktree cleanliness and uncommitted changes. Preserve relevant
   uncommitted source without overwriting user work. Do not signal or manage
   pre-existing workers as part of this audit. Process visibility limitations
   may be noted for context but do not block acceptance.
3. Produce a compact preservation inventory covering fixed corpus/goals,
   useful diagnostics, raw results, source refs, and old TASK_32 runtime epoch.
   Distinguish source/report archival from a complete relocatable backup.
4. Identify earlier commands as superseded in a current handoff; link their
   historical records rather than rewriting experimental outcomes. List the
   independent prover/translation/scheduling/reconstruction/evaluation
   improvement areas to be audited by TASK_05/06/20.

## Acceptance

- Durable source refs and relevant retained locations have been checked. Missing
  historical material is recorded; recovery is not a Task31 prerequisite.
  Required current-task inputs/evidence must exist and be qualified, or fresh
  inputs qualified against the applicable task’s comparison rules.
- Source worktrees are clean/checkpointed without lost user work. Record any
  untouched unrelated dirt separately.
- A concise inventory and preservation handoff identify reusable
  evidence, preservation gaps, and exact old experiment identities.
- No implementation, new benchmark, artifact production, or TASK_32 restart
  occurred. Existing M0 evidence is reused where verified, not rerun for show.

## Handoff

Use `handoffs/TASK_01.md` and the shared landing/progress rules. This task
unblocks TASK_02 specification reconciliation; the common contract authorizes
later local execution once its predecessor evidence passes, without a human
resume gate. Old TASK_32 remains paused. Describe historical stop/join receipts
as historical evidence only; neither infer nor require a host-wide all-clear.
