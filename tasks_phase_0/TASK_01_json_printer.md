# TASK_01 — `JSONPrinter` in `src/portableML/json`

## Context

This task is part of Phase 0 of the HolyHammer–Sledgehammer parity
project (parent plan: `.agent-files/PLAN_sledgehammer_parity.md`).
The project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer — every user-visible capability gets a HOL4 counterpart
or a recorded exclusion — and (2) a measured performance gate on a
standing whole-stdlib evaluation harness, decisively beating the
2019 baseline (30.4 % proved / 28.4 % reconstructed).  Phase 0
(`.agent-files/PLAN_phase_0.md`) builds the foundation: evaluation
harness (`hhEval`), declarative prover registry (`hhProver`),
config/discovery (`hhConfig`), a `tools/download-provers` installer,
and honest baseline runs.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Add a JSON *printer* to `src/portableML/json` (the library today
only parses).  The Phase 0 harness journal (JSON Lines) will be
written through it, and it is the principled reusable home
(`Holmake --json` currently hand-rolls its JSON).

Implements plan §3.1 (`PLAN_phase_0.md`).

## Steps

1. Read `src/portableML/json/` as it stands (JSON.sml, parser,
   decoder, Holmakefile, existing selftest wiring) to match its
   conventions.  The directory is a port of SML/NJ's JSON library;
   port SML/NJ's `JSONPrinter` module the same way, keeping its
   copyright-header style.
2. Provide:
   - `JSONPrinter.print : TextIO.outstream * JSON.value -> unit`
     (compact),
   - `printFmt` (pretty variant),
   - `valueToString : JSON.value -> string`.
3. Correctness requirements:
   - String escaping: `\" \\ \b \f \n \r \t`, `\uXXXX` for other
     control chars, UTF-8 bytes passed through.
   - `INT` printed via `IntInf.toString` (no `~`; JSON uses `-`).
   - `FLOAT` in a JSON-valid form (no SML `~`); raise an error on
     NaN/Inf — the harness never emits them.
4. Selftests (in the directory's existing selftest, `testutils`
   idiom): encode → `JSONParser.parse` round-trip on nested
   fixtures, plus golden-string tests covering the escaping rules
   above.
5. Register the new file(s) in the Holmakefile as the directory's
   conventions require.

## Acceptance criteria

- `JSONPrinter` compiles and its selftests pass.
- Round-trip and golden-string tests cover: nested objects/arrays,
  all named escapes, a `\uXXXX` control char, negative ints, a
  float, UTF-8 passthrough.
- Build stays green:
  `bin/build -t --seq=tools/sequences/upto-parallel`.
  (For quick iteration: `src/portableML/json` is in the earliest
  build band — per-directory `Holmake` there needs
  `--poly_not_hol`.)
- `tools/h4pedant` clean; no tabs, no trailing whitespace,
  < 80 columns.

## Dependencies

None.  (TASK_05 depends on this.)

## Non-goals

- Do not convert `Holmake --json` to use it (separate concern).
- No changes to the JSON parser/decoder beyond what the printer
  port strictly requires.
