# TASK_23 — Freeze final certification inputs, runtime, and cost

**Current status:** completion, unblocking and measurements quoted below are
historical for their recorded source/runtime, not current-task acceptance.
Unavailable historical artifacts need not be recovered; qualify any new inputs
and evidence under the unchanged task and performance gates.

Milestone: M5. Depends on: TASK_22.

UNBLOCKED by [TASK22 acceptance](handoffs/TASK_22.md): R1–R6 and the new
TASK_11/18 evidence, preservation/removal and retention are reconciled.
[REFERENCE_REFRESH.md](REFERENCE_REFRESH.md) removes the missing historical
reference receipts as a prerequisite, not the need for current passing gates.
This task still owns the final immutable freeze and earns no engineering sample
credit toward final certification.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, adopted TASK_04 protocol, TASK_15/18/20/22 evidence,
reference harness commands and verified fixed input manifests. If historical
inputs are absent, use predeclared, independently qualified fresh inputs that
meet the task’s representativeness and comparison rules.

## Work

1. Audit acceptance coverage, existing observations and exact source/runtime/
   dependency/goal/candidate/state identities. Reuse genuinely compatible
   observations; document reasons before repeating expensive work.
2. Freeze executable/kernel/runtime/build/heap identities, observable sandbox
   and cgroup limits, theory closure/current theory/namespace, feature schema,
   candidate names/order/duplicates, goal selection, premise counts and
   dependency expansion. Seal empty and declared representative nonempty
   learning inputs against the predeclared qualified corpus; historical
   experiment outcomes remain unchanged and are not fabricated or replaced.
3. Enumerate every comparison arm: all methods and both normal states, each
   cold and warm boundary, corresponding matched kNN workload, and natural
   develop view. Equivalent arms may share observations with an explicit
   workload/isolation justification, including learning-independent kNN/MePo
   states and identical reference workloads; do not rerun identical arms just
   for separate labels. Minimums remain twenty fresh observations per final
   arm and twenty actual warm observations per selected goal/method/state.
   Engineering samples count only when consumed runtime/input identities and
   relevant observable timing conditions match; otherwise retain them as
   engineering evidence, not final samples.
4. Write final sample counts, remaining counts and expected elapsed cost
   BEFORE running. Fix trial order/cache labels, restart behavior, failure/
   outlier/missing-run handling, empirical median/p95 calculation and report
   schema. Fresh-process cold does not imply cold host filesystem caches; no
   privileged flush or host-wide isolation proof is required. Do not alter
   TASK_04 thresholds based on measured replacement results.
5. Freeze targeted recovery/corruption/changed-state/update/restart cases,
   explicit timings and promised concurrency coverage. Ensure final driver
   does not invoke provers or prewarm one method with another. Prover workflow
   is a separate integration check.
6. Apply REFERENCE_REFRESH.md's provenance/loss handling: keep v1's final
   24-fresh/480-warm counts, eight first-goal guards and final reference
   validity controls. Plan a contemporaneous pinned natural-kNN cohort; do
   not require the lost historical groups or grant final sample credit to the
   differently scheduled 3/9-process engineering epoch. Preserve all retained
   inputs, plans, raw rows, fixtures and reproducibility archives under
   `.agent-files/`, including large artifacts. Audit necessary predecessor
   copies and readback/hash inventories before reuse; `/tmp` is scratch only.
7. Validate driver/manifest arithmetic and simple resume behavior with a
   small harness test; avoid a hidden full trial or new checkpoint service.
   Confirm consumed source/tests/runtime remain frozen and serialize all
   agent-controlled builds, bulk work and timed trials. Record observable
   interference and metric limits under the common contract.

## Acceptance

- One reproducible certification manifest gives exact identities, arm counts,
  fixed protocol, expected elapsed cost, reused evidence and planned coverage.
- Required correctness/integration evidence is present and applicable; missing
  coverage blocks runs rather than being discovered by expensive production.
- Protocol satisfies the adopted contract and supersedes, not satisfies, the
  historical artifact-specific 80-run matrix. Old TASK_32 remains untouched.

## Handoff

Publish the immutable manifest and `handoffs/TASK_23.md`; TASK_24/25 consume it
without changing measured code, inputs or numerical rules.
