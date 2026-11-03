# TASK_06 — Preserve scheduling, reconstruction, and public support

Milestone: M2 groundwork. Depends on: TASK_05.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, revised plan §§4–5, TASK_05 handoff. Audit focused diffs
of `hhConfig`, `hhSlice`, `hhSchedule`, `hhCache`, `hhPreparation`,
`hhReconstruct`, and `holyHammer` support call sites as actually needed.

## Work

1. On the develop-based foundation, map and port independent scheduling,
   preparation, proof-checking, reconstruction/minimization, and public
   configuration improvements. Preserve supported prover scheduling behavior.
2. Separate public/prover support from mandatory learning-service capture.
   Do not import the old service merely to satisfy a mixed dependency. Keep
   the direct selection wiring for TASK_07 and evaluation migration for 20.
3. Keep ordinary library/inference and shared TacticToe behavior unchanged.
   Document any necessary compatibility shim; it cannot conceal selection
   work or reintroduce the old platform.
4. Run changed scheduling/configuration/reconstruction selftests, including
   exceptions/cancellation and a small checked/minimized-proof fixture where
   applicable. Reuse unchanged prover/translation evidence from TASK_05.

## Acceptance

- Component/commit mapping accounts for preserved independent behavior in
  this family; the buildable support closure excludes retired learning code.
- Changed support contracts and focused reconstruction/scheduling tests pass.
  Old public behavior not yet replaced is explicitly bounded, not claimed as
  accepted direct selection or as a complete public workflow.
- A compact integration seam supplies TASK_07 with prover options, scheduling
  and reconstruction without requiring persistent selection service setup.

## Handoff

Record public seams, preserved behaviors, evidence and pending direct wiring
in `handoffs/TASK_06.md`. Follow shared progress/landing rules.
