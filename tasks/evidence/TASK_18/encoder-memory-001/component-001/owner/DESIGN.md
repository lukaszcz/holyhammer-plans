# Bounded typed encoder memory repair

The wire grammar, public identity strings and old V1 path stay unchanged.
Current default V2 writing remains enabled. The repair replaces duplicate
numeric-list keys and simultaneous builder/list/vector/remap copies; it does
not increase the shared 32MiB scratch limit or source/admission quotas.

Each table has one authoritative typed record/chunk store. It adopts a
candidate only after count, exact serialized physical bytes and logical
source bounds pass. Candidates and edge vectors are scratch before adoption.
Occupied chunk slots transfer to required storage; unused slots and directory
metadata remain charged. There is no growing-array copy or second remapped
arena. Atom records sort in place, retaining original IDs; serialization maps
only atom references. An optional numeric remap leaves 4096 bytes for the
existing CRC table and otherwise uses exact metered search.

Input State is abstract, already admitted and bounded at128MiB semantic
payload. Required source ledgers use those actual bytes, not wire-declared
weights: document identities, saved identities and distinct goal strings
are each subsets/contained subfields of that payload. Unique canonical node
frames are disjoint selected occurrences within those distinct goals, so
types+terms share one state-byte ledger. Atom payloads are selected source
fields plus descriptor witnesses bounded by the existing16MiB control quota.
Each table's physical byte contribution is computed exactly before adoption;
header/table counts start at52 bytes and complete owner size stays <=Codec.limit.
Rows retain observation/premise/provenance/incidence/count guards. Source
candidate allocations remain bounded scratch even before a miss adopts them.

The shared optional index stores only IDs. Hash hints never decide equality.
Its complete monotone prefix advances only after insertion. Misses scan every
unindexed authoritative entry; absent/cleared buckets scan all. All hash,
comparison and fallback visits debit existing Work. Mandatory scratch reserve
can clear optional indexes and source caches before retrying, so they cannot
occupy headroom needed by actual temporaries. Source cache misses reparse exact
source bytes and invoke the same interning; they cannot create duplicates.
The fixed eviction registrations remain charged while the meter retains them.

Exact projections are shared between writer and layout duplicate checks:
descriptors(c,s), types/terms with ordered edges, goals with ordered hypotheses,
bindings(compatibility,name,goal) excluding schema, documents excluding derived
numeric features. Layout indexes expose only their already-processed prefix,
never current/future entries. Raw parse reservations and every other layout,
materializer, semantic payload, logical-size and publication fence stay intact.

The serializer consumes the exact pre-counted size and typed table accessors,
without collecting per-node strings/lists or duplicating arena vectors. Final
wire byte buffers retain existing expanded-output precharges; scratch covers
CRC/index/list metadata. Kernel proof/authority/readback behavior is untouched.

Validation reuses the unchanged298 assertions plus five independently reviewed
capacity/collision/eviction/Interrupt helper cases and one actual serializer
numeric oracle (304 total). Final source and execution reviews are required.
No timing gain is claimed by this memory repair.
