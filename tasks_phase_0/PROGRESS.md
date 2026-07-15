# Phase 0 progress

## 1. Task status

- TASK_01 `JSONPrinter` — unblocked (not started)
- TASK_02 `hhConfig` — unblocked (not started)
- TASK_03 `hhProver` registry/parsers — blocked (needs 02)
- TASK_04 `hhProver` runner/probe — blocked (needs 03)
- TASK_05 `hhEval` corpus/journal — blocked (needs 01, 03)
- TASK_06 `hhEval` driver/workers — blocked (needs 04, 05)
- TASK_07 `hhEval` reports — blocked (needs 05)
- TASK_08 Baselines C+A — blocked (needs 06, 07)
- TASK_09 `holyHammer` rewiring — blocked (needs 04, 08)
- TASK_10 `download-provers` — unblocked (not started)
- TASK_11 Baseline B + exit reports — blocked (needs 08, 09)
- TASK_12 Smoke suite + CI — blocked (needs 09, 10)
- TASK_13 HolSmt request — unblocked (not started)
- TASK_14 Hygiene — unblocked (in progress: eval/ is already ignored; other fixes remain)

## 2. Next unblocked task

TASK_01 (also ready: 02, 10, 13, 14).

## 3. Completion log

Append exactly ONE line per task as it lands:
`- YYYY-MM-DD TASK_NN — <one-line outcome>`.  Keep it to one line;
details belong in the task file or commit message.

(none yet)
