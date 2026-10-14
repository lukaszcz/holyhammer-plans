# TASK_01 — Read-only logical-context snapshot APIs

Plan package: W1. Plan sections: §§3.1, 4, 8.1, 8.2, 12.1–12.3.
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

- `src/prekernel/Context.sig` and `Context.sml`.
- `src/postkernel/{DB,Theory,TheoryGraph}.{sig,sml}`.
- `src/1/{ThmSetData,DefnBaseCore,TypeBase}.{sig,sml}`.
- Term-signature ownership and current `hhStature` classification inputs.

## Scope

- Add narrow owner-provided readers for DB theorem references, theory
  graph/hash/metadata, immutable term-signature membership, and
  classification data, all using one supplied immutable `Context.t`.
- Preserve existing foreground APIs as wrappers where appropriate.
  Do not expose private slots or restore a snapshot globally to read it.
- Return enough immutable data for later inventory, feature extraction,
  and selection constructors. Enumerating theorem references is allowed;
  feature walking and dependency resolution belong to later consumers.
- Document snapshot ownership and freshness semantics. This task adds
  readers only; service hooks and publication are TASK_17–19.

## Acceptance

1. Old readers retain behavior; supplied-context readers consistently see
   their captured data after the current context changes or is restored.
2. Tests cover DB bindings, revisions/parents, classification inputs,
   and symbol membership, including a concurrent context mutation.
3. Shared APIs compile with standard and experimental kernels; required
   affected-directory and kernel/library checks pass.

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

