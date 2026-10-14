# TASK_27 — Deterministic held-out suite and paired chronological runner

Plan package: W10. Plan sections: §§11.1–11.3, 12.1.
Depends on: [TASK_26](TASK_26_eval_training_views.md)
Unblocks: TASK_28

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

- TASK_26 view/journal APIs and TASK_08 inventory ordering.
- Existing one-shot mash/mesh E/Vampire evaluation cells.

## Scope

- Build/seal full theory/goal manifest. Topologically order actual
  dependencies with bytewise theory-name, theorem Dep number, then
  qualified-name ties.
- Select eight theories with >=32 eligible goals using lowest digest of
  phase4-heldout-v1 plus theory identity; use all if fewer qualify and
  report reduction. Select up to 128 measured goals per theory by goal
  identity digest, then process in chronology.
- Construct an independent episode per selected theory with only imported
  ancestor human observations initially. Hash complete update stream and
  measured subset; apply every unmeasured predecessor in position.
- Implement paired static-proof and incremental-human conditions with
  identical candidate/document arrival and self-priors. Static does not
  learn local proofs; incremental releases each measured proof only
  after both conditions query it and otherwise follows sealed source order.
- Run mash/mesh E/128 and Vampire/96 one-shot cells at 30 seconds,
  deterministic MePo/kNN ranking controls, and a bounded ordinary
  schedule sample. Restart orchestration belongs to TASK_28.

## Acceptance

1. Small hermetic episodes prove source ordering, outcome-independent
   selection, reduced-suite rules, ancestor-only initialization, and
   complete unmeasured predecessor updates.
2. Both conditions have identical candidates/documents/IDF arrival but
   the specified observation difference at every query.
3. Per-episode isolation holds even when a theory served as an ancestor
   or target elsewhere; no future/current proof reaches its own query.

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

