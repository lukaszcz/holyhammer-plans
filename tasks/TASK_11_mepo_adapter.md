# TASK_11 — Implement the lightweight MePo adapter

**Current status:** completion, unblocking and measurements quoted below are
historical for their recorded source/runtime, not current-task acceptance.
Unavailable historical artifacts need not be recovered; qualify any new inputs
and evidence under the unchanged task and performance gates.

Milestone: M3. Depends on: TASK_09. May run separately from TASK_10.

COMPLETE: shared allocation repair reaccepted with TASK18 source `003065a55`.
Under [REFERENCE_REFRESH.md](REFERENCE_REFRESH.md), benchmark006 passes all
512 latency and66 reference-validity checks, including every MePo/MeSh E/R/G/M
arm. Exact semantics, ordinary learning isolation and typed-allocation tests
pass; no duplicate benchmark, method substitution or historical reconstruction.
See [shared acceptance](evidence/TASK_18/reference-refresh-004/ACCEPTANCE.md)
and [handoff](handoffs/TASK_11.md). This is engineering, not final certification.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, TASK_04 contract/profile, TASK_07/08 candidate/freshness
interfaces; `hhMePo`, relevant `hhStature` metadata and independent fixtures.

## Work

1. Adapt MePo to the compact candidate view with only the typed features,
   multiplicity/frequency and stature/metadata it actually requires. Preserve
   intended iteration, thresholds, ties, ordering and special-fact semantics.
2. Choose the requested MePo path before learning setup. It must not create an
   NB model, restore counts, start workers, or manufacture learned neighbors.
3. Reuse local correctness/invalidation rules and current HOL metadata; do not
   smuggle in old prepared metadata/source provenance machinery.
4. Add independent scoring/iteration fixtures and actual public-entry tests:
   aliases, duplicates, ties, dependencies where applicable, context changes,
   empty and present-but-irrelevant learning state.
5. For the original implementation, run an early full fixed-profile engineering
   screen against the
   corresponding kNN workload (three fresh observations per relevant arm and
   actual warm repeats), reusing compatible reference observations. Isolate
   agent-controlled work under the common contract. Attribute MePo-specific
   setup; do not wait for MeSh or persistence to discover a budget failure.
6. For current shared repair reacceptance, consume TASK_18's NEW fixed-profile
   fresh-reference comparison and typed-allocation regression coverage under
   REFERENCE_REFRESH.md. Preserve intended scoring, feature IDs, ordering and
   ordinary method isolation. Retain all required current receipts, qualified
   fixed inputs and
   source/runtime archives under `.agent-files/`, not `/tmp`; verify necessary
   predecessor evidence before reuse. Historical 560-comparison acceptance is
   not required and must not be fabricated or relabelled as a new pass.

## Acceptance

- Requested MePo performs complete intended MePo work and preserves declared
  ranking semantics with tested freshness and method isolation.
- Early cold/warm engineering evidence supports the adopted contract for
  MePo; failure blocks dependent MeSh work pending a corrected adapter, not a
  silent kNN substitution. This is not final certification.
- No learning facility is initialized for ordinary MePo, even when a learned
  state exists for other methods. Use in-memory state or an inert file fixture
  here; TASK_18 checks the real persisted-state case. Do not implement storage
  early merely to satisfy this test.

## Handoff

Record API/metadata needs, oracle outputs and screen evidence in
`handoffs/TASK_11.md`. Integrate shared API edits serially with TASK_10/12.
