# TASK_33 — Restart equality, paired statistics, and loss investigations

**Current artifact scope:** unavailable old TASK32 state is not a prerequisite
for TASK33 or local Task31. TASK33 may use independently specified and
qualified matched evidence from a new epoch; this amendment does not authorize
launching an experiment. No old-epoch restart can be claimed without its state.

## Active dependency and comparison boundary

Requires qualified uninterrupted and restarted evidence from the same declared
epoch and explicit authorization for new experiments. The old TASK_32 C7 run
remains paused; its recorded source/runtime identity is described in the
[TASK_02 epoch record](../tasks/evidence/TASK_02/DECISIONS.md#later-dependencies-and-immutable-old-epoch).
A replacement-learner experiment must declare a separately authorized new
epoch and provide its own matched uninterrupted/restarted evidence. Do not
compare a replacement restart to C7 as if they were one implementation, mix
certificates across epochs, or reinterpret completed old outcomes.

Restart equality, independently recomputed paired statistics and investigation
of every lost goal remain whole-phase obligations. New minimal persistence
must supply TASK_02's adopted durability/restart semantics, not recreate the old
base/journal/cache/service architecture. No experiment-scope waiver is granted
by replacement Task 31 or local TASK_27 completion; absent evidence blocks
TASK_34 and Phase 4 closure.

## Historical sealed-run specification

Everything below is the retained experiment's original protocol and acceptance,
not a mandate for replacement storage mechanisms or permission to execute now.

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

- Reuse TASK_30's verified inputs and valid preflight evidence and
  TASK_32's completed uninterrupted measurements. The required restarted
  condition is new measurement work, not a reason to rerun preflight or
  uninterrupted cells. Changes/failures that invalidate their evidence
  require affected integration checks, resealing and measurements; record
  why each repeat is necessary and never mix incompatible certificates.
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
