# TASK_03 — Build the smallest reproducible reference harness

Milestone: M1. Depends on: accepted TASK_02 evidence; no human resume gate.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

- Index/common contract, revised plan §§2–3, predecessor handoffs.
- Pinned develop `holyHammer` call path; `mlThmData`, `mlNearestNeighbor`,
  relevant `mlFeature` dependencies and machine-learning `selftest.sml`.
- Existing fixed-corpus/goal manifests and useful old benchmark dispatch where
  available. If original input bytes are missing, predeclare and qualify fresh
  inputs under the [population amendment](POPULATION_AMENDMENT.md); do not claim the
  originals were recovered. The adopted amendment revision removes the old
  population-derived count floors but preserves all actual aliases, ordering
  and independent representativeness qualification. Old platform
  initialization must not become a reference dependency.

## Work

1. Pin the actual `origin/develop` SHA (the plan records `cccaa27d…`, not a
   promise that today's ref is identical). Use the available local reference;
   no network refresh is required. Audit relevant dependency source,
   kernel/runtime, build configuration, executable and observable limits.
2. Build a minimal selftest-based selection-only adapter over the fixed corpus
   and goals, preserving `create_thmdata` -> goal features -> `thmknn_wdep`.
   No prover invocation, model training, or replacement kernel is needed.
3. Export exact candidate names/order/duplicates, closure/current theory,
   namespace, feature schema, counts/limits, dependency expansion, and output
   rankings. Preserve aliases and setup costs.
4. Provide distinct natural-develop and matched-candidate arms. The latter
   must use source-identical scoring/dependency code with explicit inputs.
   For documented bindings unavailable in the candidate context, the proposed
   same-current-context reference rule in POPULATION_AMENDMENT.md applies
   after independent review. Label an expanded runtime honestly, never as
   stock develop timing. Include
   an adapter for replacement candidate inputs later without choosing them.
5. Capture process-to-result, theory-load and post-load first-result, actual
   warm public calls and batch times. Collect component times/RSS/I/O where
   available and label cache state honestly under the common contract.
   Account for preprocessing/data attachment during loading.
6. Smoke-test correctness and deterministic outputs through `selftest.sml`.
   Validate fixed manifests and simple restart behavior using a small fixture;
   no full-profile timing pass or new checkpoint subsystem is needed here.
   Preserve attempted/failed runs rather than retaining only successes.

## Acceptance

- Reproducible commands run both labelled reference views on a small fixture
  without invoking provers or the old service. Validate fixed-input manifests
  and dispatch here; TASK_04 owns full-profile reference observations. Any
  qualifying full-input runs already made here count toward TASK_04.
- Independent fixture expectations validate ties, order, duplicates/aliases,
  dependencies and output capture, not merely timing-driver self-consistency.
- Timing boundaries include setup/restore; machine/runtime/source and input
  identities and metric limitations are recorded. Harness inputs are frozen
  and restart works without changing the planned observations.
- This is harness acceptance only, not baseline performance certification or
  permission to choose storage formats.

## Handoff

Provide commands/manifests and `handoffs/TASK_03.md`; TASK_04 owns observations
and contract adoption. Follow the shared validation/landing rules.
