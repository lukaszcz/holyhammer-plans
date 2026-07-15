# Phase 0 task index

Source plan: `.agent-files/PLAN_phase_0.md` (parent:
`PLAN_sledgehammer_parity.md`).  Plan work-items T3 and T4 are each
split (T3 → TASK_03/04; T4 → TASK_05/06/07) so every task fits a
single agent's 200k context window.  Track status in
`PROGRESS.md`, not here.

| task | title | plan item | depends on |
|---|---|---|---|
| [TASK_01](TASK_01_json_printer.md) | `JSONPrinter` in `src/portableML/json` | T1 | — |
| [TASK_02](TASK_02_hhconfig.md) | `hhConfig`: config & discovery | T2 | — |
| [TASK_03](TASK_03_hhprover_registry.md) | `hhProver` 1/2: registry, parsers, test-data | T3 | 02 |
| [TASK_04](TASK_04_hhprover_runner.md) | `hhProver` 2/2: runner, discovery, probe | T3 | 03 |
| [TASK_05](TASK_05_hheval_corpus_journal.md) | `hhEval` 1/3: corpus, journal, resume | T4 | 01, 03 |
| [TASK_06](TASK_06_hheval_driver.md) | `hhEval` 2/3: driver, workers, recon | T4 | 04, 05 |
| [TASK_07](TASK_07_hheval_report.md) | `hhEval` 3/3: reports | T4 | 05 |
| [TASK_08](TASK_08_baselines_c_a.md) | Baseline runs C and A; draft report | T5 | 06, 07 |
| [TASK_09](TASK_09_holyhammer_rewiring.md) | `holyHammer` rewiring; delete scripts | T6 | 04, 08 |
| [TASK_10](TASK_10_download_provers.md) | `tools/download-provers` | T7 | — |
| [TASK_11](TASK_11_baseline_b_exit.md) | Baseline run B; baseline + exit reports | T8 | 08, 09 |
| [TASK_12](TASK_12_smoke_ci.md) | Smoke suite + `hammer-smoke.yml` CI | T9 | 09, 10 |
| [TASK_13](TASK_13_holsmt_request.md) | HolSmt coordination request (C1–C5) | T10 | — |
| [TASK_14](TASK_14_hygiene.md) | Hygiene: excludes, double-raise, gitignore | T11 | — |

Ordering notes (from the plan):

- TASK_08 (baselines C/A) must complete **before** TASK_09 deletes
  the legacy path — the `*-legacy` registry entries measure the old
  invocations while the pipeline is still intact.
- TASK_01/02/10/13/14 are independent starters; 10/13/14 can run in
  parallel with anything.
- TASK_08 and TASK_11 are compute-heavy (hours of wall clock);
  everything else is normal development.
