# TASK_33 — Restart equality, paired statistics, and loss investigations

Plan package: W11. Plan sections: §§11.3–11.4, 12.1, 14.
Depends on: [TASK_32](TASK_32_heldout_paired_runs.md)
Unblocks: TASK_34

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

- TASK_32 uninterrupted certificates and exact paired outcomes.
- TASK_28 restarted mode and TASK_30 declared checkpoints.
- `src/holyhammer/tools/phase3-s30v5/paired-result.jq`.

## Scope

- Run the sealed restarted incremental condition in fresh processes at
  declared checkpoints, using isolated base-plus-committed-delta recovery.
  Compare model counts, rankings and training manifests with the
  uninterrupted run; preserve exact generation/prefix certificates.
- Compute proved/reconstructed paired counts/deltas per theory, overall,
  and per filter/prover cell without double-counting goals across cells.
  Retain exact keyed wins/losses and denominators.
- For n>1 report delta=(w-l)/n and the goal-level descriptive normal 95%
  interval using SE=sqrt(((w+l)/n-delta^2)/(n-1)) times
  1.959963984540054; report no interval for n<2.
- Investigate every lost goal with traceable premise/prover/reconstruction
  and training evidence. No outcome-based exclusions or constant tuning.
  Report losses honestly as Phase 8 inputs, with no significance gate.
- Label within-theory dependence and sealed-suite limits; no live
  hammer-success effectiveness claim. Publish a compact comparison
  report linking durable artifacts and digests.

## Acceptance

1. Restarted and uninterrupted model counts, rankings, and manifests
   agree for the sealed transitions; missing/mismatched certificates
   block completion rather than being excused by cached prover results.
2. Paired statistics independently recompute from exact outcomes with
   the specified interval and per-theory breakdown.
3. Every lost goal has a recorded investigation, including unresolved
   causes stated honestly, and all limits/condition identities are clear.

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

