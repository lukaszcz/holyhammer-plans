# TASK_12 — Smoke suite + `hammer-smoke.yml` CI workflow

## Context

This task is part of Phase 0 of the HolyHammer–Sledgehammer parity
project (parent plan: `.agent-files/PLAN_sledgehammer_parity.md`).
The project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on a standing
whole-stdlib evaluation harness.  CI keeps the prover pipeline from
silently rotting: hermetic selftests guard parsers in every build,
and a dedicated smoke job (owner decision P0-5) exercises real
binaries end-to-end.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

A dozen-goal end-to-end smoke driver plus the
`.github/workflows/hammer-smoke.yml` workflow, per plan §6
(`PLAN_phase_0.md`), manual dispatch + weekly cron only (no PR
gating in Phase 0).

## Steps

1. Read `PLAN_phase_0.md` §6 (CI mechanics — spelled out because
   the `hol-dev` image lags the tested branch) and risk 6 in §9.
   Look at existing workflows under `.github/workflows/` for
   conventions and at how the `hol-dev` image tags are named
   (`ci-<sha>-stdknl`).
2. Smoke driver: a fixed list of ~a dozen goals run through
   `hhEval` (export → prove → reconstruct) against the installed
   provers; deterministic pass/fail (every goal must prove and
   reconstruct within generous timeouts); invocable as a script/CLI
   entry so CI and humans run the same thing.  Keep it in
   `src/holyhammer/` (e.g. alongside selftest) — pick idiomatic
   placement.
3. Workflow `hammer-smoke.yml`:
   - Triggers: `workflow_dispatch` + weekly `schedule` cron ONLY.
   - Pins a recorded `hol-dev` image tag (`ci-<sha>-stdknl`) in
     the workflow file — bumped deliberately, with a comment
     saying so and why (image is built per push to `develop`, so
     it lags the branch under test).
   - Steps: check out the branch inside the container; rebuild
     `src/holyhammer` (and its `src/AI` deps if touched) with
     `Holmake` against the image's built HOL; run
     `tools/download-provers --dest /tmp/provers` with a cache
     keyed on the pin-table hash; run the smoke driver and
     `selftest.exe`.
   - x86_64 Linux runner: this is the standing witness for exit
     criterion 2's x86_64 verification.
4. Verify what can be verified locally: the smoke driver runs
   green on this machine; the workflow YAML lints
   (`actionlint`/`yamllint` if available, else careful review).
   If the repo's CI setup permits a manual dispatch test from this
   branch, do it and record the run URL; if not (workflow files on
   non-default branches often can't be dispatched), record that
   limitation explicitly in the commit/PR message — do not claim
   CI-verified.
5. Style: workflow < 80 cols where practical; no tabs; smoke
   driver follows repo SML/test conventions.

## Acceptance criteria

- Smoke driver: green end-to-end locally against the pinned
  provers; a deliberately broken prover path makes it fail (spot
  check, not committed).
- `hammer-smoke.yml` committed with pinned image tag + rationale
  comment, dispatch+cron triggers only, download cache keyed on
  pin-table hash.
- Verification status (local green; CI-dispatch tested or the
  limitation recorded) stated honestly.
- Build green: `bin/build -t --seq=tools/sequences/upto-parallel`;
  h4pedant clean.

## Dependencies

- TASK_09 (rewired pipeline), TASK_10 (`tools/download-provers`).

## Non-goals

- No PR path-gating (added later, once the rebuild-in-container
  cost is proven).
- No image-build changes to the `hol-dev` pipeline.
