# TASK_31 — Run and certify the whole-stdlib readiness budget

Plan package: W11. Plan sections: §12.2.
Depends on: [TASK_30](TASK_30_validation_preflight.md)
Unblocks: TASK_34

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

- TASK_30 sealed profile/certificate and TASK_29 driver.
- Full §12.2 measurement and failure policy.

## Scope

- Consume TASK_30's verified seal, corpus and stores. Reuse its applicable
  correctness/build/kernel/platform/prover evidence; no new full-corpus
  preparation is required merely because measurement starts.
- Run 20 fresh processes for each of the four sealed conditions.
  Preserve every observation and report median, nearest-rank p95,
  peak RSS, bytes read/written, extraction counts and component timings.
- Require p95 <=10 seconds in conditions 1 and 2 and zero feature
  re-extraction of valid matching rows. Compare condition 3 with matching
  canonical evidence/counts/rankings; report conversion cost. Validate
  fallback correctness and cancellation separately.
- Report theory-load/process timing boundaries and actual OS page-cache
  state. Never call ticket-return or partial selector readiness complete.
- On budget failure profile extraction, conversion, sparse counts, MePo,
  and I/O. Make bounded contract-preserving fixes or create a separately
  scoped follow-up tied to this blocked gate; do not relax thresholds.
  If executable/artifacts change, validate affected integration paths,
  reseal and rerun affected measurements with the invalidation reason
  recorded. Do not combine observations from incompatible sealed inputs
  or repeat unrelated expensive checks. Isolate timed trials from bulk work.
- Store raw output on disk and emit a compact reproducible readiness
  report with digests. Large logs need not enter agent context.

## Acceptance

1. Both specified engineering-budget gates are measured and met on the
   sealed whole-stdlib profile, with all 80 observations available.
2. Cached/canonical/rebuilt conditions agree as required, base extraction
   counters are zero for valid rows, and fallback cancellation is tested.
3. Report supports independent recomputation and labels actual cache
   conditions. Failed/unmeasured budgets remain explicit blockers.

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

