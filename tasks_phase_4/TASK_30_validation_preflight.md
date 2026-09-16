# TASK_30 — Integrated correctness, platform checks, and sealed run inputs

Plan package: W11. Plan sections: §§11.2–11.4, 12.1–12.3, 14.
Depends on: [TASK_28](TASK_28_eval_checkpoint.md),
[TASK_29](TASK_29_readiness_harness.md)
Unblocks: TASK_31, TASK_32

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

- Acceptance evidence from TASK_01–29 and §12.1 coverage matrix.
- Existing pinned-prover/version tools and build sequences.
- TASK_27/29 suite/readiness manifest generators.

## Scope

- Audit all §12.1 contract groups against landed tests; run affected
  harnesses, HolyHammer hermetic tests, pinned-prover smoke, and
  bin/build -t --seq=tools/sequences/upto-parallel. Verify both kernel
  implementations and standalone/full/partial build-target behavior.
- Exercise the lock/rename adapter on supported Linux runners and retain
  actual process/crash evidence. macOS persistence validation was removed
  from Phase 4 by owner decision on 2026-09-16. Fix only localized
  integration defects here; assign a bounded follow-up for larger failures
  without waiving the gate.
- Build/seal full current corpus, runtime/toolchain/prover hashes, exact
  base/theory coverage and environment. Seal deterministic held-out
  episodes, update streams/measured subsets, control/smoke sample, restart
  checkpoints, and whole-stdlib readiness profile before outcomes.
- Validate stores/cache directories isolated by episode AND condition;
  dry-run paired resume and readiness setup. Check style/ignore/clean.
- Write a compact preflight certificate linking commands, results,
  manifests/digests, and any blockers in ignored artifact roots.

## Acceptance

1. Every §12.1 group has executable coverage and passing evidence;
   shared kernel/build/platform contracts and pinned smoke are verified.
   Unavailable required coverage keeps this task blocked.
2. Manifests are complete, deterministic, outcome-independent, and sealed;
   no ambient journal or outcome-selected sampling enters measured runs.
3. TASK_31–33 can consume documented commands and resumable state without
   rediscovery. No readiness or effectiveness result is claimed yet.

## Execution and handoff

- Use the Phase 0–3 interfaces at the plan's baseline
  `ff9c30e5196532918da5edd54745f6244dda3717`. Branch implementation
  work from `origin/develop`, incorporate required predecessors, and
  target `develop`. Do not change HolSmt or inference/serialization rules.
- Give new modules signatures and required build dependencies. Land
  meaningful tests with the implementation, through directory
  `selftest.sml` harnesses, not SML piped into `bin/hol`.
- After compiled-source edits, run affected harnesses with the correct
  heap band and `bin/build -t --seq=tools/sequences/upto-parallel`.
  Also run HolyHammer tests when affected; apply §12.3's additional
  kernel/platform checks where relevant. Check h4pedant/whitespace.
- Work within one 200k context: read the listed contracts and relevant
  source regions; keep bulky logs and resumable run state on disk.
  Implement only this scope. Record interfaces, commands, results, and
  outstanding blockers in a compact handoff; do not absorb later tasks.
- Update [PROGRESS.md](PROGRESS.md) when status changes. On landing,
  add exactly one completion-log line for this task with commit or
  evidence reference, then recompute dependency statuses and next task.

