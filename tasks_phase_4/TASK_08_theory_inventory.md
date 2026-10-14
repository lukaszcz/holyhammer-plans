# TASK_08 — Shared validated built and runtime theory inventory

Plan package: W4. Plan sections: §§7.1, 8.1, 11.2, 12.1.
Depends on: [TASK_05](TASK_05_data_records_codecs.md)
Unblocks: TASK_09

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

- TASK_01 snapshot readers and TASK_05 revision records.
- `src/holyhammer/hhEval.sml` discovery/directory resolution.
- Built output layout, theory loading, and build-sequence metadata.

## Scope

- Factor `hhTheoryInventory.sig/.sml` from harness discovery.
  Share one manifest across evaluation and base generation with theory
  names, source/object/data paths, hashes, parent closure, loadability,
  coverage, and reasoned exclusions.
- Reconcile built outputs with .dat discovery, detect stale output and
  duplicate names, and require explicit duplicate resolution instead of
  choosing the first path. Support symlink, copied, and relocated layouts.
- Provide captured runtime inventory from explicit snapshots and stable
  topological ordering. Loadability verification uses isolated headless
  processes and intended compiled artifacts, not arbitrary source loads
  or REPL directory changes.
- Rewire existing discovery callers while preserving historical evaluation
  semantics. New chronology is TASK_26/27.

## Acceptance

1. Real small inventory fixtures round-trip and distinguish certified
   coverage from file counts, explicit exclusions, and partial builds.
2. Duplicate and stale cases fail actionably; incompatible same-name
   theories never enter one verifier process.
3. Copied/symlink layouts, dependency order, and existing harness
   discovery tests pass without selector behavior changes.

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

