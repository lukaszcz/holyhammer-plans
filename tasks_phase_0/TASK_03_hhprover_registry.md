# TASK_03 — `hhProver` part 1: registry, command builders, output
parsers, test-data recordings

## Context

This task is part of Phase 0 of the HolyHammer–Sledgehammer parity
project (parent plan: `.agent-files/PLAN_sledgehammer_parity.md`).
The project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on a standing
whole-stdlib evaluation harness, decisively beating the 2019
baseline (30.4 % proved / 28.4 % reconstructed).  Phase 0
(`.agent-files/PLAN_phase_0.md`) builds the foundation: evaluation
harness, declarative prover registry replacing the `provers/*.sh`
shell scripts, config/discovery, an installer script, and honest
baseline runs.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

New module `src/holyhammer/hhProver.sml` + `.sig`: the declarative
prover registry with types, built-in entries, command builders, and
SZS/TSTP output parsers — plus the recorded-output test corpus in
`src/holyhammer/test-data/` and hermetic selftests.  This is the
first half of plan §3.3 (`PLAN_phase_0.md`); the process runner and
probe/discovery land in TASK_04 (leave `run`/`probe`/`find_exec`
unimplemented or stubbed with a clear `raise` — the .sig may declare
them if that avoids churn, but do not fake behavior).

## Steps

1. Read `PLAN_phase_0.md` §2 (verified invocations, pins) and §3.3
   in full.  Skim `.agent-files/sources/sledgehammer_atp_systems.ML`
   (the reference design, esp. `atp_config` and
   `known_szs_failures`) and
   `.agent-files/research/prover-versions-and-binaries.md` for the
   verified output formats/drift.
2. Define the types exactly as plan §3.3: `datatype szs`
   (`SzsTheorem | SzsCounterSat | SzsSatisfiable | SzsGaveUp |
   SzsTimeout | SzsResourceOut | SzsInappropriate |
   SzsUnknown of string | RunFailure of string`), `run_request`,
   `run_result`, `prover_config` (fields: `name`, `exec_names`,
   `env_var`, `version_args`, `parse_version`, `tested_versions`,
   `formats` (Phase 0: `["fof"]`), `mk_command`, `parse_output`,
   `default_nfacts`, `slices : unit -> slice list` (single
   legacy-equivalent entry now; Phase 1 consumes it), `legacy`).
3. Registry API: `all : unit -> prover_config list`,
   `lookup : string -> prover_config option`,
   `register : prover_config -> unit` (error on duplicate name),
   `default_provers : unit -> string list` (found + non-legacy;
   "found" needs discovery — if TASK_04 isn't merged yet, factor so
   the found-filter plugs in cleanly).
4. Built-in entries with the §2 verified modern invocations:
   - `e`: `--auto-schedule --tstp-in --tstp-out -s --cpu-limit=<t>
     --proof-object=1 <file>`; exec names `["eprover-ho",
     "eprover"]`; parser must skip `#`-comment scheduler chatter.
   - `vampire`: `--mode portfolio --schedule casc --input_syntax
     tptp --proof tptp --output_axiom_names on -t <t>
     --input_file <file>`; status line form
     `% SZS status X for <name>`.
   - `zipperposition`: `--input tptp --output tptp --timeout <t>
     <file>`; quoted filename in status line; `ResourceOut` ≈
     timeout.
   - `z3` legacy TPTP entry reproducing `provers/z3.sh` flags,
     `legacy = true`.
   - `e-legacy` / `vampire-legacy` reproducing the old shell
     scripts' flags (read `src/holyhammer/provers/*.sh`; map the
     one drifted alias `--tptp3-in` → `--tstp-in`), `legacy =
     true`.  These serve baseline Run A and die in Phase 1.
5. Output parsers: shared `szs_of_line` (map the SZS word set of
   `sledgehammer_atp_systems.ML`'s `known_szs_failures`) and
   `axioms_from_tstp` (collect `file('<path>', <name>)` names from
   proof lines; unescape and strip the `thm.` prefix — the exact
   inverse of `fof_export_pb` naming in `hhExportFof`/`hhTranslate`;
   check the audit for where escaping lives).  Per-prover quirks per
   §2.
6. Capture test-data recordings: the pinned binaries are installed
   on this machine (`~/.local/bin` → `~/.hol4/hammer/provers/…`).
   Run each of e/vampire/zipperposition on small hand-written TPTP
   problems to record raw stdout for: success (Theorem), timeout,
   gave-up, counter-satisfiable, and (for E) `#`-chatter.  Save as
   plain text, one file per case per prover, in
   `src/holyhammer/test-data/` (~5 cases × 3 provers, kept small).
7. Hermetic selftests in `src/holyhammer/selftest.sml`: parse every
   recording and check the expected `szs` + `used_axioms`;
   version-string parsing on recorded `--version` output;
   command-builder golden argv lists.  No binaries needed at test
   time.
8. Holmakefile updated.

## Acceptance criteria

- Types and registry API compile as specified; six built-in entries
  present (`e`, `vampire`, `zipperposition`, `z3`, `e-legacy`,
  `vampire-legacy`).
- `src/holyhammer/test-data/` contains recordings for the case
  matrix above, captured from the pinned binaries.
- Selftests parse all recordings hermetically and pass; golden argv
  tests for each entry's `mk_command`.
- Build green: `bin/build -t --seq=tools/sequences/upto-parallel`;
  `tools/h4pedant` clean; no tabs/trailing whitespace; < 80 cols.

## Dependencies

- TASK_02 (`hhConfig`) — for the discovery hook signature; the
  runner/probe themselves are TASK_04.

## Non-goals

- No process execution/watchdog (TASK_04).
- No slice scheduler semantics (Phase 1) — `slices` returns the one
  legacy-equivalent entry.
- Do not modify `holyHammer.sml` or delete shell scripts yet
  (TASK_09).
