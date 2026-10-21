# TASK_34 — User documentation and evidence-backed phase closure

**2026-10-21:** audit the replacement defined by
[PLAN_31_revised.md](../PLAN_31_revised.md), including measured performance
against matched `develop` kNN for every method and removal of the old platform.
Artifact/image/snapshot requirements below are superseded where they conflict.
Reuse valid historical evidence; no blanket rerun or completion is implied.

Plan package: W12. Plan sections: §§1–2, 12–14.
Depends on: [TASK_31](TASK_31_readiness_gate.md),
[TASK_33](TASK_33_restart_comparison.md)
Unblocks: Phase 4 closure.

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

- TASK_30 preflight, TASK_31 readiness, TASK_33 comparison reports.
- `src/holyhammer/README`, build help, release-notes/next-release.md.
- `.agent-files/PLAN_sledgehammer_parity.md` Phase 4 and D4–D5.

## Scope

- Audit every task and plan acceptance criterion against applicable
  evidence, including the TASK_30 seal and TASK_31–33 measurements.
  Reuse valid earlier kernel, platform, prover and integration results.
  Repeat expensive checks only when a relevant change or failure
  invalidates evidence, or required coverage is missing; record why.
  Closure is an evidence audit and final user-workflow milestone, not a
  blanket rerun of TASK_01–33.
- Audit the build-generated selector redesign in plan §§7.4–7.5 and the
  extended TASK_31 criteria: normal-path zero-rebuild counters, explicit
  artifact/build integrity bindings, incremental reuse, indexed snapshot
  plus tail, cold attachment and warm per-goal/baseline measurements.
  Historical acceptance of cache/loading tasks and a cold result below
  10 seconds alone cannot establish this new architecture's completion.
- Document state paths, base generation/coverage/resume, stale fallback,
  read-only behavior, schema recovery/migration, async controls and
  completion, reset semantics, shutdown/heap wrappers, and generated
  data handling. Verify documented commands against landed interfaces.
- Publish .agent-files/reports/PHASE4_EXIT.md with exact code/toolchain/
  theory/base/runtime/policy hashes, correctness/build/platform/recovery
  outcomes, readiness raw-observation links and boundaries, held-out
  chronology/manifests, paired deltas, generation certificates, and losses.
- Exercise the final documented user workflow against landed interfaces:
  generate/load a base, learn a user-theory proof, persist it across a
  fresh process, recover/restart, and use the checked-consumer fixture.
  Retain command/results and check generated-file handling. Include this
  final workflow evidence; explicitly defer the live Phase 5 producer.
- Update parent Phase 4 description for structural identity, distinct
  eligible proofs, canonical strings/derived caches, actual Theory.hash
  stamp and measured readiness. Preserve historical Phase 3 evidence
  and later-phase status.
- Link sealed ignored runtime artifacts by manifest/digest; do not commit
  generated journals/base/caches. Update README/release notes and final
  progress without overstating unverified evidence.

## Acceptance

1. User-facing docs describe implemented and tested behavior, and the
   exit report lets a reviewer trace every Phase 4 gate to evidence.
2. Closure requires valid passing preflight/recovery/restart evidence,
   an exercised final fresh-process user workflow, completed held-out
   comparison, the prepared-selector normal-path contract, and separate
   measured cold/warm readiness evidence. Missing or invalidated
   evidence is a blocker, not a completion; valid earlier results need
   not be rerun.
3. Parent history is preserved; no unimplemented Phase 5 live-learning or
   literal mmap capability is claimed. Links, whitespace, and task progress
   are consistent with actual landed results.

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

