# TASK_24 — Reconstruction-owned minimized-proof consumer contract

Plan package: W8. Plan sections: §§1–2, 8.3, 10.3, 12.1.
Depends on: [TASK_23](TASK_23_public_hammer.md)
Unblocks: TASK_26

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

- `hhReconstruct.{sig,sml}`, `hhSchedule.suggestion`, `Tag`.
- TASK_05 witnesses and TASK_17/19 admission/learning APIs.

## Scope

- Add an abstract checked reconstruction result owned by hhReconstruct:
  captured goal, final supplied premise identities/theorems, actual replay
  theorem, and minimization completion/provenance.
- Construct fixtures through the real reconstruction boundary; bind final
  premise set to replay so callers cannot substitute unrelated identities.
  A verified boolean or parsed tactic text is not the contract.
- Validate alpha-equivalent conclusion, theorem hypotheses within allowed
  assumptions, full premise resolution, revision closure, completed
  minimization, and no new oracle tags relative to captured premise/
  background theorem tags. Ordinary inherited DISK_THM is acceptable.
- Admit durable/provisional HammerSuccess through session/store semantics
  and exact deduplication; empty named premises add a document with no
  dependency-use counts.
- Leave live minimizer/preplay event production to Phase 5. Do not treat
  original ATP-used suggestion.lemmas as final minimized premises.

## Acceptance

1. A kernel-checked minimized fixture is admitted; duplicate/cache replay
   merges witnesses without extra counts and survives store restart.
2. ATP-only, failed reconstruction, missing/disabled/incomplete
   minimization, incomplete identities, wrong conclusion, extra
   hypotheses, and new oracle tags reject.
3. Disk-tagged valid premises, empty named premise sets, and provisional
   versus sealed scratch-theory scopes follow the plan's policy; the
   existing live schedule produces no premature Phase 5 learning event.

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

