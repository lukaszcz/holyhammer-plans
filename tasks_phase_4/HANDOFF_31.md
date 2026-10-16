# TASK_31 — Incomplete readiness gate

Status: blocked on the unmet engineering budget. No completion-log entry
or Task 31 landing is claimed. Task 32 depends on completed Task 30 and
can proceed independently while benchmark runner details are pending.

## Required acceptance remains unchanged

The sealed whole-stdlib profile requires 20 fresh processes in each of
four conditions, all 80 raw observations, and nearest-rank p95 <=10s in
the base-empty and cached-delta conditions. Matching canonical/rebuilt
counts and rankings, zero re-extraction of valid rows, fallback,
cancellation and independently recomputable reporting remain required.
Final observations completed: **0/80**. No p95 gate is certified.

## Retained implementation and evidence

Main remains at completed Task 30, `5652a314a`. The Task 31 implementation
is isolated at `/tmp/holyhammer-task31-implementation-20261015`.
Its current private commit is `1d17832087170b62a4ab7d3a2a420796c7c7a8fd`.
The source tree is exactly the reviewed R31 tree
`7b26909d9a08da53670ced5e13ffb3868e2b42c3`, from `de2dcc8f773a`.
The rebuilt native SHA256 is
`afc26b3a2f06f55b960f16eccb82b895b2f6d0391c9099dc6273aa4a9f026206`.

The retained changes stream exact canonical comparisons and digests,
reuse validated indexes and immutable inputs, and reuse completed
MePo/MaSh legs within contiguous requests for the same exact goal and
bound. Every request retains freshness checks and feature extraction.
Generic callback behavior, exact comparisons and original output order
remain covered by the narrow fixtures.

Evidence root: `/tmp/holyhammer-task31-readiness-20261015`.

- `evidence/grouped-goal-validation.json`: affected AI/build, selector,
  observer and four-condition native checks passed. Reuse unchanged
  kernel, platform, prover, model, stream and codec evidence as recorded.
- `grouped-goal-review-20261016.md`: distinct implementation review,
  no actionable findings.
- `compact-readiness-consumer-31/qualification.json`: one traced
  full-size diagnostic, readiness **32.822976s**, all eleven parity
  fields matched, 280 base hits, zero misses/re-extractions, 32 rankings
  and 28,281 pool entries. All owners joined; diagnostics valid.
- `evidence/catalog-validation-pipeline-revert-receipt.json` and
  `catalog-validation-pipeline-revert-review-20261016.md`: exact source
  rollback and minimal export rebuild verified. Prior semantic evidence
  was retained; no redundant tests or corpus trial followed the revert.

## Rejected pipeline attempt

Commit `3e2e2f0fef5e` overlapped strict catalog decoding with live row
validation using a bounded pool. Its affected checks passed and distinct
review found no correctness issue, but the single full-size diagnostic
took **39.797213s**. Its catalog/validation chain took **15.374732s**,
versus **13.383955s** in R31. Unchanged ranking and source stages also
took longer; these shared-host observations do not isolate the cause.
There was no demonstrated performance benefit to justify the complexity,
so commit `1d1783208717` reverted it completely. Preserve its raw output
and reviews under `compact-readiness-consumer-32` and the evidence root.
Do not revive or rerun it without new evidence.

## Measurement policy and next action

Both diagnostics reused the same 570 sealed producer inputs and Task 30
preparation. They used TRACE=1, both CPU profilers off, RTS diagnostics
off, GC8, minheap8192/maxheap24576, and 300s/+10s limits. They are not
clean final observations or p95 evidence. Actual OS page cache was
unknown, with no eviction or isolation claim. The latest effective
memory limit was 32 GiB; the requested 50 GB/12-core runner has not been
identified. A different runner also needs actual measurement to prove
the budget; no speedup is assumed.

The user has been asked for Linux SSH/CI connection details. No build,
benchmark or other external command remains running. Continue the
independent Task 32 work from Task 30's seal. Resume Task 31 when there
is a concrete substantial improvement or another accessible runner;
retain all unmet criteria and do not mark the phase complete.

During implementation, batch edits and run only affected harnesses.
Retain passing evidence for unchanged components. Use completion
notifications; avoid periodic process/log observation and speculative
small optimization/full-corpus rerun cycles. Timed readiness trials must
remain separate from bulk experiments. Keep referenced inputs, runtime
dependencies and evidence; remove owned temporary files when unneeded.
