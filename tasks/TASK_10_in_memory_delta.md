# TASK_10 — Implement the pure sparse learning delta

Current status: accepted in main commit `989274ce38`; see
[handoff](handoffs/TASK_10.md).

Milestone: M3. Depends on: TASK_09. May run separately from TASK_11.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, revised plan §4 learning core, TASK_02 learning policies,
TASK_04 frozen state/profile requirements, current `hhLearn` sparse semantics
and useful existing independent update tests (not its old service internals).

## Work

1. Define a small file/worker/scheduler-independent API taking verified proof
   observations and immutable compatible theorem/feature context, returning
   observable accepted/duplicate/rejected/reset/incompatible results.
2. Implement sparse updates only to affected feature/premise counts. Declare
   exact observation duplicate identity, eligibility, reset behavior and
   incompatible-theory policy from the reconciled specification. Do not use
   digest equality alone as exact identity if identities can collide.
3. Declare realistic representative state, maximum supported size/growth,
   resource-limit behavior and fixtures. No silent dropping of observations
   to meet time/memory budgets. Keep state generation outcome-independent.
4. Validate counts with a small independent recomputation oracle, including
   duplicate/reordered events, overlapping premises/features, empty/nonempty
   state, reset and incompatible changes. Show an observation changes the
   intended learned statistics without creating anonymous kNN neighbors or
   altering ordinary dependencies.
5. Measure update work and memory growth at representative and declared limit
   sizes before persistence. Record affected-only work and bounded failure.

## Acceptance

- API semantics and oracle-exact sparse counts pass `selftest.sml` cases;
  errors/limits leave a well-defined usable prior state.
- Realistic incremental updates are useful and bounded, without rebuilding
  unchanged library features/counts or depending on files/background services.
- State-size/growth limits and duplicate/reset/incompatibility outcomes are
  explicit. Ranking usefulness is further exercised by TASK_12/14.
- No persistence format, legacy import or public worker implementation added.

## Handoff

Record API/types, count semantics, generated-state identities and measured
bounds in `handoffs/TASK_10.md`. Coordinate shared files with TASK_11.
