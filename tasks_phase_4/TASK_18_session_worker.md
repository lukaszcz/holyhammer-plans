# TASK_18 — Coalescing worker and immutable model publication

Plan package: W7. Plan sections: §§6.3, 8.1, 9.2, 9.4, 10.1.
Depends on: [TASK_17](TASK_17_session_capture.md)
Unblocks: TASK_19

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

- TASK_17 source tokens/promotion, TASK_07 model deltas.
- TASK_12/13 store service and TASK_15 caches.
- Synchronized/Multithreading locking semantics.

## Scope

- Implement one coalescing worker queue per service with bounded batch
  work/cancellation, default maximum 30-second pending commit interval,
  and separate queued, materialized, and committed state.
- Build feature/dependency projections and models from captures outside
  query/publication/filesystem locks; use explicit store handles.
  Persistence failure retains pending work and bounded retry diagnostics.
- Publish only complete immutable generations after checking captured
  token against current context, freshness/retirement, and reset epoch.
  Old jobs may contribute compatible historical evidence but cannot
  install an obsolete candidate set.
- Foreground access uses nonblocking publication access, a compatible
  retained generation or current base/live fallback with pending status.
  It never waits for training or journal locks. timed_access alone is
  not evidence of a bounded total critical section.
- Expose retained-generation handles for one invocation/all slices and
  worker flush/quiescence primitives for TASK_19/21.

## Acceptance

1. Bounded-barrier tests exercise concurrent save/change/restore, stale
   publication, lock contention, cancellation, and I/O retry without
   mixing generations or using incompatible views.
2. No feature walk, training, or disk operation holds a mutex required
   for ordinary query access; automatic batch timing is testable.
3. One invocation retains one generation, pending work survives failure,
   and diagnostics distinguish memory readiness from durable commit.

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

