# TASK_13 — Exit report, docs, and exit-criteria audit

Plan §9 (exit criteria), §6 (reports); tail of work-breakdown T6.
Depends on: TASK_12.  Unblocks: nothing (phase exit).

## Context

This task is one step of Phase 3 of the HolyHammer sledgehammer-parity
project.  Plan: `.agent-files/PLAN_phase_3.md` (read it; section
numbers below refer to it).  Parent plan:
`.agent-files/PLAN_sledgehammer_parity.md` §7.  Ultimate goals of the
whole Phase 3 plan:

- Port Isabelle's premise-selection ensemble into `src/holyhammer/`:
  stature flags (`hhStature`), the MePo relevance filter (`hhMePo`),
  and a learner leg — sparse naive Bayes + the existing kNN, meshed —
  plus the MeSh combination and filter dispatch (`hhLearn`), with
  every Isabelle constant ported verbatim (re-tuning is Phase 8).
- Make `filter` a live per-slice parameter
  (`knn`/`mepo`/`mash`/`mesh`/`none`) wired through
  `hhConfig`/`hhSlice`/`hhSchedule`/`holyHammer`/`hhEval`, with a
  24-slice schedule = the 16 frozen Phase 2 anchor slices + 8 new
  ensemble slices (§4.7).
- Pass the measurement gates (§6): F30 — mesh ≥ each single filter on
  proved and reconstructed counts for both Vampire/96 and E/128 — and
  S30-v5 ≥ Phase 2 S30-v3 (13,198 proved / 11,155 reconstructed),
  with the 16-anchor prefix proved premise- and command-equivalent to
  Phase 2 by a prover-free paired derivation.
- Invariants: zero edits under `src/AI/machine_learning/`; the `knn`
  filter and all 16 anchor slices byte-/premise-equivalent to
  Phase 2; TacticToe's `main_hh_lemmas` contract unchanged; hermetic
  selftests (no prover binaries); `bin/build -t
  --seq=tools/sequences/upto-parallel` green; `tools/h4pedant` clean
  (no tabs, no trailing whitespace, < 80 columns).

Any work done in this task must be a step toward these goals — but
the ultimate plan goals are NOT this task's acceptance criteria.
This task is done when its own Acceptance section holds.

## Read first

- `.agent-files/PLAN_phase_3.md` §5, §9; `PHASE3_SCHEDULE.md`;
  `PHASE2_EXIT.md` (format precedent); `src/holyhammer/README`
  (or equivalent existing docs) and release-notes conventions
  (`doc/next-release.md` or as the repo does it).

## Scope

- Write `.agent-files/reports/PHASE3_EXIT.md`: gate numbers and
  digests (A, F30, S30-v5, K), seen/fresh shape discussion incl.
  any (b)-violation investigation, recorded deltas vs Isabelle
  (P3-1..P3-3, §4.2/§4.6 exclusions), per-slice contribution
  table, open Phase 8 seeds.
- Update user-facing docs: `src/holyhammer` README/help text for
  the new `filter` vocabulary and defaults; release notes entry.
  Do NOT reference `.agent-files/` paths in committed docs — fold
  any needed substance inline.
- Audit every §9 exit criterion (1-7) explicitly, with evidence
  pointers (test names, journal digests, `git diff --stat --
  src/AI/machine_learning` empty, h4pedant run, build green).
  Re-run `bin/build -t --seq=tools/sequences/upto-parallel` and
  the holyhammer selftest at the final tree.

## Acceptance

1. `PHASE3_EXIT.md` checked into `.agent-files/reports/` with all
   listed content.
2. README + release notes updated; no `.agent-files` references
   in committed files.
3. A §9 criteria checklist in `PHASE3_EXIT.md`, each item with
   concrete evidence; any unmet item explicitly flagged for the
   owner rather than glossed.
4. Final build + selftests green; h4pedant clean.
