# TASK_02 — `hhConfig`: configuration & executable discovery

## Context

This task is part of Phase 0 of the HolyHammer–Sledgehammer parity
project (parent plan: `.agent-files/PLAN_sledgehammer_parity.md`).
The project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on a standing
whole-stdlib evaluation harness, decisively beating the 2019
baseline (30.4 % proved / 28.4 % reconstructed).  Phase 0
(`.agent-files/PLAN_phase_0.md`) builds the foundation: evaluation
harness, declarative prover registry, config/discovery, a
`tools/download-provers` installer, and honest baseline runs.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

New module `src/holyhammer/hhConfig.sml` + `.sig`: configuration
files, env-var overrides, state directory, and prover-executable
discovery.  Implements plan §3.2 (`PLAN_phase_0.md`) exactly.

## Steps

1. Read `PLAN_phase_0.md` §3.2 and skim
   `.agent-files/research/holyhammer-source-audit.md` for the
   current `src/holyhammer` layout and conventions.
2. State dir: `$HOL4_HAMMER_DIR` else `$HOME/.hol4/hammer/`;
   `state_dir : unit -> string` creates it on demand.
3. Config files: `$HOME/.hol4/hammer/config` then
   `$HOLDIR/etc/hammer-config`; syntax `key = value`, `#` comments;
   per-key first-hit-wins (user file overrides system file).
4. Every key also readable from env `HOL4_HAMMER_<KEY>` (key
   uppercased, `.` → `_`).  Precedence: config file > env >
   built-in default.
5. API: `get : string -> string option`, `get_int`, `get_bool`,
   `get_path`; `dump : unit -> (string * string) list` reporting
   the provenance of each effective value (consumed by `hh_info`
   in a later phase).
6. Executable discovery for a prover `p` with candidate exec names
   `ns`, in this order:
   1. config key `prover.<p>.executable`;
   2. env `HOL4_<P>_EXECUTABLE` (e.g. `HOL4_EPROVER_EXECUTABLE`,
      `HOL4_VAMPIRE_EXECUTABLE`, `HOL4_ZIPPERPOSITION_EXECUTABLE`,
      `HOL4_Z3_EXECUTABLE` — the Z3 name matches HolSmt's; that is
      coordination contract C3, do not deviate);
   3. each of `ns` on `$PATH`;
   4. install dirs
      `$HOLDIR/src/holyhammer/provers/<p>-*/<platform>/` then
      `$HOME/.hol4/hammer/provers/<p>-*/<platform>/`, newest
      version first; `<platform>` is `uname`-derived
      (`{x86_64,arm64}-{linux,darwin}`), matching the Isabelle
      component layout that `tools/download-provers` installs.
7. Selftests in `src/holyhammer/selftest.sml` (`testutils` idiom:
   `tprint` + `OK`/`die`): config parsing, precedence, and
   discovery order using temp HOME/HOLDIR fixture directories.
   Hermetic — no network, no prover binaries.
8. Add the module to `src/holyhammer/Holmakefile`.

## Acceptance criteria

- `hhConfig.sml/.sig` compile; API as above.
- Hermetic selftests cover: `key = value` + comment parsing,
  file-over-env-over-default precedence, user-file-over-system-file,
  env key mangling (`.` → `_`, uppercase), all four discovery steps
  in order, newest-version-first in install dirs.
- Build green: `bin/build -t --seq=tools/sequences/upto-parallel`
  (plain `Holmake` in `src/holyhammer` suffices for iteration).
- `tools/h4pedant` clean; no tabs, no trailing whitespace,
  < 80 columns.

## Dependencies

None.  (TASK_03 depends on this.)

## Non-goals

- No registry, no prover running (TASK_03/04).
- No `hh_info` printing (Phase 7) — just expose `dump`.
