# TASK_10 — Validated base reader, merge, and captured live fallback

Plan package: W4. Plan sections: §§5.3, 7.2–7.3, 8.1–8.2, 12.1.
Depends on: [TASK_09](TASK_09_base_generation.md)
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

- TASK_09 generator/manifest and TASK_05 pure merge.
- TASK_01/03 captured inventory and feature witness APIs.

## Scope

- Complete base loading with revision/parent/schema/digest validation,
  exact applicable feature-variant selection, and explicit miss reasons.
- Merge compatible base and supplied delta records using TASK_05 rules.
  Missing/stale/malformed/incompatible theory data falls back to captured
  live extraction for that theory; count hits/misses/re-extractions.
- Never construct theorem values from records or import journal-mentioned
  theories. Return identities plus captured resolver mappings.
- Support read-only installations and copied output layouts. Interactive
  fallback never writes installation data. Integer-cache compatibility
  will be layered on by TASK_14/15.

## Acceptance

1. Valid matching rows require zero feature re-extraction and equal live
   features/dependencies; stale theory/parent or witness forces fallback.
2. Missing, corrupt, unsupported, and mixed-validity bases remain correct;
   incompatible delta records cannot hide valid base variants.
3. Read-only and relocated installations work, and an unimported theory
   in stored evidence adds no candidate or load side effect.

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

