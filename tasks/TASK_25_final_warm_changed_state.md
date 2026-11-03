# TASK_25 — Run final warm and targeted changed-state comparisons

Milestone: M5 certification, warm/integration stage. Depends on: TASK_24.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, TASK_23 frozen schedule, TASK_24 conditions/results,
applicable TASK_14/17/18 integration evidence and TASK_04 contract.

## Work

1. Confirm unchanged final identities and run the remaining isolated warm
   schedule serially after cold work. Cover at least twenty actual repeated
   public calls per selected goal/method/state with corresponding kNN workload,
   counting equivalent-arm sharing fixed in TASK_23. Reuse applicable final
   observations; do not derive warm latency by dividing batch totals or hide
   setup in an unreported warmup.
2. Record per-goal and aggregate empirical median/p95, component/batch latency,
   outputs, available RSS/I/O and declared cache state. Disclose unavailable
   optional metrics under the common contract. Measure multi-method reuse
   separately; four methods' total is not comparable to one kNN workload.
3. Audit/reuse targeted recovery and changed-state evidence; run only missing
   or invalidated final-runtime cases. Cover new/changed theories, namespaces,
   Context.restore, duplicates/aliases, update/reset, compatible restart,
   malformed/incompatible/corrupt state, read-only behavior, interruption and
   exceptions, plus concurrency only where explicitly supported.
4. Include explicit update/save/restore/reset and changed-state timings at
   representative and declared supported growth sizes. Recovery is separately
   labelled, not silently treated as ordinary normal startup.
5. Preserve raw failures and frozen protocol. Source/runtime corrections
   require affected validation and a new preflight identity; do not mix epochs.

## Acceptance

- All required goal/method/state warm counts and outputs are complete and
  meet adopted median/p95 and specified per-goal regression requirements.
- Targeted correctness/failure/restart/growth cases pass with explicit timing
  and reusable evidence, without silent lost observations or stale bindings.
- Missing/failing arms or cases block certification honestly; no substitutions,
  hidden learning setup or discarded observations are used to claim parity.

## Handoff

Publish compact coverage/counts/decisions and immutable raw-output locations
in `handoffs/TASK_25.md` for independent numerical certification.
