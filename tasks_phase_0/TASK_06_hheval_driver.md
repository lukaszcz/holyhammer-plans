# TASK_06 — `hhEval` part 2: driver, workers, cell execution,
reconstruction

## Context

This task is part of Phase 0 of the HolyHammer–Sledgehammer parity
project (parent plan: `.agent-files/PLAN_sledgehammer_parity.md`).
The project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on a standing
whole-stdlib evaluation harness, decisively beating the 2019
baseline (30.4 % proved / 28.4 % reconstructed).  Phase 0
(`.agent-files/PLAN_phase_0.md`) builds that standing harness, the
prover registry, config, an installer, and honest baseline runs.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Complete the `hhEval` execution path (plan §3.5, owner decision
P0-1 — per-theory workers): the parallel driver, generated
per-theory worker scripts, per-cell evaluation (export → prove via
`hhProver.run` → optional metis reconstruction), resume, and
deletion of the superseded `hh_pb_eval_*` code.

## Steps

1. Read `PLAN_phase_0.md` §3.5 (driver/workers, reconstruction
   cells, resume) and the in-tree patterns it names:
   `src/AI/sml_inspection/smlExecScripts.sml` (`exec_script`,
   `buildheap_options`), `smlParallel.parapp_queue`, and
   `tttEval.run_evalscript_thyl` /
   `write_evalscript` in `src/tactictoe/` as the structural model.
   Read the TASK_05 `hhEval` code as merged.
2. `run_eval : {expname : string, ncore : int, thyl : string list,
   conditions : condition list} -> unit`:
   - Driver writes the run header, then one generated script per
     theory: `load "<thy>Theory"; load "hhEval";` + reflected
     settings + `hhEval.eval_thy <expdir> <thy>`.
   - `parapp_queue ncore` over `exec_script`-style buildheap
     invocations; worker stdout to `<expdir>/out/`; worker
     memory/heap flags via `buildheap_options`.
   - Prover parallelism inside a cell is 1 (one external process
     at a time per worker): total load = `ncore` provers.
3. `eval_thy`: for each theorem of the theory × each condition,
   sequentially:
   - Bushy: premises = `intactdep_of_thm` (broken deps journaled
     as `szs = "BrokenDeps"`, skipped, never silent).
   - Chainy: pool = theorems proved before the goal
     (`hhExportLib.chainy_dep` order); selector `Deps` or
     `Knn k` (`thmknn_wdep`).
   - Export via the existing FOF path (`fof_export_pb` naming),
     run via `hhProver.run`, journal the cell (flush per line).
   - `reconstruct = true`: replay `mk_metis_call` on `axioms_used`
     under the current 1 s limits via the existing
     `hh_reconstruct` (unchanged in Phase 0), recording
     method/time/minimized `stac`.
   - Errors (unloadable theory, export failure, prover crash) are
     journaled per cell/theory, never silent.
4. Resume: worker reads its theory's journal, skips completed
   `(goal_id, cond)` pairs; driver skips theories whose journals
   are complete.  Re-running a finished experiment is a no-op.
5. Delete `hh_pb_eval_*` (the old evaluation entry points) from
   `holyHammer.sml`/wherever they live, per §3.5 "replacing
   `hh_pb_eval_*` (which is deleted)" — but do NOT otherwise touch
   the interactive `hh` path or the prover datatype (TASK_09).
   If deletion would cascade into the datatype removal, leave the
   old code compiling and dead, and note it for TASK_09.
6. Selftests: hermetic where possible (script-generation golden
   text, resume no-op on fixture journals).  Add a self-skipping
   integration test (probe first): `run_eval` on 1–2 tiny theories
   × one bushy/Deps/e condition with `--sample`, checking journal
   validity and resume no-op.  Verify by hand on this machine.

## Acceptance criteria

- `run_eval` works end-to-end on this machine: a small run over
  2 theories with e (pinned binary installed) produces valid
  journals, a run header, and resumes as a no-op when re-invoked.
- Interrupting a run (kill mid-theory) and re-running loses at
  most in-flight cells; completed cells are not re-run.
- `hh_pb_eval_*` gone (or dead + flagged for TASK_09 with a note
  in the PR/commit message).
- Build green: `bin/build -t --seq=tools/sequences/upto-parallel`;
  `tools/h4pedant` clean; no tabs/trailing whitespace; < 80 cols.

## Dependencies

- TASK_04 (`hhProver.run`), TASK_05 (`hhEval` part 1).

## Non-goals

- No report generation (TASK_07).
- No changes to interactive `hh` / `holyHammer.sig` (TASK_09).
- No slice scheduling, no 30 s default (Phase 1).
