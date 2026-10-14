# TASK_07 — Pure incremental updates and exact retractions

Plan package: W3. Plan sections: §§6.2–6.3, 12.1.
Depends on: [TASK_06](TASK_06_nb_materialization.md)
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

- TASK_06 training views/rebuild and TASK_05 witness semantics.
- `hhLearn` real-weight caches, score terms, and context cache keys.

## Scope

- Add pure `apply_delta` and `validate_model` operations with integer
  sufficient statistics, document reference counts, observation and
  eligible-witness membership, and reverse contribution indexes.
- Implement candidate/document/proof insertion and removal, source
  projection replacement, first/last eligible witness activation and
  retraction. Provenance-only updates change no statistics.
- Invalidate IDF-derived weights and negative-score terms on document
  changes; immutable generations never mix old weights with new counts.
- Expose generation/source/schema/policy identities for later context
  caching. Model updates remain independent of store/session code.

## Acceptance

1. Deterministic mixed insertion/retraction/update sequences equal full
   rebuild on final canonical records for counts, score parts, rankings,
   and ties, including document disappearance and eligibility changes.
2. Validation enforces nonnegative counts, present referenced documents,
   and S(c,f) <= T(c); audit-only changes leave counts unchanged.
3. A retained prior generation remains unchanged after later updates,
   and IDF-changing anonymous documents invalidate all derived weights.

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

