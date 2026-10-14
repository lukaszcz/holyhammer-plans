# TASK_28 — Durable paired checkpoints and restarted incremental replay

Plan package: W10. Plan sections: §§11.3–11.4, 12.1.
Depends on: [TASK_27](TASK_27_eval_chronology.md)
Unblocks: TASK_30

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

- TASK_27 runner, TASK_26 journal provenance.
- TASK_12/13 committed generations and TASK_21 restart boundaries.

## Scope

- Make a completed paired goal plus its following learning transition
  the resume unit. Durably write evaluation checkpoint and required
  store generation before completion; capture exact prefix and evidence.
- Add restarted incremental mode with fresh processes at declared
  checkpoints, recovering exclusively from base plus committed delta.
  Produce model/count/ranking/manifest certificates against uninterrupted
  execution.
- Resume retries are observation-idempotent. Cached prover outcomes do
  not replace missing training-state certificates; incomplete paired
  units rerun/recover according to explicit state, not optimistic flags.
- Reject mismatched model/view/base/schema/policy/epoch/generation and
  incomplete checkpoints; expose compact per-episode resume summaries.
- Keep crash failpoints/injected I/O complementary to real subprocess
  exit/restart tests.

## Acceptance

1. Crash each boundary between paired outcomes, learning commit,
   checkpoint synchronization, and completion. Recovered next query sees
   the exact intended prefix, with no premature complete marker.
2. Actual restarted processes equal uninterrupted canonical data,
   sufficient counts, rankings, and manifests at every declared boundary.
3. Missing/incorrect certificates and changed digests reject resume even
   with cached prover success; valid retries add no duplicate proof.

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

