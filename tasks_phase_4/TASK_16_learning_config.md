# TASK_16 — Separate immutable learning configuration

Plan package: W7. Plan sections: §§4, 9.3–9.4, 10.1.
Depends on: None (completed Phase 0–3 baseline).
Unblocks: TASK_17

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

- `src/holyhammer/hhConfig.{sig,sml}` and configuration selftests.
- Public option capture in `holyHammer` and evaluation configuration.

## Scope

- Add `learning_options` and `learning_snapshot` with independent
  validation for automatic learning, base directory override, commit
  interval, compaction thresholds, and derived-cache use.
- Default automatic learning on, pending commit interval 30 seconds,
  compaction >64 MiB AND >4 times live snapshot size. Keep state_dir
  location/override semantics; do not add these fields to every schedule.
- Document policy distinction: disabling automatic learning stops
  acquisition/writes while allowing compatible read-only use; explicit
  hh_learn remains available. Actual service enforcement is TASK_19.
- Make supplied evaluation read/write policy independent of interactive
  settings. Preserve prover/slice configuration and defaults.

## Acceptance

1. Defaults, overrides, malformed/range-invalid values, state paths,
   and immutable capture behavior have hermetic coverage.
2. Existing hh_options callers and schedule tests retain their contract;
   no ranking constants or slice table values change.
3. The new snapshot is usable without initializing any worker or
   opening the user journal.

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

