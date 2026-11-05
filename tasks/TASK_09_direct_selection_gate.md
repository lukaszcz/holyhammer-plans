# TASK_09 — Accept the direct-selection milestone

**Current status:** accepted; see [handoff](handoffs/TASK_09.md).

Milestone: M2 exit. Depends on: TASK_08.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, adopted TASK_04 contract, TASK_07/08 semantics/evidence,
TASK_03 reference commands, and reusable build/prover evidence.

## Work

1. Audit semantic and integration evidence for the actual direct public path,
   including selected-binding validation and preserved scheduling/reconstruction.
   Run missing narrow tests and the required affected dependency sanity build
   if no applicable passing result exists; record the reason for each repeat.
2. Freeze the engineering comparison inputs and cost estimate. Run at least
   three fresh observations per relevant reference/replacement arm plus real
   repeated warm public calls on the full fixed kNN profile. Reuse exact
   compatible observations; separate natural and matched reference views.
3. Attribute cold process/load/first-result and warm latency, features/setup,
   batch cost, per-goal regressions, RSS and I/O. Work moved into loading stays
   in total cost. Screen against the adopted contract, not the old 10 seconds.
4. Exercise a small actual public prover/reconstruction workflow, distinct
   from prover-free timed selection. No full historical experiment restart.

## Acceptance

- The usable public direct kNN path has exact intended output semantics,
  tested freshness/context/namespace behavior, and preserved prover support.
- Engineering measurements support parity within the adopted budget at all
  required boundaries, with honest sample limitations and raw evidence.
- If integration/performance fails, publish attribution and block M3; reopen
  TASK_07/08 as appropriate rather than solving it by learning infrastructure.
- This is an M2 screen, not final p95 certification or all-method acceptance.

## Handoff

Publish `handoffs/TASK_09.md` with a clear pass/block decision and reusable
source/runtime/input identities. TASK_10/11 may start only after a pass.
