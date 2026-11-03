# TASK_19 — Remove the retired platform from product selection

Milestone: M4. Depends on: TASK_18.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, revised plan §4 retired components, TASK_05/06 preserved
component mappings, TASK_18 public closure; actual signatures, call graph,
Holmakefile/process/heap dependencies, and retirement candidates on this branch.

## Work

1. Audit actual reachability before deleting. Produce a compact disposition
   for whole-library canonical runtime, prepared selector/prediction/image
   banks, layered integer/model caches, source admission, snapshot/tail
   restoration, per-access allocation ledgers and learning-service workers.
   Some stopped-branch files may never have been ported: record that fact.
2. Delete retired product modules, public/config hooks, imports and build/heap
   dependencies; remove dead compatibility paths, not just their default use.
   Preserve the pure delta, minimal persistence and small live generic helpers.
3. Keep each retained helper justified by a named live consumer; retention
   cannot leave its surrounding platform reachable. Avoid blanket name-based
   deletion of mixed modules with prover or evaluation responsibilities.
4. Run public method-isolation/freshness/restart regression tests and inspect
   actual load/build closure. Preserve prover/translation/scheduling/checking/
   reconstruction support and useful independent evaluation APIs.
5. Leave only explicitly identified evaluation/tooling adaptation for TASK_20.
   Do not silently delete its independent improvements or preserved artifacts.

## Acceptance

- No retired platform is reachable through supported public selection,
  learning, restore/control, runtime/heap or product build dependencies.
- Disposition/call-graph evidence explains deletions, absent-on-new-branch
  components and every retained helper, with regression coverage for callers.
- Product closure builds and relevant public/restart tests pass; independent
  prover functionality remains intact.
- Extant historical source refs and useful fixed inputs/results are untouched;
  unavailable material is documented without claiming recovery.

## Handoff

Record retirement inventory, reachability checks and TASK_20 tooling seams in
`handoffs/TASK_19.md`. Shared landing/cleanup rules apply.
