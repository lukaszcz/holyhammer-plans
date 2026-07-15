# TASK_04 — `hhProver` part 2: runner, discovery, probe

## Context

This task is part of Phase 0 of the HolyHammer–Sledgehammer parity
project (parent plan: `.agent-files/PLAN_sledgehammer_parity.md`).
The project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on a standing
whole-stdlib evaluation harness, decisively beating the 2019
baseline (30.4 % proved / 28.4 % reconstructed).  Phase 0
(`.agent-files/PLAN_phase_0.md`) builds the foundation: evaluation
harness, declarative prover registry replacing shell scripts,
config/discovery, an installer script, and honest baseline runs.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Complete `src/holyhammer/hhProver` (second half of plan §3.3): the
external-process runner with a watchdog, executable discovery via
`hhConfig`, and version probing.

## Steps

1. Read `PLAN_phase_0.md` §3.3 (runner/discovery/probing bullets)
   and the TASK_03 code as merged.  In-tree precedents to read:
   `Unix.execute` use at
   `src/holyhammer/ProofTraceParser.sml:6` (or wherever the audit
   places it), and `src/AI/sml_inspection/smlTimeout.sml` for the
   `Timer`-polling style.
2. `find_exec : prover_config -> string option` — delegate to
   `hhConfig`'s discovery (config key → env var → PATH names →
   install dirs).
3. `probe : prover_config -> {path : string, version : string
   option, tested : bool} option` — runs `version_args`, parses via
   `parse_version`, prefix-matches against `tested_versions`; warns
   once per session on untested versions (still usable).  Probe
   results cached per session.
4. When no prover is found, the error message must name
   `tools/download-provers` (parity Phase 0 requirement — this is
   exit criterion 5's mechanism).
5. `run : prover_config -> run_request -> run_result`:
   - `Unix.execute (path, argv)` — holyhammer is poly-only, the
     `Unix` structure is available.  No shell, no `timeout(1)`, no
     grep/sed: all parsing in SML.
   - stdout read incrementally; watchdog via `Timer` polling kills
     the process with `Unix.kill … sigKILL` at `timeout + 2s`
     slack.  Prover-native limits (`--cpu-limit`, `-t`,
     `--timeout`) remain the first line of defense.
   - Full stdout saved to `debug_dir` when set; `output_file` in
     the result points at it (the overlord-style debug hook Phase 5
     formalizes).
   - Fill `run_result`: `szs` (via `parse_output`; `RunFailure` on
     crash/bad exec), `used_axioms`, wall `time`, `version` (from
     the cached probe).
   - Process-*group* kill is deliberately Phase 1: keep the
     interface free of single-process assumptions, but implement
     only per-process kill now.
6. Tests: hermetic selftests for anything testable without
   binaries (e.g. discovery via `hhConfig` fixtures).  Add
   probe-first self-skipping tests (`testutils` notice + skip when
   no binary found) that run one tiny problem end-to-end through
   `run` per installed prover — these will pass on this machine
   (pinned binaries installed) and skip in CI's normal build.

## Acceptance criteria

- `find_exec`, `probe`, `run` implemented as above; no stubs left.
- On this machine: a self-skipping smoke selftest proves a trivial
  TPTP problem through `run` for e, vampire, and zipperposition,
  and a timeout case returns `SzsTimeout`/`SzsResourceOut` (not a
  hang) with the watchdog as backstop.
- Missing-prover path produces an error naming
  `tools/download-provers`.
- Build green: `bin/build -t --seq=tools/sequences/upto-parallel`;
  `tools/h4pedant` clean; no tabs/trailing whitespace; < 80 cols.

## Dependencies

- TASK_03 (registry, parsers, types).

## Non-goals

- No process-group kill (Phase 1 `hhSchedule`).
- No changes to `holyHammer.sml` (TASK_09).
