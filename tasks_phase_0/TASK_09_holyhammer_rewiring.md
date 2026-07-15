# TASK_09 — `holyHammer` rewiring onto the registry; delete shell
scripts

## Context

This task is part of Phase 0 of the HolyHammer–Sledgehammer parity
project (parent plan: `.agent-files/PLAN_sledgehammer_parity.md`).
The project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on a standing
whole-stdlib evaluation harness, decisively beating the 2019
baseline.  Phase 0 replaces the `provers/*.sh` shell-script era
with a declarative registry; this task is the user-visible
switchover of the interactive `hh` path.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Rewire `src/holyhammer/holyHammer.sml/.sig` onto `hhProver`
(plan §3.4, owner decision P0-3: string-keyed registry, clean
break); delete `provers/*.sh`; update READMEs and release notes.
Runs only after TASK_08 recorded baselines C/A.

## Steps

1. Read `PLAN_phase_0.md` §3.4 and P0-3; read `holyHammer.sml/.sig`
   and `hhReconstruct.sml` as they stand, plus the merged
   `hhProver` API.
2. Delete `datatype prover = Eprover | Z3 | Vampire` from
   `holyHammer.sig`; provers become registry name strings (`"e"`,
   `"vampire"`, `"zipperposition"`, `"z3"`).  Replace
   `launch_atp`/`exists_atp`/`npremises_of`/`name_of` with registry
   calls; premise counts come from `default_nfacts`.
3. `all_atps : string list ref` — validated against the registry on
   use; unknown name → error listing known provers.
4. Keep `parallel_call` race semantics as-is for the interactive
   path; the racing thread bodies now call `hhProver.run` and
   reconstruct from the result's `used_axioms`.  Delete
   `hhReconstruct.get_lemmas` / `read_lemmas` status/out-file
   protocol (replaced by in-memory `used_axioms`);
   `hh_reconstruct` (metis + `psMinimize`) itself is unchanged.
5. Signature stability: `hh`, `holyhammer`, `hh_fork`,
   `main_hh_lemmas` keep their signatures — the TacticToe hook
   (`tacticToe.import_hh` → `main_hh_lemmas`) must keep working
   unchanged.  Grep all in-tree users of the deleted identifiers
   (src/ and examples/) and fix them.
6. Timeout default stays 10 s (changing it now would confound the
   baseline-B vs Phase 1 measurement).
7. Delete `src/holyhammer/provers/*.sh`; keep the `*-legacy`
   registry entries (they die in Phase 1).  Update
   `provers/README` + `provers/.gitignore` for the version-dir
   layout; rewrite `src/holyhammer/README`: install =
   `tools/download-provers` or any binary on PATH; tested pins
   listed (§2 table of `PLAN_phase_0.md`).
8. Release-notes entry (find the current `doc/next-release.md` or
   equivalent) documenting the API break: prover datatype removed,
   string registry names, new env vars/config, download script.
9. No-prover UX: with discovery finding nothing, `hh` must print
   the actionable `tools/download-provers` hint (exit criterion 5)
   — add/keep a hermetic selftest for the message path if
   practical, else verify by hand with a scrubbed PATH/env and
   record how in the commit message.
10. Selftests: adjust existing holyhammer selftests; add one for
    `all_atps` validation errors.  Run an interactive smoke by
    hand: one `hh` call on a small goal with the pinned e binary.

## Acceptance criteria

- Zero shell scripts under `src/holyhammer/provers/` (exit
  criterion 1); no references to the deleted datatype anywhere in
  the tree.
- `hh` proves a small goal end-to-end (export → registry prover →
  `used_axioms` → metis reconstruction) on this machine.
- No-prover path prints the `tools/download-provers` hint.
- TacticToe (`src/tactictoe`) still compiles against the unchanged
  hook signatures.
- READMEs + release-notes entry updated.
- Build green: `bin/build -t --seq=tools/sequences/upto-parallel`;
  `tools/h4pedant` clean; no tabs/trailing whitespace; < 80 cols.

## Dependencies

- TASK_04 (runner), TASK_08 (baselines C/A recorded first — do not
  start before its journals are complete).

## Non-goals

- No options record / 30 s default, no slice scheduler (Phase 1).
- Z3's legacy TPTP entry stays semantically as-is (retired
  Phase 6).
- No HolSmt edits, ever (owner decision D3).
