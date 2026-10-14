# TASK_20 — Portable heap lifecycle registration and wrappers

Plan package: W7. Plan sections: §§4, 9.4, 12.1–12.3.
Depends on: None (completed Phase 0–3 baseline).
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

- `src/portableML/{Portable.sig,Portable.sml}` and implementation files.
- `src/portableML/poly/MLSYSPortable.sml`.
- `tools-poly/hol.ML`: create_heap and supported loadState path.
- Maintained HolyHammer checkpoint drivers, including generated calls.

## Scope

- Add a small generic runtime registration boundary for before-save,
  after-save, and after-load callbacks; portable code must not depend on
  HolyHammer.
- Wrap supported create_heap and Portable.save_heap exports, and run
  after-load actions after the supported loadState path restores state.
  Define failure unwinding and callback ordering, avoiding double calls
  through nested wrappers.
- Route maintained HolyHammer drivers that generate/directly invoke
  saveChild through the boundary. Audit current callers and record the
  required contract for other direct checkpoint users.
- Keep registration functions as code; provide a lifecycle capable of
  quiescing resources, aborting unsafe save, and restarting the original
  process. Actual service teardown/reload is TASK_21.

## Acceptance

1. Runtime harnesses show callback ordering for successful save/load,
   pre-save failure abort, save failure unwind, and original-process
   restart without an installed learning service.
2. An actual heap round trip executes the after-load boundary in a fresh
   process; maintained checkpoint paths use the wrapper.
3. Portable/library build and relevant runtime implementation checks pass;
   unsupported runtime behavior is explicit, never a silent unsafe save.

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

