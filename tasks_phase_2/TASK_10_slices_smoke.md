# TASK_10 — Slice tables + rotation; smoke suite + soundness cases

## Context

This task is part of Phase 2 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_2.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  Phase 2's gate is a 16-slice S30-v3 whose
first eight slices are the frozen Phase 1 anchors and whose eight
new slices — defined here — carry every new format and encoding.
Adversarial soundness smoke cases are a mandatory gate component
(exit criterion 4).

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Implement plan §4.7 (slice tables + rotation) and the §7 smoke
suite including new-format end-to-end goals and adversarial
soundness cases, plus the `run_smoke` growth of §4.8.  This is the
task that runs pinned prover binaries; everything before it was
hermetic.

## Steps

1. Read plan §4.7 (table + rules), §7, §4.8 (`run_smoke`), and the
   Phase 1 slice tables in the `hhProver` registry / `hhSlice`.
2. **Slice tables**: keep the Phase 1 eight-slice prefix frozen
   verbatim (legacy `("fof","","")` slices; identities and order
   exactly as `PLAN_phase_1.md` §5).  Append the eight new slices
   exactly as plan §4.7's table:
   9 vampire/tx0/mono_native_fool/lifting/96;
   10 e/tx0-/mono_native_fool/lifting/128;
   11 zipperposition/th1/mono_native_higher_fool/keep_lams/128;
   12 e/th0/mono_native_higher/keep_lams/512;
   13 vampire/tf1/poly_native/lifting/512;
   14 e/tf0/mono_native/combs_and_lifting/1024;
   15 vampire/tx0/mono_native_fool/combs/512;
   16 zipperposition/fof/mono_guards??/lifting/32.
   Rotation: Phase 1's rotation extended by
   `vampire e zipperposition e vampire e vampire zipperposition`
   (consumption order = table order).
3. **Format smoke** (pinned E 3.2.5(-ho), Vampire 5.0.1,
   Zipperposition 2.1): one end-to-end goal per new format per
   supporting prover — export, prover parses (no syntax error),
   SZS status extracted, used axioms parse back, reconstruction
   succeeds.  Fix `hhProver.format_args` values from what the
   recordings show (TASK_08 left best-known values; correct them
   here from evidence, e.g. Vampire `--input_syntax`).  Record
   prover outputs into `src/holyhammer/test-data/` with versioned
   filenames (Phase 0 parser-drift discipline) so the parsing side
   is replayable hermetically.
4. **Substitution rule**: if a pinned prover cannot parse a
   table slice's format, replace that slice by the next table
   candidate (plan §4.7 lists candidates) and record the
   substitution in the code comment + PROGRESS.md completion line
   — parser-failure substitutions are command-equivalence
   corrections, not tuning.  The 16 identities are then frozen for
   the gate.
5. **Adversarial soundness cases** (§7): a fixture set of
   *non-theorems* whose truth depends on type cardinality
   (pigeonhole-style statements over `bool`/small enumerated
   datatypes that an erasing translation would let a prover
   "prove"), exported under EVERY Phase 2 encoding; assert no SZS
   `Theorem` (accept `CounterSatisfiable`/`Satisfiable`/timeout/
   `GaveUp`); assert end-to-end `hh` yields no verified suggestion.
6. **`run_smoke` growth** (§4.8): one goal per new format through
   the full pipeline (export → prover → parse-back →
   reconstruction) plus the soundness cases, wired into the
   existing smoke entry point / `hammer-smoke.yml` flow.
7. Hermetic selftest additions: golden 16-slice schedule (order,
   triples, nfacts); rotation extension; recorded-output parsing
   for each new format.

## Acceptance criteria

- 16-slice schedule matches the table (or documents §4.7
  substitutions); slices 1–8 identical to Phase 1's (golden test).
- Smoke suite passes with the pinned binaries: every new-format
  slice's prover parses its problem, SZS + used-axiom parse-back +
  reconstruction work on the smoke goals.
- Soundness cases: no encoding lets any pinned prover claim SZS
  `Theorem` on the non-theorem fixtures; end-to-end `hh` yields no
  verified suggestion on them.
- Recorded outputs committed under `test-data/` with versioned
  names; hermetic replay tests pass without binaries.
- `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

TASK_08, TASK_09.
