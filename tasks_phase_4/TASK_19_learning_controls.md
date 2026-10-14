# TASK_19 — Asynchronous controls, reset fencing, and shutdown

Plan package: W7. Plan sections: §§9.4, 10.1, 12.1.
Depends on: [TASK_18](TASK_18_session_worker.md)
Unblocks: TASK_21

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

- TASK_16 learning snapshots, TASK_18 queue/flush, TASK_13 reset.
- `holyHammer.sig/.sml` public forwarding conventions.

## Scope

- Implement opaque learning_job and Queued/Running/Completed/Failed/
  Cancelled status with learn, unlearn, relearn, status, and explicit wait.
  Expose internal flush returning committed generation or typed failure.
- hh_learn captures current context and acquires human evidence without
  ATPs. hh_unlearn immediately retires user-derived views, fences new
  automatic work, and completes only after durable reset. hh_relearn
  applies reset then scans its captured context behind the barrier.
- Preserve base files and reject old-epoch work across processes.
  Enqueueing stays asynchronous; wait is intentionally blocking.
- Enforce automatic-learning off while allowing read-only compatible
  models and explicit learn. Add bounded graceful-exit flush and
  structured counts/jobs/generations/errors/cache diagnostics.
- Provide internal session controls; final public hammer wiring is
  TASK_23. Do not implement the Phase 7 hh_info UX.

## Acceptance

1. Status transitions distinguish queued receipt, model materialization,
   and committed command completion, including failure/cancellation.
2. Real subprocess tests show learned user-theory evidence surviving
   restart, shared reset rejecting old writers, and relearn scanning the
   originally captured context after the barrier.
3. Automatic off, explicit learn, graceful shutdown, interrupted flush,
   and failed reset leave truthful status and recoverable pending work.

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

