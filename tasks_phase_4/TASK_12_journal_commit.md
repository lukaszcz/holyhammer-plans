# TASK_12 — Interprocess locking, synchronized commits, and repair

Plan package: W5. Plan sections: §§9.1–9.3, 12.1, 12.3.
Depends on: [TASK_11](TASK_11_journal_replay.md)
Unblocks: TASK_13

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

- TASK_11 replay/error types; TASK_09 base lock adapter if available.
- POSIX setlk/fsync/partial-write APIs and repository subprocess fixtures.

## Scope

- Implement one writer service per canonical state-directory identity,
  owning a stable `state.lock` descriptor, local mutex, and POSIX
  advisory lock. Reuse/factor the base adapter without coupling manifests
  to journals; never silently write unlocked.
- Prepare operations outside locks; cancellably acquire with backoff,
  reopen/replay the latest tail, incorporate other writers, validate epoch,
  deduplicate exact operations, write full frames with partial-write
  handling, fsync, then acknowledge committed generation.
- Under lock preserve an uncommitted tail in learning-recovery and repair
  to the valid prefix before append. Preserve corrupt journals and stop
  writes; leave newer schemas untouched and unavailable for persistence.
- Retain pending work and typed errors after I/O failure, with bounded
  retry. Model construction and publication remain outside filesystem
  locks; this task supplies store APIs, not the session queue.

## Acceptance

1. Real concurrent processes and duplicate retries lose no acknowledged
   commit, including different path spellings of the same state root.
2. Inject short writes/sync failures plus real abrupt exits: only
   synchronized complete commits are acknowledged; recovery is correct.
3. Cancellation, corruption preservation, tail repair, and unavailable
   locking are covered with bounded barriers/deadlines, not sleep races.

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

