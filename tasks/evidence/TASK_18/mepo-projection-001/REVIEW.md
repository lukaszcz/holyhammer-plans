# Independent MePo projection repair review

Verdict: **PASS; no actionable issues found in the reviewed scope.**

Reviewed commit `160144e7d1364ffaf4e016d132ea1c8674c67050`, parent
`97e02b0cadbc71c03681863a342275d6051c19c8`, in the isolated
`task18-mepo-projection` worktree. The parent's `hhMePo.sml`, `hhMePo.sig`
and primary `selftest.sml` match frozen source
`75ae7a30b9de7f8336c00af716e818ff4d772a13`. Review covered the four changed
files, applicable repository guidance, TASK18 requirements and comparison
policy, and the retained focused functional evidence. No product edits,
native processes, builds, tests, profiling, corpus walks or benchmark
requalification were performed during review.

## Correctness and compatibility

- The paired traversal preserves the raw counter's head/body/argument order,
  multiplicities, typed keys, explicit binder exclusion and one owning-theory
  occurrence per fact. Feature insertion retains the legacy formula routing
  and insertion order. The old feature and raw-count kernels remain unchanged
  as independent projection oracles.
- Checked the optimized binder and restricted-quantifier cases against
  `src/1/boolSyntax.sml` destructors and `src/0/Term.sml` binder opening.
  A virtual restriction application reuses its real head and ordered operands
  while adding only the new bound argument; it never contributes raw counts.
  Feature-time bound-variable checks handle scope changes, including a free
  restriction variable captured by the restricted binder. Partial logical
  heads route using the completed synthetic term, and non-abstraction
  quantifier operands retain the legacy destructor fallback.
- Profile identity is the exact ordered list of feature IDs, rather than an
  unordered set. Equal IDs imply equivalent names, pattern structure and
  orders under the existing comparator and match functions, so shadow lists,
  status lookups, weights and floating-point summation positions are shared
  safely. Original facts, duplicate theorem names, statures and candidate
  ordering remain intact.
- Score identity adds the complete default stature precedence: simp, else
  local, else plain. Chained weights are fixed for each request. The existing
  eligible-score arithmetic and finite-result guard remain unchanged. Every
  `prepare_dirty` advances the score generation, including a table change
  that leaves membership states unchanged; threshold-only retries keep the
  current generation. Bounded-integer wrap clears both dirty and score marks
  before stamp reuse. All request status, scores and generations are fresh
  for each call.
- `hhMePo.sig` is unchanged. Public constructors/restriction still preserve
  fact order and raw frequencies. The original per-fact readiness checkpoint
  remains present. No persistence, learning, lifecycle, ranking-history or
  public test API was introduced.

## Cost, lifetime and maintainability

The raw/feature decomposition is confined to one fact and is absent from
published context records. Compile-time interning maps are local; the context
retains immutable shared index/shadow lists and bounded numeric recipe IDs.
Each ranking call allocates score arrays bounded by the context's number of
distinct profile/bonus recipes, alongside the existing feature-sized status
and dirty arrays. No term cache or score bank survives the request. The
additional construction work and peak per-fact view size require measurement
in the later frozen performance workflow; inspection does not establish a
latency or allocation pass.

The implementation documents its equivalence keys, scope exception and cache
lifetime. The new standalone harness uses exact source anchors and fails if
they drift. Its private signature removal and miss counter avoid expanding the
production API. Keeping the old projection and rank kernels supplies useful
independent regression checks for these optimizations.

## Evidence audit

Read-only hash and size verification passed all eight entries in
`final-manifest.json`, including the five source/signature files and borrowed
`hol`, `hol.state` and `Holmake`. All four working-tree files equal the reviewed
commit. The retained `fixtures/hhMePo.sml` equals the source after exactly the
harness's declared signature removal and miss-counter instrumentation.
`git diff --check` passes, and the signature diff is empty.

The manifest SHA256 is
`84bd6d25c11b8c9b8493bf838e9dda0b9679b8ae4fec94b0ab352e9719bf2c00`;
the retained patch SHA256 is
`fa2cf602f1b059cc5e0c0fc1d79c51865c4162306598d9a0da52b0b912b43a38`.

`run-002.log` contains exactly 52 passing assertions: 11 focused checks plus
41 existing/public MePo checks. Coverage includes exact ordered features and
raw typed frequencies over 105 rich/generated formulas, restricted scope and
partial logical heads, polymorphic instances and shadows, duplicate/tied
aliases, all three bonus classes, relevance changes, threshold reuse, fresh
requests, empty/nonpositive bounds, nonfinite intermediates, special facts,
and stamp reset. Deterministic score misses are three for three bonus recipes
and one across threshold-only retries. The retained command loads the local
MePo object first in each of two fresh processes. `RESULT.json` records final
exit zero and frozen sources; this review corroborates the recorded artifacts
without rerunning them.

The original `run-001.log` is a preserved compile-only failure caused by the
tuple argument to `pair_compare`; it contains no executed assertions. The
one-line correction and complete final rerun are explicitly recorded.

## Limits

This is an independent source and retained-evidence review, not a new native
execution, full integration build or performance acceptance. The focused
harness uses the declared existing lifecycle installation and a private
unsealed MePo test module. Final opaque production integration and the full
unchanged TASK18 performance/semantic workflow remain the owner's later
integration responsibilities. The prior actual004 timing failure is not
reversed or replaced by this review.
