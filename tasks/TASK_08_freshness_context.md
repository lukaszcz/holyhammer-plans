# TASK_08 — Enforce local theorem/context freshness

Milestone: M2. Depends on: TASK_07.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, revised plan §4 selection core and §6 cases, TASK_07
candidate API; relevant HOL DB/theory/context interfaces and existing tests.
Historical freshness findings are diagnostic hints, not architecture mandates.

## Work

1. Define the small explicit reuse/invalidation rule for ancestor features,
   newly loaded/changed theories, current facts, and namespace/context changes.
   Audit actual binding/redefinition and Context.restore behavior. Ancestry
   names or notifications alone cannot prove freshness (including DB.bindl
   changes without a theory-hash change).
2. Refresh affected local data via actual HOL interfaces. Validate selected
   theorem bindings before prover handoff so stale names cannot select
   different theorem values. Handle unknown/unresolvable names explicitly.
3. Cover duplicate/aliased names, order/ties/dependencies, newly loaded
   theories, replacement bindings, redefinition, namespace changes, context
   save/restore and exceptions through real public-entry selftests.
4. Keep ordinary unchanged calls small. Do not rebuild a global identity,
   source-admission, catalog or allocation framework to establish local
   correctness. Use the simplest sound path and expose its cost to TASK_09.
5. If a small foundational interface change is unavoidable, document why
   existing HOL APIs cannot suffice; isolate it and run affected foundation
   tests with correct heaps, without changing inference/theorem serialization.

## Acceptance

- All declared freshness/context cases return current correct bindings and
  rankings or explicit safe failure, never silently stale selected theorems.
- Reuse is sound under a documented rule. Prefer targeted refresh, but a
  conservative refresh is acceptable where HOL exposes no reliable change
  signal; include its cost in TASK_09 rather than inventing a global tracker.
- Targeted public-entry and any affected foundation selftests pass; timings
  and dependency identities are handed to TASK_09.
- There is no ancestry-name-only freshness claim or retired-platform shortcut.

## Handoff

Document invalidation rules, actual interface behavior, commands and coverage
in `handoffs/TASK_08.md`. Shared landing rules apply.
