# TASK_09 — Canonical per-theory base generation and resume

Plan package: W4. Plan sections: §§7.1–7.2, 8.2, 12.1.
Depends on: [TASK_08](TASK_08_theory_inventory.md)
Unblocks: TASK_10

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

- TASK_03 extraction, TASK_05 records, TASK_08 inventory.
- `hhLearn` alias/dependency lookup order; headless tool conventions.

## Scope

- Add `hhLearnBase.sig/.sml` extraction/generation entry points.
  Capture sealed revision/parents and complete DB.thms candidates,
  including definitions/axioms; build one dependency-ID index per view.
- Emit all canonical features, witnesses, classifications, raw dependency
  evidence and source order without premature eligibility filtering.
- Write/validate temporary artifacts, then install immutable
  schema/extractor/content-named variants under revision subdirectories
  of `$HOLDIR/src/holyhammer/basedata/` or an explicit output root.
- Serialize manifest merge/publication with a separate stable advisory
  lock, rereading latest entries before atomic publish. Use a small
  reusable filesystem adapter; coordinate its interface with TASK_12.
- Resume only validated complete manifest/digest matches. Failed theories
  stay incomplete and produce failure status; partial coverage is labeled.
  Public wrapper/build dispatch waits for TASK_25; integer data is TASK_14.

## Acceptance

1. A real small theory closure reproduces live uncached canonical rows,
   original dependency metadata, and deterministic aliases.
2. Resume rejects incomplete/corrupt artifacts; partial failure cannot
   claim whole-corpus success.
3. Actual concurrent generator processes retain both manifest entries and
   distinct variants without overwriting completed immutable artifacts.
   Locking has no silent unlocked fallback.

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

