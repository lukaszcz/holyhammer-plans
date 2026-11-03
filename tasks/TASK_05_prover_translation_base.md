# TASK_05 — Establish the develop-based prover/translation foundation

Milestone: M2 groundwork. Depends on: TASK_04.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, revised plan §§4–5, preservation inventory and adopted
contract. Inspect relevant diffs of `hhProver`, `hhProblemGen`, translation,
encoding, lambda/monomorphization and export modules against pinned develop.

## Work

1. Create the replacement implementation branch from TASK_04's pinned
   `origin/develop`. Keep the stopped experimental branches untouched.
2. Inventory independent completed prover/encoding/translation improvements
   required by the current HolyHammer workflow. Record source commit/range
   and intended behavior per component; exclude learning-platform machinery.
3. Port this bounded component family using focused source/build edits or
   reviewed clean commits. Split mixed commits logically; no wholesale revert
   of the old branch and no importing its selection architecture.
4. Preserve established interfaces where practical. Expose the minimal
   support modules TASK_06/07 require. Keep later learning and evaluation
   integration out of this task.
5. Reuse valid source-identical tests; run affected prover/translation
   selftests and fixture output comparisons. Do not repeat whole experiments
   to prove unchanged translation/prover behavior.

## Acceptance

- A develop-based commit series preserves the identified independent
  prover/translation behavior with an explicit preserved/not-needed/deferred
  mapping. Nothing is silently dropped because its original commit was mixed.
- The ported production closure builds and changed contracts pass affected
  `selftest.sml` checks; dependency/runtime identities support evidence reuse.
- No retired learning service, artifacts, or selector replacement has been
  introduced to make this foundation build.

## Handoff

Record component/commit mapping, tested commands, and the interfaces needed
by TASK_06 in `handoffs/TASK_05.md`. Shared landing rules apply. This task
covers only prover/translation support, not all independent improvements.
