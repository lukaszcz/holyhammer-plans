# TASK_02 — Kernel-neutral explicit binder opening

Plan package: W1. Plan sections: §§8.2, 12.1–12.3.
Depends on: None (completed Phase 0–3 baseline).
Unblocks: TASK_03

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

- `src/prekernel/FinalTerm-sig.sml`.
- `src/0/Term.sml`: `dest_abs`, `variant`, `inST`.
- `src/experimental-kernel/{Term.sig,Term.sml}` and kernel tests.

## Scope

- Add `dest_abs_using : (string -> bool) -> term -> term * term`.
  The predicate specifies names to avoid.
- Factor the standard algorithm over that predicate; ordinary
  `dest_abs` still supplies `inST`. Preserve the experimental
  kernel's direct binder decomposition.
- Keep `Context.t` out of the sealed term signature. Preserve inference
  rules, term serialization, variable freshness, and error behavior.
- Leave feature traversal changes to TASK_03.

## Acceptance

1. Binder-clash and nested abstraction/closure fixtures show the supplied
   predicate controls standard-kernel freshening with unchanged ordinary
   `dest_abs` behavior.
2. Non-abstraction failures retain the existing contract.
3. Both kernel implementations compile and their relevant harnesses pass,
   along with the repository kernel/library sanity pass.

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

