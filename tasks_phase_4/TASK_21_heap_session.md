# TASK_21 — Learning-service quiescence and real heap restart

Plan package: W7. Plan sections: §§8.1, 9.4, 12.1.
Depends on: [TASK_19](TASK_19_learning_controls.md),
[TASK_20](TASK_20_heap_runtime.md)
Unblocks: TASK_23

## Context

Phase 4 makes HolyHammer learning reusable across sessions: generated
per-theory base evidence plus a revision-compatible user journal feed
immutable models and disposable integer/model caches. The whole plan
adds incremental human-proof learning, asynchronous learn/reset/relearn
controls, a checked minimized-proof consumer for Phase 5, and isolated
chronological evaluation with measured whole-stdlib readiness.
Every distinct eligible proof counts once; canonical strings and exact
identities preserve evidence across cache changes. Live hammer-proof
production remains Phase 5 work, and selector constants stay unchanged.

All work in this task must advance those goals. The ultimate plan goals
are **not this task's acceptance criteria**; use the Acceptance section
below. Source: [Phase 4 plan](../PLAN_phase_4.md).

## Read first

Read the plan's §§1–4 and this task's sections above; then:

- TASK_20 lifecycle callbacks, TASK_19 flush/controls.
- TASK_17 Context.Data views and TASK_18 process resources.

## Scope

- Register session before-save, after-save, and after-load actions.
  Stop acquisition, drain/commit queued evidence, join worker, close lock
  descriptors, detach synchronization/process handles and pending
  closures, and remove user-derived published context views before save.
- Abort save on failed commit/quiescence instead of silently dropping
  evidence. Restart the original service after save/failure as the
  runtime contract permits.
- After load create fresh synchronization/resources and reload canonical
  base/journal before any user-derived publication. Heap memory is never
  authoritative portable learning evidence.
- Audit serialization roots for leftover resource/job references and
  document initialized-learning use of checkpoint wrappers.

## Acceptance

1. Save a real heap after service initialization with queued learning;
   externally append/reset the journal; load the heap in another process.
   Counts, epoch, rankings, and resources reflect the journal, not stale
   heap views. Exercise both external append and reset cases.
2. Commit/quiescence failure aborts export; repeated save/load and
   continued original-process use do not duplicate workers or handles.
3. Abrupt exit and restart fixtures plus relevant runtime/HolyHammer
   tests pass with bounded process deadlines.

## Execution and handoff

- Use the Phase 0–3 interfaces at the plan's baseline
  `ff9c30e5196532918da5edd54745f6244dda3717`. Branch implementation
  work from `origin/develop`, incorporate required predecessors, and
  target `develop`. Do not change HolSmt or inference/serialization rules.
- Give new modules signatures and required build dependencies. Land
  meaningful tests with the implementation, through directory
  `selftest.sml` harnesses, not SML piped into `bin/hol`.
- Follow the change and milestone policy in plan §§12.0 and 12.3.
  Batch related edits, then run narrow harnesses for changed behavior
  with the correct heap band. Keep source/tests frozen during execution.
  Retain passing evidence for unchanged dependencies; repeat broad or
  expensive checks only when a change or failure invalidates it, or
  required coverage is missing. Check changed-file style/whitespace.
- Work within one 200k context: read the listed contracts and relevant
  source regions; keep bulky logs and resumable run state on disk.
  Implement only this scope. Record interfaces, commands, results, and
  outstanding blockers in a compact handoff; do not absorb later tasks.
- Update [PROGRESS.md](PROGRESS.md) when status changes. On landing,
  add exactly one completion-log line for this task with commit or
  evidence reference, then recompute dependency statuses and next task.

