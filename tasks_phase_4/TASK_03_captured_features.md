# TASK_03 — Captured feature extraction and complete witnesses

Plan package: W1. Plan sections: §§5.1, 7.3, 8.2, 12.1.
Depends on: [TASK_01](TASK_01_snapshot_readers.md),
[TASK_02](TASK_02_binder_opener.md)
Unblocks: TASK_04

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

- TASK_01/02 APIs and tests.
- `src/AI/machine_learning/mlFeature.{sig,sml}`, `mlThmData`.
- `src/AI/aiLib.sml` hashing and relevant term-walker APIs.

## Scope

- Factor the existing feature algorithm over a binder opener, including
  indirect opening in term walks, `zeroed_term`, and quantifier
  decomposition. Preserve traversal, features, deduplication, spelling,
  and cutoff; ordinary APIs retain their current opener.
- Add uncached captured-context extraction using TASK_01/02. Background
  extraction must not use mutable global feature caches or live DB reads.
- Capture fresh-name membership queries and both true/false answers.
  Validate every queried answer for reuse; unrelated symbol additions
  do not invalidate a variant. Failed/interrupted extraction publishes
  no partial witness.
- Supply versioned binder-preserving input fingerprints with deterministic
  typed atoms and explicit kernel/raw-format tags. Keep these distinct
  from alpha-normalized structural identities; TASK_04/05 own durable
  record wrappers.

## Acceptance

1. Exact canonical string features equal uncached `sfea_of_goal` while
   the captured context is current, including binder clashes, nested
   binders/closures, types, and cutoff fixtures.
2. Changed queried answers invalidate in both directions; unqueried
   constants do not. Concurrent context mutation cannot alter a result.
3. Alpha-equivalent differently spelled inputs remain distinguishable as
   variants. Both kernels and affected AI/HolyHammer harnesses pass.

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

