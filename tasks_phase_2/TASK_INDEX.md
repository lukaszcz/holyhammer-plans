# Phase 2 task index

Phase plan: `.agent-files/PLAN_phase_2.md` (owner decisions
P2-1…P2-5; module designs §4; measurement §6; exit criteria §9).
Plan §8's breakdown T1–T8 maps onto 13 tasks: T5 (`hhProblemGen`,
size L) is split along its pass structure into front end (passes
1–5), encoding back end (passes 6–8), and emit (passes 9–11 +
goldens); T7 into journal v3 + slices/smoke; T8 into preflight +
baseline run + gate/reports — so each task fits a single agent's
200k context window.

| task | title | plan | size | depends on |
|---|---|---|---|---|
| [TASK_01](TASK_01_hhtptpproblem.md) | `hhTptpProblem` AST + printers | §4.1 (T1) | M | — |
| [TASK_02](TASK_02_hhtypeenc.md) | `hhTypeEnc` grammar/adjust/monotonicity | §4.2 (T2) | M | 01 |
| [TASK_03](TASK_03_hhlamtrans.md) | `hhLamTrans` four lambda modes | §4.3 (T3) | M | — |
| [TASK_04](TASK_04_hhmonomorph.md) | `hhMonomorph` bounded monomorphization | §4.4 (T4) | M | — |
| [TASK_05](TASK_05_hhproblemgen_front.md) | `hhProblemGen` passes 1–5 | §4.5 (T5a) | M | 01, 02, 03, 04 |
| [TASK_06](TASK_06_hhproblemgen_encode.md) | `hhProblemGen` passes 6–8 | §4.5 (T5b) | M | 05 |
| [TASK_07](TASK_07_hhproblemgen_emit.md) | `hhProblemGen` passes 9–11 + goldens | §4.5 (T5c) | M | 06 |
| [TASK_08](TASK_08_wiring.md) | Wiring + `hhTptp` deletion | §4.6 (T6) | M | 07 |
| [TASK_09](TASK_09_hheval_journal_v3.md) | `hhEval` journal v3 + HO classifier | §4.8 (T7a) | S | — |
| [TASK_10](TASK_10_slices_smoke.md) | Slice tables + smoke + soundness | §4.7, §7 (T7b) | M | 08, 09 |
| [TASK_11](TASK_11_preflight.md) | Preflight P + schedule report scaffold | §6 (T8a) | S (compute) | 10 |
| [TASK_12](TASK_12_s30v2_fresh.md) | Full-corpus S30-v2-fresh baseline | §6 (T8b) | M (compute) | 11 |
| [TASK_13](TASK_13_gate_runs_reports.md) | Gate S30-v3 + K + exit reports | §6, §9 (T8c) | M (compute) | 12 |

Parallelism: 01, 03, 04 and 09 are independent starting points;
02 follows 01; 05 joins 01–04; 06–08 are sequential on the
generator; 10 joins 08+09; 11–13 are strictly sequential compute
(plan §6: runs P, S30-v2-fresh, S30-v3, K in order).
TASK_10 is the first task that runs prover binaries; TASK_01–09
are hermetic.  Every code task ends with
`bin/build -t --seq=tools/sequences/upto-parallel` green and
`tools/h4pedant` clean.
