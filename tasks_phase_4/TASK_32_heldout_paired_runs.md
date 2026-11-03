# TASK_32 — Measure static versus incremental human proofs

## Active pause and epoch boundary

The old C7 experiment is **paused** and is not executable after TASK_30 or
local TASK_02 alone. An independently specified new epoch may provide current
evidence without recovering old artifacts, subject to separate authorization;
this amendment does not authorize launching an experiment.
Preserve the recorded C7 source/runtime identity and extant completed outcomes in
[TASK_02's epoch record](../tasks/evidence/TASK_02/DECISIONS.md#later-dependencies-and-immutable-old-epoch)
and [TASK_01 inventory](../tasks/evidence/TASK_01/INVENTORY.md).
The C7 runtime, checkpoint and journal are unlocated; they are not required for
local Task31, but the same old epoch cannot resume without its original state.
C7 epoch `03eac92d59284b8712759fc1b48029c3ff1d62fc19004dd5f1c0d22cf80107ad`
stays at integral ordinal 89, generation 90, checkpoint
`820878a2c7e84f454a0de9e7163006636e84e69a`. Equal HEAD/PENDING is not
permission to remove a marker or resume at the next boundary.

Replacement Task 31 does not change this experiment's source/runtime epoch.
Any new-learner comparison requires explicit authorization, its own declared
source/runtime epoch, validated fixed outcome-independent inputs and isolated
stores. Keep prior outcomes in their original epochs, with explicit evidence
reuse/invalidation accounting. No new experiment is authorized here, and
retiring platform dependencies does not retire held-out/evaluation duties.

## Historical sealed-run specification

Everything below specifies the retained old experiment, not the replacement
storage architecture or current execution authority. Its acceptance is still
incomplete. Do not run historical create/run/report commands automatically.

Plan package: W11. Plan sections: §§11.2–11.4, 12.3.
Depends on: [TASK_30](TASK_30_validation_preflight.md)
Unblocks: TASK_33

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

- TASK_30 sealed suite, prover versions, conditions, and smoke sample.
- TASK_27 runner and TASK_28 durable resume certificates.

## Scope

- Consume TASK_30's verified seal and resumable stores; reuse applicable
  preflight evidence without another whole-corpus preparation. If a
  change or failure invalidates inputs or execution semantics, validate
  affected integration, reseal, and repeat only affected measurements.
  Record the reason; never mix incompatible outcomes or select inputs
  using outcomes.
- Execute all sealed measured goals in independent theory episodes for
  both static and uninterrupted incremental human proofs, using mash/
  mesh E/128 and Vampire/96 at 30 seconds.
- Retain all unmeasured predecessor transitions, per-query training
  manifests/generations, exact paired outcomes, and durable checkpoints.
  Run MePo/kNN deterministic controls and the bounded schedule sample.
- Keep source/feature/candidate arrival and options matched. Never
  release the current human proof before both condition queries.
- Use resumable per-episode batches and compact certificates; potentially
  long prover runtime does not require retaining logs in a 200k context.
  Continue from validated prefixes after interruption.
- Produce complete keyed outcomes and an inventory of each lost goal for
  TASK_33. Do not tune constants, change the sealed suite, add live
  hammer-success learning, or rerun full-stdlib 24-slice evaluation.

## Acceptance

1. All sealed measured cells and training transitions complete with
   valid certificates; reduced suite size, if applicable, follows the
   deterministic preflight rule.
2. Paired source/candidate/document timelines match, observations differ
   only by declared condition, and no query lacks recoverable state.
3. Raw proved/reconstructed outcomes and control/smoke results are
   reproducible; every loss is listed for investigation. No positive
   delta or significance threshold is imposed.

## Execution and handoff

- Use the Phase 0–3 interfaces at the plan's baseline
  `ff9c30e5196532918da5edd54745f6244dda3717`. Branch implementation
  work from `origin/develop`, incorporate required predecessors, and
  target `develop`. Do not change HolSmt or inference/serialization rules.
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
