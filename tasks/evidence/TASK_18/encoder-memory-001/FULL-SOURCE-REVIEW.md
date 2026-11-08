# Independent compact writer/layout full source review

Status: APPROVED corrected source002 for focused 304 validation. The sole
source001 blocker is closed. No further source findings. This is not proof
that the full G/M producer fits, nor functional/performance acceptance.

Reviewed source001 manifest
`539c0924cdc020d4f3eb014516aef30c6d5882ba1097ce13e4aa42145f32b4e5`,
then corrected source002 manifest
`127b38a99a682ced1c0c4d6601016afa84c490aa00c662551e3b7fcc568e70cf`,
product `9072eb149e432a437602b2c699985e2684240d3eb30b43abe422acec3779ec40`.
Independently checked the final seven source/fixture pins, complete patch and
design pins. Existing component reviews are reused for the exact helper,
five fixtures and direct serializer/numeric oracle.

## Closed finding

source001 used atom_span but omitted its definition. Reported immediately to
root and implementer. source002's actual product diff is exactly the restored
bridge: reserve the complete temporary substring before span_text, intern
through the source/physical/count-guarded atom table, then release temporary
ownership. A duplicate is discarded; a new owned string has become an
authoritative required atom before release. This closes the compile blocker.
The original native001 preparation was NOT_STARTED, not a failed compilation;
source/native epochs remain preserved. Actual native002 is root-coordinated.

## Required stores and ownership

The chunk store precharges its directory and each unused fixed-size block.
It never copies a growing array. On adoption, occupied slots and the first
block header transfer to required ownership; remaining spare slots/directory
stay scratch. Count checks precede block allocation. Table candidates and
edge vectors are precharged temporaries; exact lookup precedes adoption, and
count, source-byte, physical-byte and combined-recipe guards precede push.
Duplicate candidates release their temporary ownership without changing IDs.
Rows retain their own count, incidence, physical and transient guards.

Source ledgers use admitted State bytes: unique documents, bindings and goals
are contained in disjoint selected source identities; unique node frames are
selected disjoint occurrences within those goals. Atom source bytes additionally
allow the existing bounded control/witness payload. These are required-storage
bounds, not untrusted expanded-size declarations. Exact physical accounting
starts at 52 bytes and guards every adopted contribution. No scratch limit,
source/admission quota, corpus or recipe bound was raised.

## Index/cache and identity behavior

The exact approved ID-only helper occurs once. Writer authoritative length is
the store's current admitted count; layout uniqueness exposes only its
already-processed prefix. Saturation/eviction therefore cannot hide duplicates
or compare an entry to itself. Shared typed projections correctly ignore
descriptor witness and document numeric features, and bind compatibility/
name/goal independently of schema. Hash/vector/field/fallback visits are
metered; hash/equal/get never reserve scratch while buckets are borrowed.

Source caches are hints. A miss reparses the same immutable input and exact
interning preserves IDs. Their transient tree-path reserve precedes borrowing
the old tree and can safely evict caches; new retained nodes are optional and
borrow source strings/features rather than charging copied feature cells.
Authoritative descriptor lookup precedes witness acquisition, preserving one
witness evaluation per descriptor even when source caches are cleared.
Controls retain exact projected identity and original count/byte limits.

All indexes/source caches close before atom sorting. In-place heapsort changes
only atom table order, preserving original atom IDs in each record. The
optional remap has explicit CRC headroom and a metered exact-search fallback;
only atom references are remapped during the independently reviewed serializer.
Other tables retain first-use postorder. Redblackmap.foldl visits ascending
keys, matching the old dlist observation order without another row list.

## Preserved boundaries and remaining evidence

Verified the V1 owner decoder, V1 outer decoder and raw V2 parser are byte
identical to A. The current captured prefix/signature and public default-V2/
retained-version behavior are unchanged. Later layout depth/reachability,
materializer parent reservations, semantic quotas, certificates, authority,
replay and publication fences carry forward unchanged. The parser 32 MiB
accounting remains intact; its eventual M peak still needs actual evidence.

Verified the prior 298 fixture body is an exact prefix, with the exact five
helper assertions and one numeric assertion appended. The helper and direct
serializer fragments occur exactly once; private staged exports do not change
production signatures. Expected focused coverage is 304 assertions.

No native process, build, extra qualification or framework was started by this
review. Focused execution must pass on this exact source before integration;
the corrected full producer and later performance workflow remain separate
acceptance milestones.
