# TASK_29 — Fresh-process readiness instrumentation and benchmark driver

**2026-10-21:** preserve this task's completed evidence. The artifact-specific
extension below is superseded by [PLAN_31_revised.md](../PLAN_31_revised.md).
Future harness changes must serve its matched kNN comparison and lightweight
learning measurements, not recreate the removed platform.

Plan package: W11. Plan sections: §§12.2–12.3.
Depends on: [TASK_23](TASK_23_public_hammer.md),
[TASK_25](TASK_25_build_command.md)
Unblocks: TASK_30

Redesign addendum, 2026-10-19: TASK_31 extends this accepted harness for
plan §§7.4–7.5/12.2. Separate theory-load attachment, post-load full readiness,
warm public per-goal selection and update/restart costs. Normal-condition
counter checks forbid whole-library reconstruction; condition1 permits
build-generated selector counts/indexes, condition3 removes all derived
selector data and measures recovery. Add a comparable original kNN reference.
Keep the original completion evidence and all raw trials; this addendum
does not assert that the harness extensions have been implemented.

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

- TASK_23 actual public entry path and TASK_15 cache counters.
- TASK_25 base generator; existing fresh-worker measurement tools.

## Scope

- Implement a reproducible driver for all four §12.2 setups: valid base/
  empty delta/no assembled cache; valid base/committed delta/compatible
  assembled cache; same evidence with integer caches removed; and
  missing/stale base fallback.
- Measure fresh-process post-theory-load to requested full selection
  context AND rankings, total process-start readiness, and theory-load
  time. Record extraction/conversion/sparse-count/MePo/I/O timings,
  peak RSS, bytes read/written, cache/ready status and cancellation.
- Support 20 fresh processes per condition, all raw observations, median,
  nearest-rank p95, and sealed executable/kernel/machine/OS/filesystem/
  theories/base/goal/cache setup identity.
- Declare p95 <=10 seconds for conditions 1 and 2 on whole stdlib;
  valid matching base rows must have zero re-extraction. Condition 3
  must equal its matched cached evidence/rankings; condition 4 must be
  correct and cancellable.
- Report OS page-cache conditions honestly without privileged drop-cache
  requirements. Ticket return/temporary MePo fallback is not readiness.

## Acceptance

1. Small deterministic fixtures validate timing boundaries, all setup
   transitions, cache removal, nearest-rank statistics, counter collection,
   and complete raw output without claiming benchmark gate success.
2. Requested selector construction is inside readiness timing; TacticToe
   work before its hook, if exercised, is reported separately.
3. Driver supports resumable bounded batches with sealed inputs; actual
   whole-stdlib measurements and profiling are TASK_31.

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

