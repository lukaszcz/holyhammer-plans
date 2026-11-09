# TASK19 implementation design — pending TASK18 acceptance

Source context: lifecycle `c8bad7f912`. This is preparation, not implementation
or acceptance. TASK18 remains the prerequisite.

Three disjoint implementation slices, followed by integration:

1. Public selection: `holyHammer`, `hhSelection`, `hhNBData` signatures and
   implementations. Remove the unreachable service fallback. Move the two
   pure ranking helpers into `hhSelection`, preserving arithmetic and order.
   Remove the obsolete session-token rebasing exception; preserve exact
   Context and namespace freshness and generic delta rebasing.
2. Platform removal: legacy `hhLearn*` except `hhLearnDelta`, canonical stream,
   readiness except metrics, obsolete service entry points, configuration and
   preparation. Retain scheduler-used preparation registration, ordinary
   prover configuration, ATP cache, filesystem helpers, theory inventory,
   metrics and the replacement authority/observation/delta/IO chain.
3. Product closure: explicit supported Holmake targets, affected selftests,
   fixtures and documentation. Remove legacy heaps/processes and obsolete
   test imports while preserving public selection, prover and restart tests.

Do not extract the legacy session token into a new module: its demonstrated
public purpose is ignoring a mutation made by the service being removed.
Do not weaken generic Context semantics or preserve compatibility stubs.

Retain mixed evaluation, chronology, checkpoint and preflight source for
TASK20 adaptation, excluded from supported product targets in TASK19. Document
that temporary source seam; TASK20 must close it before coherent review.

Freeze the combined slices before building. Verify a fresh product load/build
without stale retired objects, public method isolation and freshness, public
save/load/restart, scheduler ownership/cancellation and checked reconstruction.
Reuse normal008 evidence for unchanged numeric kernels, codec, authority,
observer, prover internals and lower libraries. A task transition alone does
not justify rerunning their builds or performance observations.
