# TASK_13 — Implement MeSh and real multi-method reuse

Milestone: M3. Depends on: TASK_11 and TASK_12.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, accepted selector APIs and engineering screens,
TASK_04 contract, relevant existing MeSh blending/equivalence fixtures.

## Work

1. Implement MeSh using its actual required completed method legs and metadata.
   Preserve intended merge/blend arithmetic, ordering/ties, aliases/unknown
   names and theorem-equivalence relation; do not substitute full-sequent
   equality where the intended behavior compares conclusions only.
2. Expose a general explicit multi-method request API that extracts common
   goal features once and reuses completed legs within that request. Keep
   method-specific features distinct where their schemas differ.
3. Build only requested methods. A standalone method is not charged or warmed
   by another selector, and kNN/MePo remain independent of learning setup.
   Avoid a persistent job/ticket/cache hierarchy for this local reuse.
4. Add independent blend fixtures, single-versus-batched output equality,
   request-order variations, dependency expansion, exceptions and context
   tests. Ensure failed leg handling is explicit, never partial readiness.
5. Screen standalone MeSh early on the full profile with empty/nonempty state
   against its corresponding kNN workload, three fresh observations per
   relevant arm plus warm repeats. Measure multi-method sharing separately.

## Acceptance

- Exact intended MeSh outputs pass independent and public-entry tests;
  single and multi-method results agree under matched semantics.
- Feature/leg reuse is demonstrated within real multi-method requests without
  constructing unrequested models or concealing standalone cold costs.
- Early per-state cold/warm engineering results support the frozen budget for
  MeSh; failed MeSh cannot be labelled accepted because its kNN leg is fast.
- No persistence/service platform is introduced.

## Handoff

Record request/leg contracts, reuse coverage and method-specific evidence in
`handoffs/TASK_13.md`. Shared validation/progress rules apply.
