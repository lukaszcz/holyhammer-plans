# TASK_07 — `holyHammer` rewiring onto the scheduler

## Context

This task is part of Phase 1 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_1.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  Phase 1 builds the scheduler core; this
task makes it the *only* execution path — the old whole-prover
race is deleted.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Edit `src/holyhammer/holyHammer.sml/.sig` per plan §3.6: route
`main_hh` through `hhSchedule.run`, delete the race machinery and
scattered refs, finalize the `set_timeout` alias, delete legacy
registry entries, update README and release notes.

## Steps

1. Read plan §3.6 (and P1-3) and the current `holyHammer.sml/.sig`
   plus `tacticToe.sml`'s `import_hh` usage (do **not** edit
   tacticToe).
2. `main_hh`: build thmdata once, rank premises once with
   `thmknn_wdep` at `n = max nfacts` over the schedule
   (`filter = "none"` ⇒ all premises in dependency order), call
   `hhSchedule.run` with `max_proofs = 1` (P1-3: first *verified*
   suggestion returns; remaining slices cancelled), take the
   first suggestion's tactic.  `hh_pb` keeps its signature and
   restricts `options.provers` to `wanted_atps`.  `hh`,
   `holyhammer`, `hh_fork`, `hh_goal` signatures unchanged.
3. `main_hh_lemmas` (TacticToe hook): return
   `SOME (#lemmas suggestion)` from the same call — same
   minimized-lemma semantics as today, via the structured result
   instead of `lemmas_glob`.
4. Delete: `parallel_call`, `race_lemmas`, `lemmas_glob`,
   `atp_ref`, `timeout_glob`, `premise_selection_flag`,
   `all_atps`, `export_to_atp`/`fof_dir` per-prover dirs (the
   scheduler owns export), `eval_flag`/`eval_thy`.  `set_timeout`
   stays as a pure `hh_set ("timeout", …)` alias (drop the
   TASK_01 transitional `timeout_glob` write).
   `premise_selection_flag := false` users are pointed at
   `hh_set ("filter", "none")` in the release notes.
5. Delete the `e-legacy`/`vampire-legacy` registry entries from
   `hhProver` (their Phase 0 baseline purpose is served).  `z3`
   stays callable, schedule-less.
6. Failure path (pre-Phase 5 minimum): if the schedule ends with
   ATP successes but zero verified suggestions, the error lists
   each unverified premise set and its prover, plus the
   problem/output file locations when `debug_dir` is set — never
   a silent loss.  If no ATP succeeded, today's error stands.
7. README + release notes (`doc/next-release.md` or the repo's
   convention — check): new options surface (`hh_set`,
   `hh_params`), deleted refs and their replacements, 30 s
   default timeout, legacy registry entries removed,
   `set_timeout` deprecation.
8. Selftests: `main_hh_lemmas`/TacticToe hook exercised on the
   new API (exit criterion 5) — hermetic via fixture provers;
   grep-level check that no consumer of the deleted identifiers
   remains anywhere in the tree.

## Acceptance criteria

- `hh`/`holyhammer`/`hh_fork`/`hh_goal`/`hh_pb` compile with
  unchanged signatures; interactive path uses `max_proofs = 1`.
- All identifiers in step 4 are gone from the tree (grep clean);
  `e-legacy`/`vampire-legacy` gone; zero consumers of the old
  race path remain.
- TacticToe hook selftest green; failure-path message implemented.
- README + release notes updated.
- `bin/build -t --seq=tools/sequences/upto-parallel` green
  (includes tactictoe compiling); `tools/h4pedant` clean.

## Dependencies

TASK_05 (scheduler; hence TASK_01–04).  TASK_06 recommended first
(executor certified) but not strictly required.
