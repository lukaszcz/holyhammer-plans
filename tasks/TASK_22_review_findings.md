# TASK_22 — Resolve review findings and integrate the replacement

**Current status:** completion, unblocking and measurements quoted below are
historical for their recorded source/runtime, not current-task acceptance.
Unavailable historical artifacts need not be recovered; qualify any new inputs
and evidence under the unchanged task and performance gates.

Milestone: M5. Depends on: TASK_21.

COMPLETE: all R1–R6 fixes reconciled with source003065/benchmark006, applicable
semantic/build/public lifecycle evidence, preservation/removal mappings and
verified retained archives. [Handoff](handoffs/TASK_22.md) and
[acceptance audit](evidence/TASK_22/reconciliation/REPORT.md).
[REFERENCE_REFRESH.md](REFERENCE_REFRESH.md) supersedes BOTH missing-original-
group prerequisites, not numerical or final certification gates. Historical
57/560 failures and missing26 loss records remain unchanged. TASK23 is next;
no final sample credit or certification is claimed.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, TASK_21 report, affected implementation handoffs,
TASK_04 contract and TASK_20 dependency/evidence map.

## Work

1. Validate every finding against actual contracts and source. Resolve every
   valid issue, including maintainability findings; reject invalid findings with
   an explicit reason. Do not defer valid findings as optional or historical.
2. Batch bounded accepted fixes with narrow regression cases. Preserve exact
   method behavior, state/durability policies and retired-platform removal.
   If a finding requires architectural redesign, make and document principled
   design choices, then complete the necessary implementation and review.
3. Run changed-contract and affected integration tests, reusing applicable
   earlier evidence. Explicitly identify runtime/input/test changes that
   invalidate engineering measurements or dependencies. Rerun only affected
   screens/build checks before claiming integration readiness.
4. Reconcile every accepted finding with evidence. Do not initiate repeated
   whole-implementation reviews for small corrections. An independent check of
   a genuinely unresolved risk must be narrowly justified and documented.
5. Reconcile TASK_18's refreshed-reference epoch with R1-R6, shared TASK_11
   repair and preservation/removal mappings. Require all new engineering and
   reference-validity decisions, public restore and applicable semantic/build
   evidence, not the historical 560-count or missing original receipt hashes.
   Verify complete archives under `.agent-files/` for evidence actually reused
   or newly produced. Missing historical artifacts do not block; qualify fresh
   current evidence where needed. `/tmp` may hold only disposable scratch. Audit the
   loss record and new source/reference provenance without rerunning a broad
   implementation review. Only a passing new return unblocks TASK_23.
6. If there were no valid fixes, make this task an evidence/disposition audit;
   do not manufacture code changes or reruns. Land a coherent final source
   series and draft user/API commands for certification.

## Acceptance

- Every valid finding is resolved and appropriately tested; each rejected
  finding has an explicit rationale. No valid finding is deferred.
- The integrated source has passing applicable semantic/dependency and
  engineering evidence, with preservation/removal mappings intact.
- The immutable performance ceiling was not raised in response to a failure;
  input/state populations and requested methods were not weakened to obtain
  a pass. The explicit evidence-policy amendment replaces historical reference
  recovery, not performance or final certification requirements. Report new
  engineering acceptance separately from the unchanged historical failure.

## Handoff

Provide finding dispositions, fixes and evidence-invalidation/reuse map in
`handoffs/TASK_22.md`. TASK_23 owns the final runtime/input freeze.
