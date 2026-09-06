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
- Report the measurement evidence (§6): the full-corpus F30 core gate
  passes for both Vampire/96 and E/128; the owner accepts the investigated
  Vampire seen-shape criterion (a) failure.  S30-v5 is an exact paired
  3,000-goal sample with uncertainty, not a full-corpus measurement.  The
  16-anchor prefix remains premise- and command-equivalent to Phase 2 by a
  prover-free full-corpus derivation.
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
  digests (A, F30, sampled S30-v5, K), seen/fresh shape discussion,
  and the explicit owner-accepted Vampire criterion (a) failure
  (`2,726 < 2,834`) alongside the passing core F30 gate.  Include the
  paired S30 deltas and confidence intervals, uncertainty and frame
  limits, every loss investigation, sampled per-slice contribution
  table, recorded deltas vs Isabelle (P3-1..P3-3, §4.2/§4.6
  exclusions), and open Phase 8 seeds.  State that full-corpus
  S30-v5 totals were not measured and cannot be claimed.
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
5. The exit conclusion distinguishes the passing full-corpus F30 core
   gate, the owner-accepted Vampire seen-shape failure, and sampled S30-v5
   uncertainty.  It contains no S30-v5 full-corpus total or extrapolation.
6. TASK12 citations use the remediated semantic verifier and terminal
   certificates: deterministic atom-to-journal bindings, full systemd
   invocation/resource records, the two exact restart/resume events and
   atomic continuity (with causes and statuses stated as unknown), exact
   K cache decomposition, retained producing scripts, genuinely fresh
   fail-if-existing prime/replay roots, explicit pre-reset version resolution,
   equal canonical pre-prime/post-replay cache snapshots and zero-spawn
   post-reset prime and replay passes, both cleaned state roots, actual worker
   order with exact partition-set validation, output-local atomic certificate
   publication, and the executable equivalent-runtime provenance disclaimer.
   Sampled appended-slice contribution citations use exact full schedule keys,
   are invariant to journal slice-row order, and explain that per-slice/filter
   exclusive counts overlap rather than representing distinct goals.
   It cites the commit/allowed-diff, target-theory, compiled dependency, heap,
   prover, and host-runtime closure. Superseded TASK12 certificate hashes must
   not remain.
