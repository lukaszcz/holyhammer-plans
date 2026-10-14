# TASK_17 — Captured session views, hooks, and provisional promotion

Plan package: W7. Plan sections: §§8.1, 8.3, 9.4, 10.1.
Depends on: [TASK_15](TASK_15_assembled_cache.md),
[TASK_16](TASK_16_learning_config.md)
Unblocks: TASK_18, TASK_22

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

- TASK_01 snapshot APIs, TASK_08 inventory, TASK_15 view composition.
- `Context.Data`, theory/DB hooks, namespace capture, export ordering.

## Scope

- Introduce hhLearnSession signatures and captured-source state:
  context-relative view tokens in Context.Data; durable service identity
  separate from logical context. Capture namespace values/names on their
  foreground owner; workers never evaluate lookup strings.
- Scan already-loaded theories at initialization. Load/binding/symbol
  notifications only mark dirty or enqueue cheap requests; contended
  access coalesces rescan state. Hook failures become diagnostics and
  cannot abort theory export. Require rescan before declaring current.
- Give open-theory bindings provisional generations. After verified
  successful sealing/load, validate exact statements/dependencies and
  promote/recompute; ExportTheory notification alone is insufficient.
- Capture anonymous scopes over all relevant type/constant/premise
  revisions and closure. Sealed-only evidence can be durable inside a
  scratch theory; unresolved local symbols/premises stay provisional.
- Expose capture/transition functions independently of worker execution.
  Queue scheduling/publication is TASK_18.

## Acceptance

1. Load-before-initialization, updated/deleted/rebound names, aliases,
   namespace name collisions, and silent Context.restore recover the
   correct source token and inventory.
2. Successful promotion preserves identity relationships; failed export
   does not seal evidence and unresolved premises are never dropped.
3. Hook tests show no term walks or disk access, bounded coalescing,
   diagnostic-only errors, and mandatory post-missed-event rescan.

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

