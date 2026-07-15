# Phase 0 progress

## 1. Task status

- TASK_01 `JSONPrinter` — done
- TASK_02 `hhConfig` — done
- TASK_03 `hhProver` registry/parsers — done
- TASK_04 `hhProver` runner/probe — done
- TASK_05 `hhEval` corpus/journal — done
- TASK_06 `hhEval` driver/workers — done
- TASK_07 `hhEval` reports — done
- TASK_08 Baselines C+A — unblocked (not started)
- TASK_09 `holyHammer` rewiring — blocked (needs 04, 08)
- TASK_10 `download-provers` — unblocked (not started)
- TASK_11 Baseline B + exit reports — blocked (needs 08, 09)
- TASK_12 Smoke suite + CI — blocked (needs 09, 10)
- TASK_13 HolSmt request — unblocked (not started)
- TASK_14 Hygiene — unblocked (in progress: eval/ is ignored; stale excludes and double-raise remain)

## 2. Next unblocked task

TASK_08_baselines_c_a.md.

## 3. Completion log

- 2026-07-15 TASK_01 — JSONPrinter implementation and acceptance criteria verified against source, selftests, build, and h4pedant.
- 2026-07-15 TASK_02 — hhConfig implementation and acceptance criteria verified against source, selftests, build, and h4pedant.
- 2026-07-15 TASK_04 — runner, discovery, probe, hermetic tests, installed-prover smoke tests, build, and h4pedant acceptance criteria verified against source.
- 2026-07-15 TASK_03 — registry, built-in entries, command builders, parsers, recordings, hermetic tests, build, and h4pedant acceptance criteria verified against source.
- 2026-07-15 TASK_05 — corpus coverage, journal, run headers, resume, sampling, hermetic selftests, full build, and h4pedant acceptance criteria verified against source.
- 2026-07-15 TASK_06 — driver, workers, cell execution, reconstruction, resume, integration run, full build, and h4pedant acceptance criteria verified against source.
- 2026-07-15 TASK_07 — report counts, quantiles, portfolio unions, unique solves, per-theory output, partial journals, fixture selftests, build, and h4pedant acceptance criteria verified against source.
