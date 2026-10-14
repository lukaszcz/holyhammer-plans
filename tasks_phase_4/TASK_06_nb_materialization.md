# TASK_06 — Pure candidates/documents/observations NB rebuild

Plan package: W3. Plan sections: §§6.1–6.2, 12.1.
Depends on: [TASK_05](TASK_05_data_records_codecs.md)
Unblocks: TASK_07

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

- TASK_05 canonical evidence and merge contracts.
- `src/holyhammer/hhLearn.{sig,sml}`: NB, IDF, dependencies, kNN/MeSh.
- Phase 3 selector regression fixtures.

## Scope

- Add explicit pure training views separating candidates C, documents D,
  observations O, and allowed ranking pool V. Query features do not
  implicitly insert documents.
- Implement rebuild/materialization with §6.1's N/df/T/S formulas:
  prior 1000 once per candidate; unit contribution per eligible distinct
  observation; effective training premises filtered separately from
  full observation identity.
- Implement per-witness eligibility: original dependency limit before
  filtering, intact/resolved membership, definition exclusion, pure-logic
  projection, and checked-hammer admission. Any eligible witness
  activates one observation; retain excluded evidence.
- Keep `train_nb`/`train_nb_from_thmdata` compatibility constructors,
  score constants, candidate-only kNN IDF population and sixth-power
  weighting, human-Dep expansion order, and MeSh formula unchanged.
  No disk or worker dependencies enter `hhLearn`.

## Acceptance

1. Static Phase 3 inputs reproduce IDF, sparse counts, score parts, and
   rankings exactly, using the uncached feature reference.
2. Multiple proofs share one document, anonymous documents add no
   candidate/prior, definitions retain priors, and filtered pure-logic
   premises do not redefine proof identity.
3. Missing members, broken/empty/over-limit evidence, alias choice, and
   first eligible witness are covered; deterministic controls pass.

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

