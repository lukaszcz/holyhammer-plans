# Writer scratch failure: independent design review

Scope: source-only analysis of A bce9f1a62a, codec 96f23852, after the retained
producer001 failure at G 4096. No code edits, native run, new framework or limit
increase is proposed here. Counts independently owns actual-R parser accounting.

## Concrete retained charges

build_v2 uses one fatal 33554432-byte scratch meter for both its required typed
arena and all exact indexes/source caches. This is currently a mandatory
planning highwater bound, not an optional cache with fallback. Every table
retains a numeric-list key, a dictionary entry and its typed value/list; keys
duplicate fields already represented in the typed value/vector. Per new table
entry with k key cells, intern charges `32 + 64*k + 256`; finish additionally
charges 56 per entry plus one 32-byte table header. These charges remain until
the whole build returns. No logical expansion is required to exhaust them.

For a document with f raw features and n numeric features, the persistent
writer charge is:

- document numeric-list key/index/value allowance: `480 + 64*f`;
- raw vector: `32 + 8*f`;
- numeric vector: `32 + 8*n`;
- document_sources cache: `192 + 32*n`;
- finish allowance: 56 per document, plus one 32-byte table header.

Thus one document costs `792 + 72*f + 40*n`, excluding rows, atoms, recipes,
source frames and the single table header. document_sources stores an
existing State.features list pointer; it does not allocate 32 new bytes for
each existing feature cell. Its per-feature retained charge is duplicated
planning cost. The numeric-list key also duplicates raw IDs in the document's
already required vector.

At f=n=64, 4096 unique documents alone charge 32604160 bytes, leaving less than
1 MiB for all other structures. At f=n=80 the documents alone exceed 32 MiB.
These illustrate exact representation costs, not a measured G distribution.
Other representative table charges, excluding separate variable vectors, are
536 bytes per application/free/bound/abstraction versus 12 wire bytes,
600 per constant versus 16 wire bytes, and 472 per type variable versus 8 wire
bytes. Codec.limit remains 285212672; it is not the 32 MiB scratch ceiling.

The counts agent's bounded count of the pinned actual R wire reports 1024
documents, 108128 raw IDs and 108128 numeric IDs, with 20542 terms/keycells 62382.
Applied to the reviewed source, documents alone charge 12921344 bytes plus
the table header; term intern/finish adds 11058896 bytes. These charges omit
the rest of the arena. The actual R count was coordinated rather than decoded
again in this review. It supports the identified scaling issue; it does not
prove which individual reserve site first failed at unproduced G.

The scoped goal/ref arrays and frame-view reservations appear balanced on
successful returns. The dominant defect is simultaneously retained duplicated
planning data, not an obvious forgotten release of the local goal array.

## Principled correction boundary

Use each immutable typed record/vector as both the authoritative arena value
and exact structural interner key, sharing the same allocation. Compare actual
constructor tags, scalar IDs and vector fields rather than retaining a second
numeric-list encoding. A compact index may store IDs/references to those
values. Exact equality remains authoritative across hash collisions, and
first insertion must preserve current canonical table order and wire bytes.

Charge source caches for newly allocated nodes/keys/pointers, not borrowed
State feature cells. Source-goal/binding/document caches are optional lookup
accelerators: a bounded bypass may reparse into the same exact global
interners, with all fallback work charged. Authoritative interning cannot
simply forget equality or append duplicates. An index eviction/full-scan
fallback is sound only if it compares exact existing arena values and charges
every visit/comparison under the existing work limits; its practical cost
still needs assessment.

Required writer arena allocations and optional index/cache allocations need
an explicit lifetime/ownership account. Do not merely lower constants, exempt
real allocations, raise limits or split owners to disguise the same global
planning cost. The documented independent wire/logical/count/depth/work
limits can justify required representation bounds, but any separation from
the current complete 32 MiB writer meter requires a concrete reviewed design.

Audit parser representation against the same full workload before another
producer run: successful writing alone would not prove validation's aggregate
arena/index peak fits. Counts is already deriving that estimate from actual R.
The minimal product scope is the writer's representation/interner/cache
ownership and any independently justified parser storage correction, leaving
wire grammar, admission, exact identity, corpus and all existing quotas intact.

## Review of root's selected compact implementation boundary

The proposed authoritative typed chunk/random-access builder plus ID-only
optional index is sound in scope. Applying the same helper to layout
uniqueness removes that validator's duplicated numeric-list keys without a
wire-backed parser rewrite. Initial parse charges and materializer wide-parent
reservations stay unchanged pending the separate actual-R parser accounting.
This is architecture approval only; concrete code and final bounds still need
review before execution.

Required invariants are a complete, monotone contiguous indexed prefix and
exact scan of the unindexed suffix after a genuine index miss. If the lookup
itself bypasses or is disabled, scan all required entries. Do not publish an
ID as indexed before its index insertion succeeds. All hash, collision and
fallback comparison/visit work remains metered. Saturation must not append
duplicate required entries merely because a lookup accelerator is full.

Typed equality retains each table's actual identity projection: descriptors
compare compatibility/schema, ignoring witness; bindings compare compatibility
atom/name/goal, excluding descriptor ID; documents exclude derived numeric
features; goals retain ordered hypotheses. Parsed immutable records/vectors
can be borrowed by the uniqueness helper without another key allocation.

Required candidate vectors and chunk growth need checked count, physical and
logical bounds before allocation, with explicit transient-to-required ownership
transfer. Any growth/copy peak must be included in that account. The unchanged
32 MiB optional index/source-cache and actual-transient budget is not a license
to omit a temporary merely because its eventual record is required output.
These constraints were sent to root and implementer before code freeze.
