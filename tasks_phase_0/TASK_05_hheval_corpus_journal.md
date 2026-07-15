# TASK_05 — `hhEval` part 1: concepts, corpus, journal, resume

## Context

This task is part of Phase 0 of the HolyHammer–Sledgehammer parity
project (parent plan: `.agent-files/PLAN_sledgehammer_parity.md`).
The project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on a standing
whole-stdlib evaluation harness, decisively beating the 2019
baseline (30.4 % proved / 28.4 % reconstructed).  Phase 0
(`.agent-files/PLAN_phase_0.md`) builds that standing harness
(`hhEval`, the Mirabelle analog), the prover registry, config, an
installer, and honest baseline runs.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

New module `src/holyhammer/hhEval.sml` + `.sig`, first slice of
plan §3.5: the concept types, corpus enumeration with coverage
check, the JSON Lines journal (read/write/flush), resume logic, and
run headers.  The driver/workers are TASK_06; reports are TASK_07.
The old `hh_pb_eval_*` code is deleted by whichever of TASK_05/06
touches it last — flag but do not break it here.

## Steps

1. Read `PLAN_phase_0.md` §3.5 in full (concepts, corpus, journal
   schema, resume) and the relevant parts of
   `.agent-files/research/holyhammer-source-audit.md`
   (`intactdep_of_thm`, `hhExportLib.chainy_dep`,
   `sorted_ancestry`).
2. Types exactly as §3.5: `datatype regime = Bushy | Chainy`,
   `datatype selector = Deps | Knn of int`, `type condition =
   {cond_id, regime, selector, prover, timeout, reconstruct}`.
   A run = experiment name × theory list × condition list; the
   unit of work is (theorem × condition).
3. Corpus (owner decision P0-4 — all `src/` theories):
   - `stdlib_theories : unit -> string list`: parse
     `$HOLDIR/sigobj/SRCFILES`, keep entries matching
     `…/src/**/<thy>Theory`, return theory names.
   - Coverage check: compare against a filesystem scan for
     `*Theory.dat` under `src/` — SRCFILES misses `NO_SIGOBJ`
     directories.  Discrepancies must be surfaced (added explicitly
     or recorded as exclusions in the run header), never silent.
4. Journal (owner decision P0-2): `<expdir>/journal/<thy>.jsonl`,
   one JSON object per (goal × condition) cell, written via
   `JSONPrinter`, flushed per line.  Schema fields (all times in
   seconds): `run, thy, thm, goal_id ("<thy>.<thm>"), cond, regime
   ("bushy"|"chainy"), selector ("deps"|"knn<k>"), prover,
   prover_version (nullable), nfacts, timeout, szs ("Theorem",
   "Timeout", …, "BrokenDeps"), t_prover, axioms_used (nullable
   list), recon_ok (nullable bool), recon_method (nullable,
   "metis"), t_recon (nullable), stac (nullable), error
   (nullable)`.  Provide encode + parse (via the existing
   `src/portableML/json` parser) for journal lines.
5. Run header `<expdir>/run.json`: expname, date, host, HOL commit,
   prover paths+versions (+sha256 of each binary), corpus list with
   per-theory theorem counts and `Dep`-stamps, condition list,
   sample factor.
6. Resume primitives: read a theory's existing journal → set of
   completed `(goal_id, cond)` pairs; a journal-completeness check
   for whole theories (drivers use these in TASK_06).
7. `--sample n` support: deterministic one-in-n goal selection by
   goal hash (used for iteration only, never recorded runs).
8. Experiments live under `src/holyhammer/eval/<expname>/`
   (gitignored — coordinate with TASK_14 which adds the gitignore;
   add it here if TASK_14 hasn't), overridable via config key
   `eval.dir` through `hhConfig`.
9. Hermetic selftests (`testutils`): journal encode/parse
   round-trip on every field incl. nulls; resume logic on fixture
   journals (complete, partial, empty); corpus parser on a fixture
   SRCFILES + coverage-check discrepancy case; condition
   serialization.  No provers needed.
10. Holmakefile updated.

## Acceptance criteria

- Types, corpus enumeration + coverage check, journal
  encode/parse/append-flush, run-header writer, resume primitives,
  and `--sample` hashing all implemented and selftested
  hermetically as listed in step 9.
- `stdlib_theories ()` on this machine returns a plausible full
  list (spot-check it includes e.g. `list`, `arithmetic`) and the
  coverage check reports (not silently drops) any `NO_SIGOBJ`
  discrepancy.
- Build green: `bin/build -t --seq=tools/sequences/upto-parallel`;
  `tools/h4pedant` clean; no tabs/trailing whitespace; < 80 cols.

## Dependencies

- TASK_01 (`JSONPrinter`), TASK_03 (registry names/types referenced
  by conditions and the run header).

## Non-goals

- No script generation, workers, or parallel driver (TASK_06).
- No report generation (TASK_07).
- No prover execution.
