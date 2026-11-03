# TASK_14 — Connect verified proof observations to lightweight learning

Milestone: M3. Depends on: TASK_13.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, TASK_02 learning scope/policies, TASK_10 API,
TASK_13 public selection API; existing human-proof and checked-proof consumer
hooks and reconstruction/minimization verification boundaries.

## Work

1. Adapt existing verified observation producers/consumers to the pure delta
   API. Keep proof-production scheduling separate from counts and learning
   files. Do not resurrect a learning service/worker to deliver observations.
2. Accept only observations with the required checked proof/witness and
   compatible resolvable premises; define observable duplicate/rejection
   outcomes. Preserve independent checked/minimized-proof integration without
   adding live proof production outside the reconciled plan's scope.
3. Wire in-memory update/reset controls according to TASK_02's policies.
   Distinguish accepted updates from durable saves (not implemented yet).
4. Test actual supported proof-observation entry points, not just constructed
   count records: accepted verified proof, invalid/unverified input,
   duplicate delivery, exceptions, reset, changed/incompatible theory and
   namespace/context restoration. Apply concurrency tests only to boundaries
   actually declared concurrent.
5. Demonstrate end-to-end changed learned ranking and unchanged ordinary kNN
   neighbors/dependencies. Measure bounded update and next-ranking costs at
   representative and declared maximum-growth sizes.

## Acceptance

- Verified observations affect the intended learned selector through the
  pure API; rejected/duplicate events have explicit tested effects.
- No unchecked proof can create learned counts; reset/context incompatibility
  follows the declared policy without stale theorem handoff.
- Updates do not retrain unchanged library data or change ordinary kNN
  semantics. Public tests and realistic update timing evidence pass.
- No durable-success claim, new proof-production engine, worker orchestration,
  or persistence implementation is bundled into this task.

## Handoff

Document producers, trust boundaries, accepted/update result semantics and
runtime evidence in `handoffs/TASK_14.md`. Follow shared landing rules.
