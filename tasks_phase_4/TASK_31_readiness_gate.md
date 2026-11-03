# TASK_31 — Lightweight learning with baseline-level selection performance

**Current artifact scope:** the user waived recovery of unavailable historical
artifacts as a prerequisite for local Task31. Current inputs and evidence still
need qualification against the unchanged product and performance gates.

**Owner decision, 2026-10-21:** replace the existing learning platform.
[PLAN_31_revised.md](../PLAN_31_revised.md) governs the replacement's scope,
ordered milestones and performance-first acceptance strategy. Every method
must be competitive with matched `develop` kNN, with empty and nonempty
learning state. Local execution is autonomous under the common contract;
no replacement is claimed complete. Old experiments remain paused.

The artifact-specific scope and acceptance protocol below are historical and
superseded where they conflict with the revised plan. Retain them as a record
of the stopped experiment, not obligations to rebuild the removed platform.
TASK_04 subsequently froze the numerical performance gate and measurement
matrix; qualify its evidence for the consumed runtime as the revised plan
requires before applicable implementation or acceptance runs.

## Active replacement obligations and gates

Use the [local TASK_01–27 index](../tasks/TASK_INDEX.md) for the ordered
replacement work and [TASK_02 decisions](../tasks/evidence/TASK_02/DECISIONS.md)
for the supersession map and adopted agent-made L1/D1–D5 policies. Local
TASK_03–27 proceed on accepted predecessor evidence; no owner approval or A1
resume receipt is required. The sandbox-scoped common contract retires host
ownership/worker-stop gates and pre-existing worker cleanup duties. TASK_04
previously froze contract v1 at <=1.10x matched kNN median/p95; its evidence
must be requalified for current source without changing that contract.

Active acceptance for this historical task number is replacement completion:

1. Correct ordinary public and learned selection for **kNN, MePo, NB/MaSh,
   MeSh**, preserving existing scoring, candidates/order/aliases, theorem/
   context freshness, dependency expansion and independent prover improvements.
2. Verified sparse learning with exact distinct-proof duplicate handling,
   explicit realistic/maximum state-growth limits and no silent evidence loss.
   In-memory acceptance, durable save, saving triggers, supported concurrency,
   reset and incompatible-theory behavior match TASK_02's agent-made decisions:
   explicit acquisition/save, single-writer caller serialization, volatile
   reset until save and incompatible evidence retained inactive.
3. Every method passes the TASK_04-adopted matched-develop contract on cold
   and actual warm boundaries with empty and representative nonempty state,
   including setup/restore/load work, RSS/I/O and update/restart accounting.
4. M3 succeeds before TASK_16 chooses a measured minimal persistence strategy;
   save/load/reset/failure/restart and the final documented user workflow pass.
   The retired platform is absent from the product dependency path.
5. Independently checkable semantic, performance and integration evidence,
   reuse/invalidation accounting and local TASK_26/27 acceptance are complete.
   No old artifact result or partial diagnostic counts as replacement evidence.

Retired constraints: canonical catalogs, prepared banks/images, metadata-only
attachment, zero-audit/rebuild counters, indexed snapshot plus tail, allocation
ledgers, workers and heap lifecycle machinery, automatic legacy restoration,
and the four-condition/80-run/<=10-second gate. TASK_02 explicitly replaces
historical automatic durability, multiwriter and durable-reset guarantees;
these are decisions, not missing approvals. Formats wait for TASK_16 and M3.

Old TASK_30's corpus/goals and applicable evidence remain reusable, not a
requirement to recreate old stores/artifacts. Old TASK_32 stays paused at its
exact epoch; a new-learner experiment needs separate authorization and a new
epoch. Old TASK_34 still depends on accepted Task 31 **and** Task 33 and audits
the product/documentation/whole-phase evidence. Local completion is not whole-
phase closure. No old TASK_31 completion or 80-run pass is claimed.

## Historical prepared-selector task specification

**All text below, including its Scope, Acceptance and Execution sections, is
historical and superseded as a replacement specification.** Preserve historical
acceptance/evidence unchanged; do not execute its old commands or rebuild its
retired architecture. The active obligations above replace, not supplement,
its artifact-specific criteria.

Plan packages: W4, W6–W9, W11 (redesign integration).
Plan sections: §§6.3, 7.2–7.5, 9.3, 10.2, 12.0–12.3.
Depends on: [TASK_30](TASK_30_validation_preflight.md)
Unblocks: TASK_34

Owner redesign, 2026-10-19: this task now includes the remaining artifact,
attachment, snapshot and public-query implementation, not only measurement
or local decoder tuning. Completed predecessors retain their historical
evidence; their completion does not satisfy this new normal-path contract.

## Context

Phase 4 makes HolyHammer learning reusable across sessions: generated
per-theory base evidence plus a revision-compatible user journal feed
immutable models and disposable integer/model caches. The whole plan
adds incremental human-proof learning, asynchronous learn/reset/relearn
controls, a checked minimized-proof consumer for Phase 5, and isolated
chronological evaluation with measured whole-stdlib readiness.
Every distinct eligible proof counts once; canonical strings and exact
identities preserve evidence across cache changes. Live hammer-proof
production remains Phase 5 work, and selector constants stay unchanged.

All work in this task must advance those goals. The ultimate plan goals
are **not this task's acceptance criteria**; use the Acceptance section
below. Source: [Phase 4 plan](../PLAN_phase_4.md).

## Read first

Read the plan's §§1–4 and this task's sections above; then:

- TASK_09/10 generation/loading, TASK_14/15 contributions/composition,
  TASK_13/21 durable recovery and TASK_22/23 public selector integration.
- TASK_30 sealed profile/certificate and TASK_29 driver; reuse their
  applicable evidence and fixed canonical inputs.
- Plan §§7.4–7.5 validation/attachment boundary and full §12.2 cold/warm
  measurement/failure policy. Existing diagnostics are historical controls.

## Scope

- Consume TASK_30's verified seal, corpus and stores. Reuse its applicable
  correctness/build/kernel/platform/prover evidence; no new full-corpus
  preparation is required merely because measurement starts.
- Generate directly usable per-theory selector artifacts from validated
  canonical inputs: feature vectors, dependency/frequency data, sparse NB
  contributions and resolver/reference/eligibility indexes. Validate exact
  parity and atomic publication once at the producer seam. A necessary new
  derived-artifact production pass is distinct from repeating the original
  canonical corpus preparation; preserve its fixed goal/episode selection.
- Implement cheap attachment to actual loaded theory builds and immutable
  segment/overlay reuse in the PUBLIC path. Specify verifiable producer,
  build/configuration and integrity bindings; arbitrary matching headers or
  digests cannot assert exact identity or validation. Preserve corruption,
  duplicate/order/alias/eligibility/collision checks in producer/import,
  changed-state and recovery paths. Generic callers remain correct.
- Bound attachment to handles and small segment metadata. Do not deserialize
  all vectors, allocate per-fact lookup/resolver maps or combine all sparse
  counts as a mandatory startup or lazy first-query pass. Use the prepared
  indexes directly and resolve theorem values for the selected premises.
- Remove whole canonical catalog decoding, unchanged-theorem feature-input
  traversal, whole-base merge/retraining and old-prefix journal replay from
  valid-artifact startup/calls. Use counts/indexes directly, preserve §6
  arithmetic/IDF/ties/candidate pools, and compose overlapping segments
  without duplicate documents, observations, priors or shared ancestors.
- Restore a bound indexed user snapshot plus committed tail. Apply only
  affected updates/retractions/reset and publish immutable generations;
  preserve transaction, concurrency, cancellation and heap-restart rules.
  Missing/bad artifacts or snapshots use explicit strict recovery.
- Extend the harness with normal-path access/work counters, attachment
  costs on BOTH sides of theory loading, separate warm per-goal selection
  and update/restart measurements, and a comparable original-develop kNN
  reference. Optional inverted indexes must preserve exact legacy scoring.
- Run 20 fresh processes for each of the four sealed conditions.
  Preserve every observation and report median, nearest-rank p95,
  peak RSS, bytes read/written, extraction counts and component timings.
- Require p95 <=10 seconds in conditions 1 and 2 AND §7.5's zero-rebuild
  normal-path contract. Condition1 permits prepared base counts/indexes
  while excluding per-user assembled caches; condition 2 uses a snapshot
  with a matching committed tail. Removing ALL derived selector data in
  condition 3 measures recovery with identical evidence/counts/rankings.
  Validate fallback correctness and cancellation separately.
- Obtain at least 20 warm observations per selected goal/filter on fixed
  views; report per-goal/pooled median/p95 and context/features/scoring
  work, separately from cold batch readiness. Include bounded changed-state
  updates and indexed restart. No numeric warm-call SLA is invented, and
  the cold 10-second ceiling is not a warm-call latency allowance.
- Report theory-load/process timing boundaries and actual OS page-cache
  state. Never call ticket-return or partial selector readiness complete.
- On architecture or budget failure identify exposed work and fix the
  artifact/runtime boundary before further micro-optimization. Profile
  only unresolved bottlenecks when necessary; reuse existing attribution.
  Do not relax thresholds or defer this task's new architecture requirements.
  If executable/artifacts change, validate affected integration paths,
  reseal and rerun affected measurements with the invalidation reason
  recorded. Do not combine observations from incompatible sealed inputs
  or repeat unrelated expensive checks. Isolate timed trials from bulk work.
- Store raw output on disk and emit a compact reproducible readiness
  report with digests. Large logs need not enter agent context.

## Acceptance

1. Build-generated selector artifacts attach on the real public path with
   documented provenance/integrity, bounded memory and exact model/ranking
   parity. Attachment work is limited to handles/small metadata, with no
   eager per-fact/vector/index materialization. Normal cold and warm paths
   with valid artifacts have zero whole audit catalog decodes,
   unchanged-base feature/input traversals, whole-base
   merges/model rebuilds or replay before a bound user snapshot prefix.
2. Incremental changes, overlapping/new theory combinations, read-only and
   relocated installs, corrupted/stale artifacts and real user restart all
   preserve counts, source isolation, eligibility, freshness and recovery.
   Generic/import paths retain full validation; no incomplete fallback is
   claimed as full learned readiness.
3. Both existing <=10s p95 gates are met with all 80 fresh observations on
   the sealed whole-stdlib profile. Cached/canonical/rebuilt results agree,
   valid base extraction is zero and fallback cancellation passes.
4. Report independently recomputes cold and warm distributions, accounts
   for attachment during loading and total process time, labels cache
   conditions and separates preparation/query/recovery/overlap costs.
   Matched original kNN outputs and overhead are reported; warm results
   come from actual repeated calls, not division of a cold batch result.
5. Earlier inputs/evidence are reused with explicit invalidation accounting;
   changed artifacts/runtime get a new seal, without altering old stores,
   outcomes or measurement identities. No architecture or timing gate is
   claimed from historical eager-reconstruction diagnostics.

## Execution and handoff

- Use the Phase 0–3 interfaces at the plan's baseline
  `ff9c30e5196532918da5edd54745f6244dda3717`. Branch implementation
  work from `origin/develop`, incorporate required predecessors, and
  target `develop`. Do not change HolSmt, HOL inference or theorem
  serialization. Selector artifact formats may evolve under §§7.4–7.5.
- Give new modules signatures and required build dependencies. Land
  meaningful tests with the implementation, through directory
  `selftest.sml` harnesses, not SML piped into `bin/hol`.
- Follow the change and milestone policy in plan §§12.0 and 12.3.
  Batch related edits, then run narrow harnesses for changed behavior
  with the correct heap band. Keep source/tests frozen during execution.
  Retain passing evidence for unchanged dependencies; repeat broad or
  expensive checks only when a change or failure invalidates it, or
  required coverage is missing. Check changed-file style/whitespace.
- Work within one 200k context: read the listed contracts and relevant
  source regions; keep bulky logs and resumable run state on disk.
  Implement only this scope. Record interfaces, commands, results, and
  outstanding blockers in a compact handoff; do not absorb later tasks.
- Update [PROGRESS.md](PROGRESS.md) when status changes. On landing,
  add exactly one completion-log line for this task with commit or
  evidence reference, then recompute dependency statuses and next task.
