# TASK_21 — Independently review the coherent replacement

Milestone: M5. Depends on: TASK_20. Independent reviewer; no source edits.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, revised plan, adopted contract/policies, TASK_20
implementation/evidence map. Inspect signatures, focused source and tests for
changed integration paths, not all historical experiment logs.

## Work

1. Review one frozen coherent implementation independently of its author.
   Check requested-method dispatch before learning setup, candidate/tie/
   dependency semantics, local binding/context freshness, and multi-method
   reuse without hidden method warming or substitution.
2. Review sparse observation trust/duplicate/reset/incompatibility semantics,
   declared growth bounds, one small persistence boundary, integrity/atomicity
   and honest memory-update versus durable-save outcomes. Check only promised
   concurrency and failure guarantees, not inherited platform requirements.
3. Audit actual public/build/runtime reachability and preserved independent
   prover/translation/scheduling/reconstruction/evaluation improvements.
   Inspect orphaned config/control/tooling paths as well as default use.
4. Assess independent oracle/public-test coverage and engineering evidence
   applicability. Confirm benchmark fairness, setup boundaries and unchanged
   fixed corpus/goals. Flag missing coverage without rerunning expensive work
   simply to reconfirm identical output.
5. Produce one actionable report with severity, exact locations, reasoning,
   reproducible case where possible, and required validation per finding.
   Separate architectural blockers from bounded fixes and other findings.

## Acceptance

- An independently authored report covers the coherent implementation and
  semantic/performance/integration risks, with evidence-backed findings or an
  explicit no-findings result and review limits.
- The review itself does not require a production experiment. Every valid
  finding is fixed and fixes receive independent review; invalid findings
  are rejected with reasons. Review completion does not certify final
  performance.

## Handoff

Deliver `evidence/TASK_21/review.md` and `handoffs/TASK_21.md`. TASK_22 validates
and batches findings; follow shared progress rules.
