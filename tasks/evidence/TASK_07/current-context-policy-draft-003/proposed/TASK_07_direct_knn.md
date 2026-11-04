# TASK_07 — Wire a compact direct public kNN path

Milestone: M2. Depends on: TASK_06.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, revised plan §4 selection core, TASK_04 contract and
TASK_06 seams; `holyHammer`, legacy `mlThmData`/`mlNearestNeighbor` interfaces,
and the reference harness's exact population/output fixtures.

## Work

1. Use existing theorem-data/features and kNN representations for a compact
   immutable candidate/dependency view. Start with the natural existing path;
   add only measured necessary integration data. Reuse unchanged ancestor
   feature data and include actual current-theory/namespace facts.
2. At the public entry point, choose requested work before learning setup.
   A direct kNN call must neither construct NB data, restore learning state,
   start workers, nor capture the retired learning service.
3. Wire the selected theorem names/results into the preserved public prover
   path with existing scoring, input-sensitive heap ties, ordering and
   dependency expansion (TASK_03 audited the actual non-lexical tie behavior).
   Preserve explicit-thmdata APIs and requested premise-count semantics.
4. Extend the TASK_03 adapter to export replacement candidates exactly.
   Compare natural and matched semantics without hiding aliases/duplicates.
   If cross-revision bindings are unavailable in the candidate context, the
   proposed current-context reference rule in POPULATION_AMENDMENT.md applies
   after independent review; preserve full current rows and natural exports.
5. Add public-entry selftests proving exact kNN results and absence of learning
   setup. Keep advanced invalidation/context cases in TASK_08, but do not
   deliberately cache unvalidated data in the interim.

## Acceptance

- The real ordinary public call uses direct kNN, not a ticket, background
  preparation, partial ranking, or fallback from another requested method.
- Matched fixtures agree exactly on scoring/ties/dependencies/output; natural
  population differences, if any, are explicitly justified and compared under
  matched semantics. Public/prover integration works on a small fixture.
- No mandatory learning initialization remains on this path. The candidate
  view uses local HOL data rather than a new catalog/image/identity platform.
- Relevant selftests pass; complete freshness and the M2 performance gate
  remain TASK_08/09 acceptance, not implied here.

## Handoff

Record candidate/API semantics and reference comparisons in
`handoffs/TASK_07.md`, following shared rules. Do not grow other selectors yet.
