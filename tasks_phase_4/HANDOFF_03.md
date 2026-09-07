# TASK_03 handoff

Status: implementation and required validation complete; ready for Astra review.
No deferred work, commit, branch, worktree, or tracker completion was performed.

## API and implementation

- `mlFeature.sfea_of_goal_in : Context.t -> bool -> goal -> captured`
  performs uncached extraction using only the supplied immutable context.
- `captured_sfea`, `captured_witness`, `captured_mode`,
  `captured_extractor`, and `captured_fingerprint` expose immutable results.
  The witness is a deterministic name-sorted `(string * bool) list` containing
  every distinct fresh-name membership query and its answer.
- `witness_valid_in` checks every recorded answer against another immutable
  `Context.t`; it performs no restore or live-context read.
- The existing feature algorithm is factored over an abstraction opener in
  its term walker, quantifier decomposition, and zeroed-term traversal.
  Ordinary APIs continue to use `dest_abs`; captured extraction uses
  `dest_abs_using` with recorded `Context.term_name_exists` answers.
- `feature_input_fingerprint` is the exact goal-only input encoding.
  It frames assumption order and conclusion, `Term.write_raw` output, and a
  deterministic framed table of typed variable/constant atoms. Type variables,
  type constructor name/theory/arguments, constant name/theory/type, binder
  spelling, extractor schema, `Thm.kernelid`, and raw-format schema are explicit.
- `captured_fingerprint` additionally frames the extraction descriptor and
  mode (`subterms` or `constants`). It is canonical text, not a digest, and is
  deliberately separate from alpha-normalized goal identity.

## Acceptance coverage

- The existing `src/AI/machine_learning/selftest.sml` contains a test-local
  copy of the pre-refactor feature algorithm. Exact string results are compared
  for binder clashes with bound uses and same-spelled free variables, nested
  lazy closures from public `Thm.Beta`, quantifier decomposition, nontrivial
  types, and the `term_size > 2000` cutoff. A simple canonical output is pinned.
- Standard-kernel witnesses cover recorded false answers, false-to-true and
  true-to-false invalidation, unrelated-symbol stability, and actual canonical
  feature changes after freshening changes. Experimental-kernel direct binder
  decomposition correctly records no membership queries.
- Fingerprints distinguish alpha-equivalent abstractions with different binder
  spelling and distinguish constant-only from subterm extraction modes.
- Poly-only `feature-snapshot-selftest.sml` races extraction from one captured
  context with live installation of the queried fresh name and 200 unrelated
  constants. It checks equal features, witnesses, and fingerprints, checks
  witness invalidation, propagates worker exceptions, uses bounded waits, and
  waits until the worker is inactive before restoring the fixture context.
- Both full builds ran the AI feature/concurrency harnesses, TacticToe, and
  HolyHammer selftests successfully.

## Successful validation

1. Current standard focused tests before switching:
   `../../../bin/Holmake selftest.exe && ./selftest.exe`
   and `../../../bin/Holmake feature-snapshot-selftest.exe &&
   ./feature-snapshot-selftest.exe`.
2. Clean experimental switch:
   `(cd src/bool && ../../bin/Holmake clean)` then
   `bin/build --expk -t --seq=tools/sequences/upto-parallel`.
   Full log: `/tmp/holyhammer-phase4-task03-expk.log` (`Hol built successfully`).
3. Strengthened experimental focused rerun:
   build log `/tmp/holyhammer-phase4-task03-expk-feature-build.log`,
   AI log `/tmp/holyhammer-phase4-task03-expk-ai-selftest.log`, concurrency log
   `/tmp/holyhammer-phase4-task03-expk-snapshot-selftest.log`; all exit 0.
4. Clean standard restoration:
   `(cd src/bool && ../../bin/Holmake clean)` then
   `bin/build --stdknl -t --seq=tools/sequences/upto-parallel`.
   Full log: `/tmp/holyhammer-phase4-task03-stdknl.log`
   (`Hol built successfully`; AI feature/concurrency and HolyHammer pass).
5. `tools/h4pedant/h4pedant src/AI/machine_learning` passed.
6. `git diff --check` passed. No obsolete `feature-selftest` build artifacts
   remain after moving portable tests into the required directory selftest.

The checkout is left on the standard kernel.
