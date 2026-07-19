# Phase 1 progress

## Task status

- TASK_01 `hhConfig` options layer — done
- TASK_02 `hhProver` async runner — done
- TASK_03 `hhSlice` — done
- TASK_04 `hhCache` — done
- TASK_05 `hhSchedule` core — done
- TASK_06 `hhSchedule` selftests — done
- TASK_07 `holyHammer` rewiring — in progress (Phase 0 evaluation drivers still reference deleted `e-legacy`/`vampire-legacy` registry names)
- TASK_08 `hhEval` journal v2 — unblocked (not started)
- TASK_09 `hhEval` Sched worker — blocked (08)
- TASK_10 Preflight — blocked (06, 07, 09)
- TASK_11 Gate runs S30/S10 — blocked (10)
- TASK_12 Runs M/K + reports — blocked (11)

## Next unblocked task

`.agent-files/tasks_phase_1/TASK_07_holyhammer_rewiring.md`

## Completion log

As each task lands, append exactly ONE line here:
`- YYYY-MM-DD TASK_NN — <one-line outcome>`.

- 2026-07-19 TASK_01 — Implemented and verified the runtime options layer; build, selftests, and h4pedant pass.
- 2026-07-19 TASK_02 — Made exec-failure detection reliable with a close-on-exec error pipe; all runner tests pass.
- 2026-07-19 TASK_03 — Implemented and verified slice tables, rotation, schedules, overrides, and budget arithmetic; build, selftests, and h4pedant pass.
- 2026-07-19 TASK_04 — Implemented and verified SHA-1 result caching, JSON round trips, corrupt-entry recovery, and bounded LRU pruning.
- 2026-07-19 TASK_05 — Implemented and verified the parallel schedule executor, reconstruction consumer, early stopping, cache integration, and progress events.
- 2026-07-19 TASK_06 — Implemented and verified the hermetic scheduler selftests, including early-stop cleanup, cache zero-spawn, reconstruction failure, budget truncation, event ordering, and stop reasons.
- 2026-07-19 TASK_07 — Reopened: Phase 0 evaluation drivers still consume deleted `e-legacy`/`vampire-legacy` registry names; scheduler rewiring, diagnostics, docs, build, and pedant otherwise verify.
