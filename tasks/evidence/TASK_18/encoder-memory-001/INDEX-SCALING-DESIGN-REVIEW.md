# Full-hash/adaptive exact-index architecture review

Status: approved architecture for implementation/source review. No deeper
architecture blocker found; concrete source and execution remain pending.

The producer002 comparison-work failure is consistent with the current fixed
256 buckets storing only IDs: every same low 8-bit bucket candidate reaches
exact equality, including expensive atom string comparison despite unequal
full hashes. This is a source-level mechanism, not a new profile proving
which call site exhausted the global 200M comparison counter.

Storing full-hash hints with IDs and growing a power-of-two bucket array
addresses the collision fanout without changing identity. Full-hash mismatch
may skip exact equality; a full-hash match still requires exact typed equality.
Constant/full-hash collisions remain exact and subject to the unchanged work
budget. No hash becomes a persisted identity or authority assertion.

Optional resizing needs simultaneous accounting for the old array/entries,
new array and copied entry nodes. Check that entire peak with non-evicting
optional room before allocation. Build the complete new buckets using stored
hash hints, then swap atomically and release only unreachable old storage.
Do not recompute every string hash during rehash. Meter each migrated entry
and visit. Allocation/work/Interrupt failure must retain a valid old index
with new-charge cleanup, or explicitly abandon the private arena; no partial
new index may become authoritative.

Failure to grow is an optional-optimization decision: keep the valid old
index/saturation and exact suffix scan rather than raising a mandatory quota
error solely for growth. Shared mandatory-reserve eviction must not release
an old array/bucket still borrowed by resize or lookup. Prefix coverage stays
complete and contiguous; cleared buckets revert to exact all-entry scan.

Bucket multiplication, capacity masks and peak arithmetic need checked bounds
before allocation. The existing 32 MiB scratch, all work/comparison limits,
required-store/wire guards and per-table identity projections stay unchanged.
No parser rewrite, owner splitting, corpus reduction or budget increase is
needed for this correction. The planned actual-helper tests must exercise
distinct full hashes with equal low bits, genuine full-hash collisions,
growth, failed optional growth and rehash interruption.

This review starts no native run, requalification, profiler or new framework.
