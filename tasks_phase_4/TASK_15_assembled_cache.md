# TASK_15 — Validated base/delta composition and assembled model caches

Plan package: W6. Plan sections: §§5.3, 6.3, 7.3, 12.1–12.2.
Depends on: [TASK_14](TASK_14_integer_caches.md)
Unblocks: TASK_17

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

- TASK_14 binary format and contribution representation.
- TASK_07 rebuild validator; TASK_10 merge; TASK_13 store generations.

## Scope

- Compose applicable per-theory data and committed delta into explicit
  views, validating aliases, observation deduplication, witness
  eligibility, and shared ancestors before summing contributions.
- Add disposable assembled caches under state_dir/learning-cache,
  keyed by full view identity, revisions, canonical sources, generation,
  feature/hash/kernel schemas, and model policy/constants.
- Validate restored counts/references using the pure model validator and
  reconstruct real weights. Cache miss builds from canonical/per-theory
  sources; a previously unseen ancestor combination needs no assembled
  cache to work.
- Read installation bases when read-only and write derived session caches
  only under the supplied user root. Provide explicit cache/store handles
  usable by isolated evaluation, with diagnostics for readiness harnesses.

## Acceptance

1. Source rebuild, per-theory composition, and assembled reload agree on
   canonical view, counts, weights, and rankings without duplicate
   ancestors, aliases, observations, or priors.
2. Generation/epoch/policy/hash/variant mismatches rebuild correctly;
   inactive historical documents cannot affect current IDF.
3. Read-only installation and fully removed derived caches retain
   evidence and ranking correctness; cache publication is atomic.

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

