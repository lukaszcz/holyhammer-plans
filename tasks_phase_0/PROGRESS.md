# Phase 0 progress

## 1. Task status

- TASK_01 `JSONPrinter` — done
- TASK_02 `hhConfig` — done
- TASK_03 `hhProver` registry/parsers — done
- TASK_04 `hhProver` runner/probe — done
- TASK_05 `hhEval` corpus/journal — done
- TASK_06 `hhEval` driver/workers — done
- TASK_07 `hhEval` reports — done
- TASK_08 Baselines C+A — done
- TASK_09 `holyHammer` rewiring — done (reverified against current sources; no acceptance criteria missing)
- TASK_10 `download-provers` — unblocked (in progress: installer landed; `--list` verified; fresh-install verification is pending because component downloads are blocked by this environment)
- TASK_11 Baseline B + exit reports — unblocked (not started)
- TASK_12 Smoke suite + CI — blocked (needs 10)
- TASK_13 HolSmt request — unblocked (not started)
- TASK_14 Hygiene — unblocked (in progress: eval/ is ignored; stale excludes and double-raise remain, rechecked)

## 2. Next unblocked task

TASK_10_download_provers.md.

## 3. Completion log

- 2026-07-15 TASK_01 — JSONPrinter implementation and acceptance criteria verified against source, selftests, build, and h4pedant.
- 2026-07-15 TASK_02 — hhConfig implementation and acceptance criteria verified against source, selftests, build, and h4pedant.
- 2026-07-15 TASK_04 — runner, discovery, probe, hermetic tests, installed-prover smoke tests, build, and h4pedant acceptance criteria verified against source.
- 2026-07-15 TASK_03 — registry, built-in entries, command builders, parsers, recordings, hermetic tests, build, and h4pedant acceptance criteria verified against source.
- 2026-07-15 TASK_05 — corpus coverage, journal, run headers, resume, sampling, hermetic selftests, full build, and h4pedant acceptance criteria verified against source.
- 2026-07-15 TASK_06 — driver, workers, cell execution, reconstruction, resume, integration run, full build, and h4pedant acceptance criteria verified against source.
- 2026-07-15 TASK_07 — report counts, quantiles, portfolio unions, unique solves, per-theory output, partial journals, fixture selftests, build, and h4pedant acceptance criteria verified against source.
- 2026-07-16 TASK_08 — corrected/tested the harness, integrated Z3 TPTP, completed and resume-validated full C (24,721 cells) and A (74,163 cells), and verified reports, provenance, and sample=1 headers against source.
- 2026-07-17 TASK_09 — registry rewiring, shell-script deletion, used-axiom reconstruction, no-prover UX, TacticToe compatibility, documentation, build, and h4pedant acceptance criteria reverified against source; no missing criteria; build and h4pedant passed.
