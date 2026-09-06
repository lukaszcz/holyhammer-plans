# Phase 3 task index

Source plan: `.agent-files/PLAN_phase_3.md` (work breakdown §8;
T2-T6 split here so each task fits one agent's 200k context).
Each task file is self-contained: shared Context section, read-first
list, scope, hermetic-test obligations, acceptance criteria.
Progress tracking: `PROGRESS.md` (same directory).

| task | file | plan ref | depends on |
|---|---|---|---|
| 01 | `TASK_01_hhstature.md` | T1 (§4.1) | — |
| 02 | `TASK_02_hhmepo_pconsts.md` | T2a (§4.2 repr/extraction) | — |
| 03 | `TASK_03_hhmepo_loop.md` | T2b (§4.2 loop/specials/rank) | 01, 02 |
| 04 | `TASK_04_hhlearn_nb.md` | T3a (§4.3 IDF/NB) | 01 |
| 05 | `TASK_05_hhlearn_mesh.md` | T3b (§4.3 mesh/dispatch/cache) | 03, 04 |
| 06 | `TASK_06_config_slice.md` | T4a (§4.4 config/slice, §4.7) | — |
| 07 | `TASK_07_schedule_holyhammer.md` | T4b (§4.4 schedule/holyHammer) | 05, 06 |
| 08 | `TASK_08_hheval_selectors.md` | T5a (§4.5 selectors/journal/report) | 07 |
| 09 | `TASK_09_hheval_derivation.md` | T5b (§4.5 fix/derivation/smoke) | 08 |
| 10 | `TASK_10_runs_preflight_derivation.md` | T6 runs P + A (§6) | 09 |
| 11 | `TASK_11_run_f30.md` | T6 run F30 (§6, P3-5) | 10 |
| 12 | `TASK_12_run_s30v5.md` | T6 certifies S30-v5 endurance, paired sample + K (§6, revised P3-4) | 11 |
| 13 | `TASK_13_exit_docs.md` | T6 reports/docs (§9) | 12 |

Parallelism: 01/02/06 can start immediately; 03 and 04 after their
deps; everything from 07 on is a chain (07 -> 08 -> 09 -> 10 -> 11 ->
12 -> 13).  Runs 10-11 are complete and represented by their accepted compact
certificates; superseded bulk runtime trees have been removed.  The stopped
TASK12 prefix retains exact restart/resume and atomic-continuity evidence;
their causes and statuses are unknown. Revised TASK12 uses a bounded paired
fold, exact worker-set/order validation, exhaustive runtime dependency closure,
and a 128-goal K with explicit pre-reset version resolution, fresh
fail-if-existing prime/replay roots, zero spawns in both post-reset passes,
and retained equal pre-prime/post-replay real-cache manifests.
