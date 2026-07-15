# TASK_07 — `hhEval` part 3: reports

## Context

This task is part of Phase 0 of the HolyHammer–Sledgehammer parity
project (parent plan: `.agent-files/PLAN_sledgehammer_parity.md`).
The project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on a standing
whole-stdlib evaluation harness, decisively beating the 2019
baseline (30.4 % proved / 28.4 % reconstructed).  Phase 0
(`.agent-files/PLAN_phase_0.md`) builds that harness, the prover
registry, config, an installer, and honest baseline runs whose
numbers the reports produced here will present.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

`hhEval.report : string -> unit` (plan §3.5 "Reports"): read all
journals of an experiment, write `<expdir>/report.md` +
`summary.json`.

## Steps

1. Read `PLAN_phase_0.md` §3.5 (Reports) and §5 (what the baseline
   reports must show — the report format must be able to express
   those tables).  Read the TASK_05 journal-parsing API as merged.
2. `report` computes, per condition: goals, attempted (intact
   deps), proved, proved-%, reconstructed, reconstructed-%, time
   quantiles (e.g. p50/p90/max of `t_prover` over proved cells).
3. Per-prover unique solves; portfolio-union rows (union of proved
   / reconstructed across the provers of a run — this subsumes the
   interactive first-success race and is why conditions run
   cell-by-cell); per-theory breakdown table.
4. `summary.json` carries the same numbers machine-readably (via
   `JSONPrinter`); `report.md` is the human table view (< 80 cols
   where practical).
5. Robustness: tolerate partial journals (in-progress experiments),
   `BrokenDeps`/error cells (counted as attempted-but-unproved or
   excluded per §3.5 semantics — attempted = intact deps), and
   nullable fields.
6. Hermetic selftests: run `report` over fixture journals (hand
   written, covering multiple conditions, provers, null fields,
   partial theories) and golden-check key `summary.json` numbers
   (counts, a union row, a unique-solves count).
7. Note: baseline reports get copied to `.agent-files/reports/` by
   TASK_08/TASK_11 — not this task's job.

## Acceptance criteria

- `report` produces `report.md` + `summary.json` from fixture
  journals with correct counts, percentages, quantiles, per-prover
  unique solves, portfolio-union rows, and a per-theory table —
  verified by hermetic golden selftests.
- Handles partial/error-bearing journals without crashing.
- Build green: `bin/build -t --seq=tools/sequences/upto-parallel`;
  `tools/h4pedant` clean; no tabs/trailing whitespace; < 80 cols.

## Dependencies

- TASK_05 (journal format and parsing).  Independent of TASK_06
  (works off journal files), but TASK_08 exercises them together.

## Non-goals

- No baseline runs (TASK_08/11) and no `.agent-files/reports/`
  writing.
- No plotting or HTML output.
