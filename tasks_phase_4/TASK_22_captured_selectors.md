# TASK_22 — Explicit captured selector constructors and lazy MePo

Plan package: W8. Plan sections: §§6.1–6.3, 8.1, 10.2.
Depends on: [TASK_17](TASK_17_session_capture.md)
Unblocks: TASK_23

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

- `hhLearn`, `hhStature`, `hhMePo` constructors and caches.
- TASK_17 captured inventory/classification and TASK_07 model handles.
- Existing five-filter and dependency-expansion fixtures.

## Scope

- Add explicit-data constructors for hhLearn, hhStature, and hhMePo,
  eliminating worker-side DB fetches and live classification reads.
  Keep foreground compatibility wrappers.
- Build MePo lazily only for requested filters that need it. Preserve
  all feature families, scores, constants, kNN rows, human dependency
  expansion, and deterministic tie ordering.
- Key contexts with model generation, source view, feature schema,
  policy, and selection metadata, including proof-only changes.
- Keep supplied candidate inventory/order separate from persistent NB
  evidence and enforce the actual pool after every expansion.

## Acceptance

1. Captured constructors reproduce ordinary uncached reference rankings
   for all filters and remain stable under live context changes.
2. Instrumented constructors perform no worker DB fetch/namespace lookup;
   an unused MePo index is not built.
3. Proof-only generation changes invalidate appropriate contexts, while
   explicit candidate pools remain enforced after dependency expansion.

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

