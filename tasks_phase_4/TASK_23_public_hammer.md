# TASK_23 — Live hammer integration and unchanged TacticToe surface

Plan package: W8. Plan sections: §§10.1–10.2, 12.1, 12.3.
Depends on: [TASK_21](TASK_21_heap_session.md),
[TASK_22](TASK_22_captured_selectors.md)
Unblocks: TASK_24, TASK_29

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

- `src/holyhammer/holyHammer.{sig,sml}`, `hhSchedule`.
- TASK_19 controls, TASK_18 generation access, TASK_22 selectors.
- TacticToe callers of `main_hh_lemmas` and pinned smoke tooling.

## Scope

- Route hh_goal through captured session inventory/base projection before
  main_hh_result, replacing mandatory live create_thmdata extraction on
  that public path. Capture hammer and learning options once and retain
  one model for all slices.
- Preserve holyhammer/hh/hh_pb/main_hh/main_hh_lemmas call shapes.
  Explicit thmdata stays authoritative for candidate availability and
  ordering; compatible stored NB evidence adds no candidates.
- Expose learning controls/status/wait through the public module and
  use service freshness checks at live theorem use/export boundaries.
- Preserve TacticToe's hook type and return only currently resolvable
  names. Attribute its pre-call extraction separately in timing.
- Cached ATP success still undergoes reconstruction. Do not enqueue
  existing suggestion.lemmas as a minimized-proof observation.

## Acceptance

1. Public API and TacticToe hook fixtures compile/run unchanged; all
   ranking/export paths enforce captured pool and theorem freshness.
2. A valid matching base avoids theorem re-extraction on the real public
   hammer path; lazy selector and retained-generation tests pass.
3. HolyHammer hermetic tests and pinned-prover smoke pass, including
   cache replay reconstruction and async learning controls.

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

