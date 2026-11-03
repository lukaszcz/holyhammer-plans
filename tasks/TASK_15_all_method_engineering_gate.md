# TASK_15 — Gate all lightweight methods before persistence

Milestone: M3 exit. Depends on: TASK_14.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, TASK_04 adopted contract and corpus/state definitions,
TASK_09–14 evidence/handoffs, relevant current source integration diffs.

## Work

1. Audit earlier method screens for applicability to the integrated runtime.
   Reuse source/input/timing-compatible observations; record exact invalidation
   reasons and collect only missing engineering coverage.
2. Cover every supported method with empty and representative nonempty delta
   on the full fixed profile. Each distinct arm needs at least three fresh
   observations and actual repeated warm calls, counting compatible earlier
   screens rather than rerunning them at this gate. kNN/MePo timings may cover
   both learning states if tests show that state is never read or initialized
   and the measured workload is identical. Do not divide four methods' cost
   by one kNN run or call cross-method warmed caches a cold observation.
3. Compare corresponding goal/premise workloads against matched kNN. Report
   natural-vs-matched populations, exact intended outputs, cold process/load/
   first-result and warm distributions, per-goal regressions, setup, batch,
   RSS, I/O and update/reset/growth costs.
4. Confirm method isolation, common-request reuse, useful learned changes,
   theorem freshness, and bounded incremental updates on realistic state.
   Report methodology/sample limitations; three samples do not certify p95.
5. Record a pass/block decision for each method/state and for M3 overall.
   If any fails, reopen its adapter/data task and block persistence; do not
   drop the method, replace it with kNN, soften the contract, or build a new
   cache/platform around the failed algorithm.

## Acceptance

- Integrated semantic coverage and engineering measurements support the
  adopted contract for every method in both normal states, with no missing
  boundary hidden by aggregate distributions.
- State-size limits and growth/update behavior are explicit; no observations
  are silently discarded for performance.
- Raw evidence, reusable identities, invalidation accounting, delta-size and
  update-memory data are sufficient for TASK_16's persistence choice.
- A failed method leaves this milestone incomplete and successors blocked.

## Handoff

Publish the per-method/state coverage and decision in `handoffs/TASK_15.md`.
No format selection or persistence work precedes an accepted M3 exit.
