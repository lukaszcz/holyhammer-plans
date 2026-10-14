# TASK_13 — Durable reset epochs, compaction, and migration

Plan package: W5. Plan sections: §§5.3, 9.3–9.4, 12.1.
Depends on: [TASK_12](TASK_12_journal_commit.md)
Unblocks: TASK_14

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

- TASK_12 writer protocol and store generation types.
- TASK_05 retained-history/merge invariants and TASK_11 schema handling.

## Scope

- Implement ordered durable reset that increments epoch, clears only
  user evidence, preserves store identity, and rejects old-epoch jobs
  from every writer. Session-local fencing comes in TASK_19.
- Build compaction snapshots outside the lock; under lock validate the
  source generation and merge the suffix or retry. Sync a same-directory
  temporary file, rename atomically, and sync the directory where
  supported. Never rename/unlink state.lock.
- Preserve historical incompatible revisions/proofs through ordinary
  compaction and monotonically advancing generations. Default trigger is
  >64 MiB AND >4 times canonical snapshot size; allow supplied thresholds.
- Implement explicit supported older-schema migration through a new file
  with preserved recovery artifacts. Define the supported version table;
  unknown/newer schemas remain untouched, never guessed.

## Acceptance

1. Real append/compaction and reset/old-writer races preserve the exact
   acknowledged state; old readers retain a coherent snapshot and reopen
   for later generations.
2. Failpoints around sync/rename plus abrupt exits cover maintenance
   recovery. Failed maintenance never clears pending work.
3. Historical evidence survives compaction; reset keeps generated base
   files; migration is lossless for supported inputs and leaves unknown
   schemas byte-for-byte unchanged.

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

