# TASK_25 — Standalone base command and both build-driver targets

Plan package: W9. Plan sections: §§7.1–7.3, 10.4, 12.3, 14.
Depends on: [TASK_14](TASK_14_integer_caches.md)
Unblocks: TASK_26, TASK_29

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

- TASK_09 generator, TASK_14 derived generation, TASK_08 inventory.
- `tools-poly/build.sml`, `tools/build/build.sml`.
- `tools/build/{buildcline,buildutils}.*`, buildhelp.txt, ignore/clean rules.

## Scope

- Add tools/hammer-learn-base wrapper around the compiled headless
  generator with explicit manifest/theory selection, output root, resume,
  and validated built-inventory default. Standalone invocation reads
  artifacts without rebuilding sources; expose callable use to hhEval.
- Add matching optional target dispatch in both drivers with shared
  invocation logic: bin/build -F hammer-learn-base. Keep existing
  RequireOrder parsing: options precede the target.
- Run the selected build before generation; full/partial inventory is
  truthful. Missing generator prerequisites after a partial sequence
  must fail actionably, not silently skip.
- Update help plus generated-data ignore/clean rules. Ordinary builds
  do not generate base files; normal clean never deletes the user
  journal. Exercise read-only installation/output-root handling.

## Acceptance

1. Standalone explicit/default/resume invocations and callable generator
   interface work against real built fixtures without rebuilding.
2. Both driver dispatches pass full/partial/missing-prerequisite and
   invalid-target tests; a build without target has unchanged behavior.
3. Generated base/cache artifacts stay ignored; clean preserves user
   journal; copied/read-only output paths are tested and documented.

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

