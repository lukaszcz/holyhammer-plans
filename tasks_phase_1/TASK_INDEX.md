# Phase 1 task index

Phase plan: `.agent-files/PLAN_phase_1.md` (owner decisions
P1-1…P1-5; module designs §3; measurement §5; exit criteria §8).
Plan §7's breakdown T1–T8 maps onto 12 tasks: T5 is split into
executor core + hermetic test suite, T7 into schema v2 + worker/
report, T8 into preflight + gate runs + aux runs/reports, so each
task fits a single agent's 200k context window.

| task | title | plan | size | depends on |
|---|---|---|---|---|
| [TASK_01](TASK_01_hhconfig_options.md) | `hhConfig` options layer | §3.1 (T1) | M | — |
| [TASK_02](TASK_02_hhprover_async.md) | `hhProver` async Posix runner | §3.2 (T2) | M | — |
| [TASK_03](TASK_03_hhslice.md) | `hhSlice` tables/rotation/schedule | §3.3 (T3) | S | 01 |
| [TASK_04](TASK_04_hhcache.md) | `hhCache` result cache | §3.4 (T4) | S | 01 |
| [TASK_05](TASK_05_hhschedule_core.md) | `hhSchedule` executor core | §3.5 (T5a) | M | 02, 03, 04 |
| [TASK_06](TASK_06_hhschedule_selftests.md) | `hhSchedule` hermetic selftests | §3.5 (T5b) | S | 02, 05 |
| [TASK_07](TASK_07_holyhammer_rewiring.md) | `holyHammer` rewiring + deletions | §3.6 (T6) | M | 05 |
| [TASK_08](TASK_08_hheval_journal_v2.md) | `hhEval` condition/journal v2 | §3.7 (T7a) | S | — |
| [TASK_09](TASK_09_hheval_sched_worker.md) | `hhEval` Sched worker/report/smoke | §3.7 (T7b) | M | 05, 08 |
| [TASK_10](TASK_10_preflight.md) | Preflight sample run | §5 (T8a) | S (compute) | 06, 07, 09 |
| [TASK_11](TASK_11_gate_runs.md) | Corrected gates B30/S30 + B10/S10 | §5 (T8b) | M (compute) | 10 |
| [TASK_12](TASK_12_aux_runs_reports.md) | Runs M/K + reports + exit check | §5, §8 (T8c) | M (compute) | 11 |

Parallelism: 01, 02 and 08 are independent starting points; 03/04
fan out after 01; 05 joins 02+03+04; 07 and 09 can proceed in
parallel after 05 (+08 for 09).  10–12 are sequential compute.
TASK_11 first reproduces each B baseline, then runs an
eight-slice/full-time S row; the 10-second pair is conditional on the
S30-v2 non-regression pass.
Every task ends with `bin/build -t --seq=tools/sequences/upto-parallel`
green and `tools/h4pedant` clean.
