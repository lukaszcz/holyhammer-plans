# TASK_10 handoff

Complete: Astra rereview approved all acceptance criteria and R1–R3 fixes.
Main implementation commit: `7f5ee6b99`.

Implemented validated learning-base loading, exact delta activation, captured
resolver values, and per-theory live fallback.

## Interfaces and behavior

- `mlFeature.feature_variant_input` returns the same framed extractor and
  binder-preserving input identity used by `sfea_of_goal_in`, without running
  feature extraction.
- `hhLearnBase.load {context,theories,base_root,delta}` returns one merged
  evidence set, captured `{name,id,theorem}` resolver bindings, theory hit
  count, typed `(theory, miss_reason)` misses, and theory re-extraction count.
  Counters are per explicitly requested theory; valid hits perform no feature
  extraction.
- Loading captures the requested runtime closure once and builds exact saved
  identity, dependency-number, and row indexes. It assembles only explicitly
  requested theories in captured order, rebasing per-theory ordinals.
- A hit requires exact manifest/artifact agreement, current owner and parent
  revision closure, complete ordered DB inventory and aliases, saved statement
  consistency, mode/input/witness, theorem freshness, classification, and
  first-alias dependency resolution. Any failed theory alone falls back to
  captured live extraction; installation data is never written.
- Compatible supplied deltas use Task 05 merge semantics. Saved rows are
  checked and normalized against captured metadata/order before merge;
  incompatible rows cannot shadow base rows. Anonymous documents and
  observations, source proofs outside candidate C, and individually valid
  proof witnesses remain active when their scopes, witnesses, and premises
  apply. Stored names are never evaluated or imported.
- Saved resolved dependency identities require both canonical identity and
  statement consistency. Saved supplied and direct premises must also resolve
  to a captured theorem that remains fresh in the load context.

## Acceptance evidence

The HolyHammer harness covers valid zero-reextraction parity, captured theorem
resolver values, missing/corrupt/unsupported/mixed bases, stale owner/parent,
changed witnesses, a recomputed-complete truncated inventory, incompatible
delta shadowing, anonymous D/O, a source proof whose owner is outside C,
inconsistent resolved identities in both base and delta, stale supplied and
direct premises, recursively read-only relocated data with valid and fallback
loads after the original path disappears, and a compiled-but-not-linked stored
theory that remains unimported.

- Final post-review `bin/build -t --seq=tools/sequences/upto-parallel`:
  status 0, `/tmp/task10-fixes-final-broad.log`; the actual isolated
  HolyHammer harness passed in 419s and is preserved at
  `/tmp/task10-fixes-final-holyhammer-selftest.log`.
- Final `tools/h4pedant/h4pedant`: status 0,
  `/tmp/task10-fixes-final-pedant.log`.
- Final `git diff --check`: status 0,
  `/tmp/task10-fixes-final-diff-check.log`.

The checkout remains on the standard kernel. No later cache, session,
selector, service, or wrapper API was added. The parent landed the reviewed implementation and updated task progress.
