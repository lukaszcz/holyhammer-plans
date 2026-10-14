# TASK_14 — Portable per-theory integer features and contributions

Plan package: W6. Plan sections: §§7.2–7.3, 12.1.
Depends on: [TASK_07](TASK_07_nb_incremental.md),
[TASK_10](TASK_10_base_loading.md), [TASK_13](TASK_13_journal_maintenance.md)
Unblocks: TASK_15, TASK_25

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

- TASK_05 canonical records, TASK_07 sufficient statistics.
- TASK_09/10 base artifacts and TASK_12/13 storage adapter.
- `aiLib` hash function/modulus and `mlFeature` integer conversion.

## Scope

- Define versioned binary derived artifacts with explicit byte order,
  integer encoding, lengths/counts/integrity and all §7.3 compatibility
  keys: canonical digest, extractor/variant, actual hash algorithm and
  modulus, kernel/raw schema, policy/constants, revisions/view/generation
  where applicable.
- Convert authoritative canonical strings using the unchanged hash and
  deduplicate again after hashing to handle string collisions.
- Precompute per-theory features and composable sparse count
  contributions in base generation. Persist arrays/indexes only, no
  theorem values, marshaled pointers, or runtime heaps; reals derive
  from integer counts.
- Supply replaceable buffered binary readers and instrument conversion,
  cache hits, bytes, and rebuild reasons. Reject incompatible/corrupt
  derived artifacts and rebuild from canonical data.
- Keep assembled view caching/composition in TASK_15.

## Acceptance

1. Canonical conversion and valid cached features/count contributions
   agree, including intentionally colliding string hashes.
2. Regime/modulus, schema, variant, policy, digest, size, endianness, and
   integrity mismatches reject safely rather than reusing wrong counts.
3. Generator emits validated resumable integer artifacts; derived-cache
   removal never loses evidence or requires re-extracting valid strings.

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

