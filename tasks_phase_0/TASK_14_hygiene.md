# TASK_14 — Hygiene: stale rebuild-excludes, `hhTptp` double-raise,
eval gitignore

## Context

This task is part of Phase 0 of the HolyHammer–Sledgehammer parity
project (parent plan: `.agent-files/PLAN_sledgehammer_parity.md`).
The project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on a standing
whole-stdlib evaluation harness.  These are small cleanups the
Phase 0 audit surfaced in the code this project is about to build
on.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Plan §7 item T11 (`PLAN_phase_0.md`): three independent hygiene
fixes.

## Steps

1. `tools-poly/rebuild-excludes.txt`: read it, identify the stale
   holyhammer-related lines, and understand what the file does
   (check `holmake-development` skill / `tools/Holmake` usage of
   it) before dropping them.  Drop only lines that are genuinely
   stale (referencing files/paths that no longer exist or no
   longer apply); if a line turns out not to be stale, leave it
   and note why.
2. `src/holyhammer/hhTptp.sml:32` double-`raise`: read the
   surrounding code; fix the redundant/shadowed `raise` so the
   intended exception behavior holds (verify the line number —
   the audit is from 2026-07-15; re-locate the defect if the file
   moved).
3. Gitignore `src/holyhammer/eval/` (harness experiment dirs —
   plan minor decision).  Check whether TASK_05 already added it;
   if so, just verify.  Prefer the local
   `src/holyhammer/.gitignore` if one exists, else the repo
   root's, matching existing convention.
4. Confirm nothing else depends on the removed excludes lines
   (grep `tools-poly`/`tools/Holmake` for the filename).

## Acceptance criteria

- Stale hh lines removed from `tools-poly/rebuild-excludes.txt`
  (or recorded as not-stale with justification).
- `hhTptp` double-`raise` fixed; `src/holyhammer` still compiles
  and its selftest passes.
- `src/holyhammer/eval/` ignored by git (`git check-ignore
  src/holyhammer/eval/x` succeeds).
- Build green: `bin/build -t --seq=tools/sequences/upto-parallel`;
  h4pedant clean; no tabs/trailing whitespace; < 80 cols.

## Dependencies

None (independent; safe to run first or in parallel).

## Non-goals

- No functional changes beyond the three items; resist adjacent
  refactoring.
