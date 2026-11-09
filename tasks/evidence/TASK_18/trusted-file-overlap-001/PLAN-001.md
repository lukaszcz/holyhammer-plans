# Trusted already-read FILE restore overlap: architecture proposal

Conditional implementation candidate; no code or native work authorized.
Keep public make_full/make_full_acquiring and arbitrary callbacks unchanged.
Use a separate holyHammer internal Loaded-bytes branch only; do not add a
parallel flag to the existing public callback contract.

Proposed private seams in existing modules:
- hhNBData.freeze_full_restore: capture args -> opaque caller metadata plus
  opaque, function-free worker plan. Retain original row/discovery order,
  IDs, definitions, proof eligibility and raw dependency-count rules.
  Check exact winning theorem pointers/currentness before using this path;
  absent or nonidentical bindings take the unchanged sequential path.
- hhNBData.run_full_features: worker plan -> ordered successful feature
  prefix, first feature failure if any, and optional numeric-core outcome.
  Inputs contain only immutable goals, explicit Context and numeric metadata;
  no identity/document getters, Susp values, resolver/callback or shared ref.
- hhNBData.finish_full_restore: caller metadata plus worker outcome -> library
  and rows, creating document closures/resolver only on the caller.
- Factor hhNB.compile_indexed_bounded into the SAME numeric implementation
  returning opaque numeric_core, then bind_resolver on the caller. Preserve
  the existing wrapper and numeric bound6. No placeholder resolver/functions.

Feature extraction shares mlFeature.sfea_of_goal_using_impl, with a thin
uncached strings-only explicit-Context entry; retain strings for document
emitters and derive the same sorted hashed integers once. Existing
sfea_of_goal_in additionally fingerprints the entire goal; fea_of_goal_in
loses the required strings. Parameterize exceeds_term_cutoff's bare dest_abs
through the same opener too. dest_abs_using's gen_variant is local name
search; avoid global genvar and synchronized feature caches entirely.

Failure/demand contract is explicit, not inferred from privacy. Freeze
current binding checks in their original early phase. Capture dependency
metadata outcomes in original proof order without throwing them early.
Worker receives numeric metadata only when complete; caller retains any
metadata exception. If metadata already failed, do not demand decoding.
Otherwise overlap feature/numeric work with the trusted decoder on the
CALLER. Return captured outcomes, join every started branch, then reproduce
preparation precedence: process each successful feature row's document
construction; release its first feature failure; construct remaining caller
resolver metadata; release deferred dependency failure; release numeric
failure; finally release decoder failure. A numeric failure must retain the
feature rows needed for this ordering. Publication is forbidden throughout.
This preserves deterministic staged causes; it cannot promise identical
allocation-failure timing under a different concurrent heap schedule.

Actual hh_learning_load already reads the file BEFORE initialization, so
this branch adds no earlier file IO. It DOES demand decoder work after a
feature failure that previously prevented decoding: root's separate trusted
contract must authorize that speculation. Keep decoded stored state/loaded
result local; publish neither reservation, model nor retained_learning until
both branches, caller construction and final guards succeed. Sound memo
completion may occur on the caller; workers never touch shared fact Susps.

Final guards retain exact Context pointer, mutation serial, namespace and
reservation/service-token checks, with fork-start failure demanding no
caller decode and every worker joined on error/IRQ. Public callback demand
and Supplied preparation remain literal existing paths.

Required focused tests: old/new rows, bytes, counts, aliases and dependencies;
explicit-Context binder collisions/cutoff; trapped worker Susp/cache/DB use;
feature-prefix/dependency/numeric/decoder double failures; fork-start and
worker/caller IRQ join; postjoin Context/namespace ABA with no publication.
Retain existing public demand/error tests. No timing gain is established:
2.145734s measures whole preparation, not its movable feature fraction.

Actual source anchors in final Aee9:
hhNBData.sml43-250 preparation phases,275-290 current fork;
hhNB.sml478-632 bounds/numeric body and final resolver-containing Baseline;
mlFeature.sml302-365 cutoff/shared extractor,503-561 captured/fast variants;
Term.sml368-381,851-869 local variant and explicit opener;
smlParallel.sml46-83 complete join and worker-before-caller release;
holyHammer.sml607-690 setup/publication,1270-1307 file-before-initialize.
