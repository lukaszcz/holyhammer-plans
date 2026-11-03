# TASK_26 — Independently certify semantics and measured performance

Milestone: M5. Depends on: TASK_25. Independent evidence analyst.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, revised plan §§3, 7, adopted contract, TASK_23 manifest,
TASK_24/25 raw manifests and reports, final semantic/dependency evidence map.

## Work

1. Independently recompute sample counts, empirical median/p95 and relative
   ratios from raw observations using the frozen rules. Check declared shared
   arms rather than demanding duplicate trials. Check per-goal regressions,
   reference workload matching, both normal states, cold/warm boundaries,
   process/load setup accounting, RSS/I/O and update/restart costs.
2. Audit natural-develop versus matched-candidate labels/output comparisons,
   exact population/order/duplicates/aliases and dependency semantics. Expanded
   runtime reference timing cannot be labelled stock develop.
3. Verify reused observations truly match final inputs/runtime/conditions;
   inspect failures/missing runs, interruption records and cache labels. Do
   not substitute three engineering observations for final protocol counts.
   Certification checks empirical thresholds under the adopted finite-sample
   protocol; it does not prove a population p95 or hardware crash guarantee.
4. Map semantic/public-entry/oracle/restart/growth and retirement evidence to
   revised acceptance; account for independent preserved improvements. Confirm
   the old experiment epoch and historical evidence are not acceptance claims.
5. Publish a standalone reproducible certification report stating improvements,
   remaining overhead, sample limits and pass/fail per method/state/boundary.
   This is evidence analysis, not a second implementation-review round or a
   new production run. Request only concretely missing/invalidated evidence.

## Acceptance

- Independent computations and evidence audit support every required revised
  semantic, performance and integration requirement, with explicit raw links.
  Host visibility, optional metric availability and filesystem assumptions
  are disclosed limitations, not new host-receipt or privileged-test gates.
- All requested methods, empty/nonempty normal states and declared growth/
  restart behaviors are accounted for; retired platform is absent from product
  dependencies. Any unsupported claim or failure leaves this task blocked.
- Report distinguishes Task 31 acceptance from old TASK_32/33 experiment work
  and whole-phase/TASK_34 closure. No metric or threshold was changed to pass.

## Handoff

Provide `evidence/TASK_26/certification.md`, reproducible analysis commands and
`handoffs/TASK_26.md`. TASK_27 owns documented-user-workflow closure.
