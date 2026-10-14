# TASK_26 — Explicit evaluation training views and journal provenance

Plan package: W10. Plan sections: §§11.1, 11.4, 12.1.
Depends on: [TASK_24](TASK_24_checked_evidence.md),
[TASK_25](TASK_25_build_command.md)
Unblocks: TASK_27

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

- `hhEval.{sig,sml}` contexts, journal versions, resume validation.
- TASK_06 training views, TASK_08 inventory, TASK_15 cache handles.
- TASK_23 captured selectors and TASK_25 callable generator.

## Scope

- Add an explicit evaluation input containing candidate inventory,
  available facts/documents, permitted observations, revisions, and
  chronological cutoff; project canonical evidence before training.
- Independently exclude target/future rows from C, their documents from
  D, and proofs from O. Query extraction inserts no document. Select
  only applicable feature variants, never inactive historical IDF rows.
- Use explicit isolated store/cache roots and read/write policies; no
  implicit interactive singleton or ambient user journal. hhEval can
  invoke base generation with an explicit coverage manifest.
- Add a new journal version preserving old readability and labeling
  historical semantics. Record every §11.4 field: source/candidate/
  document/observation digests; cutoff/episode/condition/order/epoch;
  model/committed generations; base/schema/hash/policy/filter/premise
  identities; prover/reconstruction and queue/ready/commit/timing data.
- Capture/hash shared extraction and selection metadata environment;
  compiled-corpus replay does not claim full editor-state replay.

## Acceptance

1. Independent leakage sentinels for C, D/IDF, O and query insertion
   fail when each respective guard is removed; episodes cannot see
   ambient journal evidence or inactive variants.
2. New records round-trip complete training provenance and reject
   incompatible view/digest resumes; legacy journals remain readable
   with their original, explicitly labeled semantics.
3. Base generation/inventory and evaluation use the same manifest;
   Phase 3 evidence and acceptance records remain unchanged.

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

