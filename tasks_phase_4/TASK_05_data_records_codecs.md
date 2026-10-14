# TASK_05 — Evidence records, exact merge, and versioned codecs

Plan package: W2. Plan sections: §§5.2–5.3, 6.1–6.2, 9.1, 12.1.
Depends on: [TASK_04](TASK_04_data_identities.md)
Unblocks: TASK_06, TASK_08, TASK_11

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

- TASK_04 `hhLearnData` identities.
- `hhLearn` dependency completeness/count and alias projection code.
- Existing deterministic JSON printer/parser infrastructure.

## Scope

- Complete abstract fact/document/source-proof/observation records and
  compatibility descriptors in `hhLearnData`; define deterministic
  versioned codecs shared by base and journal.
- Retain raw dependency IDs, original count, intact flag, resolved and
  unresolved IDs, source order, DB class, definition/pure-logic flags,
  and per-source admission/eligibility witnesses.
- Keep incomplete source proofs outside canonical observations. A later
  complete resolution atomically replaces the source projection; a
  partial premise set never becomes a distinct smaller proof.
- Observation keys use document plus sorted unique complete premises,
  excluding provenance/timestamps/provers/cache status. Exact retries
  merge all witnesses/provenance without erasing distinct human proofs.
- Preserve aliases and canonical resolver ordering. Implement pure
  revision/variant-aware base/delta merge: compatible delta precedence,
  observation union, retained inactive historical data. Selection-local
  simp/locality metadata stays outside immutable training evidence.

## Acceptance

1. Full records round-trip arbitrary escaped strings and empty evidence;
   malformed lengths, unsupported versions, and inconsistent identities
   fail explicitly without silently losing metadata.
2. Broken versus empty, over-limit original counts, aliases, equal proof
   witnesses with different eligibility, and later complete resolution
   are distinguishable and deterministic.
3. Incompatible newer records cannot shadow an applicable older revision;
   duplicate evidence merges exactly. Public contracts are ready for
   independent model, base, and store tasks.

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

