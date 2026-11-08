# Structured owner codec v2: first implementation boundary

Status: implemented source boundary, awaiting final source and public-V2
execution review. The ordinary helper/compiler checkpoints passed unchanged
legacy195, then legacy195 plus the approved encoder7; neither exercised the
completed public V2 decoder.

The first increment changes the owner codec and its temporary parser data.
State remains opaque and string keyed. Public identity/extraction signatures,
NB input, admission policy, authority policy, and the default v1 writer stay
unchanged. No global cache or fully lazy identity representation is added.

## Wire boundary

Keep the outer grouped/stamped layout. Outer HHDLTA01 selects the unchanged
legacy decoder; outer HHDLTA02 first preflights all owner payloads, then opens
the logical-size guard and performs admission. Inner payloads likewise carry
HHDLTA01 or HHDLTA02; the new outer supports both. Existing owner-count,
descriptor/witness and stamp rules still apply.
An explicit internal v2 encoder exercises the complete public load path;
production default writing stays v1 until full compatibility coverage passes.

V2 owner payload is magic, checked body length, body, and the existing CRC.
Indices/counts use the existing checked big-endian u32 scalar encoding.
Numeric features retain canonical signed decimal text, checked by the existing
canonical_int path. Text is u32 byte length then exact bytes. A vector is a
u32 count followed by values.
The body contains these tables in order:

1. Atoms: unique ordered exact strings (names, descriptors, raw features,
   provenance payloads). Hashes may accelerate indexing; exact keys decide.
2. Descriptors: compatibility atom, schema atom, optional witness atom.
3. Types: variable(name atom) or operator(thy atom,name atom,child type IDs).
4. Terms: free(name atom,type ID), bound(index,type ID), constant(thy/name
   atoms,type ID), application(earlier function/argument IDs), or abstraction
   (type ID,earlier body ID). Child references are backward only.
5. Goals: ordered hypothesis term IDs and conclusion term ID.
6. Bindings: first-use descriptor ID, saved name atom, goal ID. Identity
   uniqueness uses compatibility/name/goal, excluding schema as in v1; later
   uses may have another schema with the same compatibility. The representative
   descriptor must equal the document descriptor at first binding use.
7. Documents: descriptor ID, anonymous goal ID or saved binding ID, and
   ordered unique raw-feature atom IDs plus the exact numeric feature set.
8. Observation rows: document ID, ordered binding IDs, ordered provenance
   atom IDs, representative provenance ID, base bytes and raw incidences.

Each type/term/goal/binding/document entry is exact and unique. Unused entries
are rejected. Canonical table order is deterministic first-use postorder from
canonical observations; references cannot create forward edges or cycles.
Canonical row ordering is checked against materialized legacy observation
keys, so duplicates/collisions cannot change admission or provenance policy.

## Checked arena and validation certificates

The v2 frontend owns one bounded temporary recipe arena. It parses and checks
node shape, types, application domains and symbol metadata once per exact
recipe. Goal roots separately check boolean sort, binder environment/type,
hypothesis order, depth and reachability; a bound node's validity is never
reused across different root/binder environments merely because its ID agrees.

Private constructors produce neutral and live checked-goal values. Their
constructor is scoped inside Codec; neither a wire flag nor an exported test
function can construct one. A certificate carries the exact arena/root,
descriptor, captured context pointer, environment pointer and mutation serial.
Live certificates additionally retain the namespace fence/readback evidence.
Every use checks the original current-context/generation/namespace fences;
all existing outer final fences remain. Neutral syntax/type proofs do not
stand in for live symbol validation or saved-binding identity matching.

The existing live type/constant validator remains the authority for exact
kernel symbol readback. Shared symbolic parsing does not infer that an
unavailable source binding is active. Current source/target descriptor arity
checks and exact complete captured identity comparison remain required.

The shared validator is split at the parsed-recipe boundary: v1 retains its
lexer, debit sequence and failure order; v2 supplies checked structured nodes.
No v1 owner wire is regenerated and decoded to implement v2. No native HOL
goal needs to be assembled merely to validate or render a neutral recipe.

## Compatibility materialization and shared admission

A checked goal is rendered once into the existing canonical goal-dag grammar,
with the original local first-visit numbering. Saved identities and document
keys are then materialized once per unique table value using the existing
identity/frame grammar. Public strings and exact ordering remain unchanged.
This rendering still traverses each goal; it is an intentional first-step
cost, rather than a simultaneous replacement of every state-map comparator.

Extract a private checked row/table interface from the existing owner decoder.
Both frontends converge before retained and active restoration. The interface
carries original/rebound observations, all canonical premise IDs, effective
premises, exact source keys, witnesses and the original row order. Only trusted
frontend functions can produce it. It explicitly carries source_id_count,
rebound_id_count and the exact ordered rebound_intern map. Effective count
metadata uses source IDs bounded by source_id_count (v1 string IDs; v2 has
separate document and binding ranges in one tagged source universe); all-premise
admission metadata uses canonical IDs bounded by
rebound_id_count. These ID domains are not interchangeable. Per-source target
identity consistency remains checked before a source cache can be reused.
The retained inert fold, selected active fold, shared add admission policy,
duplicate/provenance handling, DF/count
staging, membership staging and final immutable maps are reused unchanged.

Legacy v1 parsing still validates each row in its original order. Refactoring
must preserve that order and its public error/debit behavior, rather than
prevalidating the entire v1 table in a different order.

Loaded owner metadata records its codec version. All constructors and owner
updates preserve it. encode_retained and refresh retain v1 byte identity for
v1 owners and can keep v2 owners in v2; mixed owner versions use the unchanged
outer owner/stamp layout. All-v1 retained snapshots keep the original outer
magic and exact bytes. Explicit v2 encoding supports all owners, saved
and anonymous documents, inactive evidence, provenance and stamps.

## Bounds before allocation and expansion

V1 bounds/debits remain unchanged. V2 never scales allowed logical expansion
only from compressed physical length or trusts a declared expanded size.
Counts are checked against remaining physical bytes and existing hard caps
before allocating table arrays. The combined type/term table is capped at the
existing 4194304 recipe bound; observations/documents/features/premises,
incidences, owners and controls retain their existing bounds.

Before materializing a canonical string, a checked-arithmetic preflight walks
its recipe roots, assigns local IDs, and computes exact framed lengths without
building the string. It checks the existing identity-output limit. Aggregate
logical materialization and semantic payload accounting are capped before the
corresponding allocation, independently of shared/compressed wire size.
Repeated roots/edges retain their logical depth, scope, expansion and work
charges; cached summaries may compute those charges with saturating arithmetic
but cannot omit them. Resource exhaustion and Interrupt discard the arena and
all unpublished owners. No partially validated certificate is published.

The initial preflight uses one aggregate 32MiB charged scratch ceiling for
all owners, not a fresh allowance per owner. Atom/features may remain immutable
wire views until their final allocation is charged. Counts and graph walks
also use the existing absolute work ceilings (new_work Codec.limit); all work
already performed is recorded and must fit the reconciled limits below. An
owner cannot reset aggregate scratch, bytes, references or work counters.

For each owner, collect exactly the legacy gather values (document key,
compatibility, schema, witness, subject identity, premises and origins) into
one exact ordered string set. This includes cross-category equalities; summing
category lengths independently would be wrong. Canonical values are preflighted
with checked IntInf lengths and materialized once, not serialized as a v1 wire.
Let S be this deduplicated set, D descriptors, and R rows. Define:

- strings = 4 + sum over S of (4 + size string).
- descriptor = 16 + (4 if witness is present, otherwise 0).
- row = 36 + (4 if saved subject, otherwise 0)
  + sum over numeric features of (4 + size canonical Int.toString feature)
  + 4 * premise_count + 4 * provenance_count.
- owner_v1_size = 20 + strings + (4 + sum descriptor)
  + (4 + sum row). The 20 is magic8/bodylength4/CRC8.
- snapshot_v1_size = 32 + sum over owners of (4 + owner_v1_size)
  + 16 * stamp_count. The unchanged four-word stamp is 16 bytes.

Reject overflow or sizes above Codec.limit before corresponding allocations.
The v2 physical snapshot must independently fit Codec.limit. Once the exact
logical owner sizes Li and snapshot size L are known, reconcile each owner's
recorded work against the same new_work Li limits: index <= 8*Li, expansion
<= 4*Li; retain the same used counters. A small owner cannot borrow another
owner's allowance. Aggregate preflight work is bounded as well. Use logical L
for the existing outer comparison scan accounting, retaining used counters,
while retaining
existing absolute comparison, expanded-byte and semantic-payload caps. There
is no untrusted expanded-size field. Per-root summaries saturate at the
remaining limit plus one, so compressed repeated edges cannot evade depth,
scope or unfolded-type costs. Failure to fit v2 never changes v1 import.

## Owned files and integration boundary

Primary product ownership: hhLearnDelta.sml from structure Codec downward,
including owner version dispatch/retained encoding. Public hhLearnDelta.sig
is unchanged. Context capture and NBData belong to the independent capture
metadata task and are not edited here. hhDeltaIO stays byte transport only.

Fixtures: delta-codec-test/run.sh and selftest.sml, plus narrowly necessary
persistence selftests. Design/format documentation lives in this evidence
folder initially. BASE.json retains the finite A92 source/fixture baseline;
there are no runtime copies or broad builds.

## Required coverage before default-v2 consideration

Keep the existing v1 fixture prefix unchanged. Add v1/v2 full-state, exact
identity, count/DF, quota, rank and retained-wire compatibility; saved/anonymous,
multiple owners/descriptors, provenance/duplicates, stamps and reactivation.
Reject malformed/forward/cyclic/unused/duplicate recipes, wrong types/scope,
noncanonical hypotheses/rows/features and collision attacks. Exercise physical
and logical expansion/depth/count boundaries, arithmetic overflow, interruption,
authority denial and context/namespace changes during certificate reuse.

Source review precedes the root-granted focused native lane. No timing gain is
claimed. The direct target is repeated symbolic parsing/typechecking and its
per-goal indexes; canonical rendering, state admission and model setup remain.

## Implemented aggregate allocation boundary

Before an owner's compatibility-key materialization, compute K as the sum
of (4 + canonical length) over all its unique used bindings and documents.
Checked layout proves injectivity within both tables, and their distinct
frame tags prove the categories disjoint. These strings are a subset of the
legacy gather set even when arbitrary control atoms equal those keys.
A shared source counter rejects sum K above Codec.limit before the next
owner allocates those keys. Legacy inner01 owners contribute their exact
physical V1 length to this necessary lower bound. The exact final control/key
union and grouped length are still checked and reconciled before admission.

Every used goal belongs to a used binding or anonymous document. Distinct
goals can be assigned distinct such containers, each longer than its goal;
therefore the sum of unique goal lengths is at most K. During a goal render,
node strings, their framed nodes container, hypothesis strings/container,
and the final goal are each bounded by that goal encoding's length. A saved
subject/features container is likewise contained in its binding/document.
These fixed render intermediates keep the original cumulative expanded-byte
precharges before allocation. The expanded-byte limit is not an allowance to
allocate unpreflighted source keys. Source K is independent of rebound target
identities, which retain the existing output and admission payload limits.

The meter also shares the 128MiB semantic-payload counter before materializing
V2 owners, and shares initial scratch, expanded bytes and aggregate work across
all arenas. Mixed inner01 semantic admission still uses the original decoder
and aggregate totals after every owner; no V1 error/debit order moves.
Required fixed-field typed graph data is created only after exact logical
and payload preflight, under reconciled work/recipe/depth/edge bounds. Optional
symbol certificates, row caches, indexes and rendering metadata use the shared
32MiB scratch counter. No second graph or per-root environment cache is exempt.

Retained snapshots preserve both outer envelope and each inner owner version.
This includes an empty outer02 and outer02 containing only inner01 owners.
Default encode_snapshot still emits01. Explicit private V2 writer seams drive
the compatibility fixture; no public signature changed.

Final focused fixture composition is unchanged195 + reviewed encoder7 +
reviewed compatibility83 + four aggregate/outer-version checks + three
owner-policy/layout/mixed-overflow regressions + two wide-arity checks = 294.
The eight fixture-only probes precede real following capture/certificate
fences; production source contains no global event hook or trusted flag.

## Frontend002 review fixes

A mixed envelope may discover aggregate semantic overflow after decoding the
next bounded V1 owner, as legacy grouping does. It never publishes Stored
before all exact aggregate totals pass. Inner01 is parsed/admitted exactly
once on its original path; there is no second V1 semantic summary parser.
The mixed overflow fixture combines a valid inner01 owner with an exact-limit
inner02 owner, requires Resource "aggregate owner quota", preserves prior
stored bytes and exercises successful subsequent recovery.

V2 uses the existing feature-hash helper with count/bytes set to zero, selecting
its exact span_hash fallback. It retains no optional feature-result cache;
V1 helper and callers stay unchanged. Origin/certification arrays now reserve
scratch before allocation; the neighboring row arrays retain their prior
bulk reservation. Schema-independent binding interning is checked directly
at the layout/materialization seam with a valid positive. The representative
and duplicate-key negatives use that same seam, so an outer owner gate cannot
mask missing layout checks. The public positive uses two separate owners;
the two-descriptor single-owner wire is explicitly rejected.

## Frontend003 resource fix closure

The Oper renderer reserves its known parent field/list metadata before
traversing arguments or building Number/list/reversal values. Its reserved
emitter does not charge that parent twice; children share the same metadata
lifetime. The neutral wide-type positive and exact scratch-rejection case
exercise a two-argument control and a 360000-argument parent respectively.
Outer02 reserves raw stamp tuples and accumulator/reversal lists before
construction. This initial metadata reservation remains held through
publication, so later phases cannot reuse its space while those temporaries
may still exist. V1 remains unchanged. All five reviewed fix groups are now
included in this source epoch; frontend001 and frontend002 remain immutable.
