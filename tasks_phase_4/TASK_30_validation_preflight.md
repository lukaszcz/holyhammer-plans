# TASK_30 — Integrated correctness, platform checks, and sealed run inputs

**2026-10-21:** this completed preparation remains historical evidence and a
source of fixed experiment inputs. [PLAN_31_revised.md](../PLAN_31_revised.md)
supersedes the artifact-production requirement in the older addendum below.
Do not repeat preparation or alter existing stores/seals during reassessment.

Plan package: W11. Plan sections: §§11.2–11.4, 12.1–12.3, 14.
Depends on: [TASK_28](TASK_28_eval_checkpoint.md),
[TASK_29](TASK_29_readiness_harness.md)
Unblocks: TASK_31, TASK_32

Redesign addendum, 2026-10-19: retain this completed milestone's fixed
canonical corpus, suites, stores and applicable evidence. TASK_31 produces
and validates new derived selector artifacts under plan §§7.4–7.5, then
seals a new consumer/artifact identity. Do not repeat canonical preparation,
choose new goals using outcomes, alter old seals or reset experiment stores
because the derived representation changes. Record affected integration and
measurement invalidation explicitly; old preparation does not certify the
new artifact producer, attachment or indexed restart implementation.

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

- Audit all §12.1 contract groups against retained passing evidence from
  TASK_01–29. Reuse valid kernel, platform, prover, hermetic-test and
  standalone/full/partial build-target results under plan §12.0; this
  milestone does not require proving every earlier task again.
- Check changed integration paths with narrow affected harnesses,
  including corpus loading, store isolation, canonical assembly,
  manifest/seal validation and restart behavior. Run the kernel/library
  sanity pass only if a compiled change invalidates its evidence or
  required coverage is missing; batch edits before rebuilding.
- Retain actual Linux lock/rename/process/crash evidence; repeat affected
  cases only if relevant changes or failures invalidate it, or coverage
  is missing. macOS persistence validation was removed
  from Phase 4 by owner decision on 2026-09-16. Fix only localized
  integration defects here; assign a bounded follow-up for larger failures
  without waiving the gate.
- Complete one successful full-corpus preparation and seal. Preparation
  produces the inputs for TASK_31–33; it is required experiment setup,
  not an extra test. Bind the current corpus, runtime/toolchain/prover
  hashes, exact base/theory coverage and environment. Seal deterministic
  held-out episodes, update streams/measured subsets, control/smoke sample,
  restart checkpoints, and whole-stdlib readiness profile before outcomes.
- Validate stores/cache directories isolated by episode AND condition;
  dry-run paired resume and readiness setup. Reuse the successful
  integrated preparation/dry-run and perform final seal verification;
  do not repeat whole-corpus work solely for a report or receipt.
  Failed preparation requires a successful replacement after targeted
  fixes, preserving unaffected inputs/evidence. Check style/ignore/clean.
- Write a compact preflight certificate linking commands, results,
  manifests/digests, and any blockers in ignored artifact roots.

## Acceptance

1. Every §12.1 group has executable coverage and applicable passing
   evidence, with reused and newly run checks identified. Shared kernel/
   build/platform contracts and pinned smoke are verified by valid
   retained results or necessary affected checks under plan §12.0.
   Unavailable required coverage keeps this task blocked.
2. Successful full-corpus preparation produces complete, deterministic,
   outcome-independent manifests and a verified seal. Stores are isolated
   and restart/setup checks pass before measurement. No ambient journal
   or outcome-selected sampling enters measured runs.
3. TASK_31–33 can consume documented commands and resumable state without
   rediscovery. No readiness or effectiveness result is claimed yet.

## Execution and handoff

Completed2026-10-15 in Main `5652a314a`. All three acceptance criteria
passed after independent complete review and separate R1/R2 fixes.
[HANDOFF_30.md](HANDOFF_30.md) identifies the retained sealed inputs,
commands, coverage, actual final verification and downstream boundaries.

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

