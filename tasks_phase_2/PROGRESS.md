# Phase 2 progress

## Task status

- TASK_01 `hhTptpProblem` AST + printers — done
- TASK_02 `hhTypeEnc` — done
- TASK_03 `hhLamTrans` — done
- TASK_04 `hhMonomorph` — done
- TASK_05 `hhProblemGen` passes 1–5 — done
- TASK_06 `hhProblemGen` passes 6–8 — done
- TASK_07 `hhProblemGen` passes 9–11 — done
- TASK_08 Wiring + `hhTptp` deletion — done
- TASK_09 `hhEval` journal v3 + HO classifier — done
- TASK_10 Slice tables + smoke + soundness — done
- TASK_11 Preflight P — unblocked (not started)
- TASK_12 S30-v2-fresh baseline — blocked (needs 11)
- TASK_13 Gate S30-v3 + K + reports — blocked (needs 12)

## Next unblocked task

TASK_11 (`TASK_11_preflight.md`)

## Completion log (one line per task as each task lands)

- 2026-08-04 TASK_01 — Added TPTP AST/printers and hermetic goldens; build and h4pedant pass.
- 2026-08-04 TASK_02 — Added type-encoding grammar, adjustment, and monotonicity; tests, build, and h4pedant pass.
- 2026-08-04 TASK_03 — Added four lambda modes and parser-safe combinators; tests, build, and h4pedant pass.
- 2026-08-04 TASK_04 — Added bounded deterministic term monomorphization; tests, build, and h4pedant pass.
- 2026-08-04 TASK_05 — Added hhProblemGen front passes 1–5; tests, build, and h4pedant pass.
- 2026-08-04 TASK_06 — Added hhProblemGen encoding passes 6–8; tests, build, and h4pedant pass.
- 2026-08-04 TASK_07 — Added hhProblemGen emission passes 9–11, goldens, and parse-back; tests, build, and h4pedant pass.
- 2026-08-04 TASK_08 — Wired format triples and deleted hhTptp; tests, build, and h4pedant pass.
- 2026-08-04 TASK_09 — Added journal v3, HO metrics, and classifier; tests, build, and h4pedant pass.
- 2026-08-04 TASK_10 — Added the frozen 16-slice schedule, pinned format/reconstruction smoke, all-row cardinality soundness smoke, substitutions, recordings, replay tests, build, and h4pedant.
