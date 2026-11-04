# Full-current-profile comparison tools (source-only draft)

These files prepare an untimed diagnostic, not a runnable authority or passing
result. The candidate integration is now `75fb0df9c0ae4e1d3131d61b1e0ceaf43ef2a1b9`,
whose sole change after `8b230cee03` is wrapping one existing expression.
Qualification of that source and its actual runtime/loader graph is pending.

`reference_stage.py` copies only independently pinned original TASK03
`mlThmData`, `mlNearestNeighbor` source and signature and `Reference.sml`.
It does not build or qualify a descriptor, nor prove any actual process loaded
these files. A separately reviewed owner must construct a private reference
module stage in the repaired current runtime, build descriptors, ensure all
source/signature aliases resolve to this stage and preload it before any
dependent module. `boot.sml` drafts an identical explicit mlFeature,
mlThmData, mlNearestNeighbor preload sequence for both arms, records initial
and post-preload module snapshots, calls `Meta.qquse` on each real loader
callback, and verifies each requested source was observed. The same descriptor
and callback checks cover the subsequent RunSelftest load. Its exact initial
heap snapshot and transitive callback map must be independently frozen per arm;
`preload.py` validates them against the source-pinned inputs and subsequent
bootstrap state. Snapshot comparisons check module membership, not order or
duplicates; the three observed preload operations have a separate ordered trace.
The per-arm `TASK07_PRELOAD_BINDINGS` input must be independently reviewed and
bound by the outer owner before execution. It fixes each feature, theorem-data,
neighbor, boot and selftest stem, source path and digest; the consumer matches
those values against the environment and frozen input bytes. The three product
source hashes and boot hash are additionally fixed in `preload.py`. The
selftest source digest is authority-specific and must be independently reviewed.
The comparator requires the reference and candidate variants in that order.
The boot descriptor and invocation themselves still need an owned,
source-bound build/loader review. The second fresh arm uses the final repaired
sources. Both
must share the identical corrected `mlFeature`, current theory/profile view,
bootstrap, goal/counts and source-bound loader evidence. An old compiled `.uo`
or heap merely pointing at the original path is not sufficient.

`stage.py` derives the candidate entry from the pinned prior current-context
entry; `reference_entry.py` derives the separate reference-only entry from the
pinned prior reference entry. Both clear the feature and ancestor caches before
the comparison. The candidate preserves full natural and direct dumps and 64
actual rankings; the reference preserves its full audit and 64 rankings. The
reference entry loads no HolyHammer selector modules. `metrics.sml` writes all
weight and eight-goal/all-row score sidecars for the compared data views. Its
score helper is derived from the exact
original `knn_dist` body with only helper/timing-reference names changed; it is
a test-only score replay, not a claim that actual selector scoring was directly
instrumented. The real-ranking checks remain independently executed by the
prior entry. Each real is serialized at 17 significant digits only after an
SML finite-value, exact roundtrip and sign-bit check, including explicit
positive/negative and signed-zero codec cases. This extra computation is
untimed diagnostic work and must not be used as a performance observation.
The exact score sidecars scale as three copies of eight times the population
size across the two arms, in addition to full audit files. Preflight at least
1 GiB of available output capacity and verify the actual stage/runtime
filesystem separately; stop on resource failure and retain prior results.

`consumer.py`, `outputs.py` and pinned `metrics.py` extend the earlier inner
consumer to reserve both metric files and preload trace and validate every ordered weight/score
record, completeness, finite values and actual audit row order. A separately
reviewed outer owner must still bind the exact runtime, two different reference
module views, source and transitive loader callbacks, count/goal/provider
inputs, private output locations, process supervision and clean exit. Both
full-profile plans use distinct `develop` (reference-only) and `candidate`
output schemas; both refer to the current qualified provider view, not to a
historical develop runtime. The source/module-view authority also binds each
arm's exact reference or candidate variant.

`compare.py` consumes a separately pinned request for the two owners' clean
exit, completion, result and matrix receipts; rehashes all expected files;
requires complete 279-provider/four-preload-module traces and 8-by-8 rankings; and
reports differing exact audit, structural identity and metric hashes with
nonzero exit. It does not independently establish the owner source graph, so
the request, actual loader evidence and owners require review before use. Keep
all natural differences and failed runs; no sorting, filtering or selected
alias omission is allowed. This result is same-current-context evidence only,
not full cross-version parity, proof of arbitrary dynamic reads, or performance.

Source tests and any real SML codec/build/owner validation are pending. The
dedicated poisoned-cache regression remains separate and cannot substitute
for these full-profile checks. Do not execute workloads until the integration
lane is released and the exact plans and tests are independently reviewed.
