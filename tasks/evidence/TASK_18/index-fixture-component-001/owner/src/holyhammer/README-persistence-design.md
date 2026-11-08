# Learned delta persistence: selected boundary

TASK17 implements the internal snapshot codec, retained evidence store,
filesystem helper and restricted trusted authority seams described here.
They are not yet an automatic public restart lifecycle. Accepting an
observation remains an in-memory operation; ranking does not save or load.
TASK18 owns public lifecycle integration and its acceptance measurements.

The snapshot stores learned evidence, not a theorem library, baseline
statistics, rankings or a worker queue. It preserves exact document and saved
premise identities, complete provenance sets, and a representative origin.
Equal-statement saved aliases and anonymous subjects remain distinct.
Inactive evidence uses the same representation and aggregate quotas.

A process-local compatibility serial cannot establish cross-process
compatibility. The selected portable authority design has import and local
parts. The import part contains ordered theory names, parent edges and
SHA-256 of the exact bytes parsed by a trusted reader. The
target local part is a canonical, length-framed stream of the current theory
name, every live current declaration and signature, definitions and axioms, DB
slots including binding names and metadata, and the ordered theorem-valued ML
namespace. For each theorem encode its normalized hypotheses and conclusion,
tags and oracle-relevant metadata. Namespace aliases and distinct saved
bindings remain separate. Hash each bounded stream using SHA-256 and retain
the resulting fingerprints, versions and referenced learned identities, not
the theorem library. This explicitly assumes SHA-256 collision resistance
and a trusted loader and installation; digest equality is not mathematical
byte equality.

A trusted capture must snapshot `Context.snapshot`, current theory and
DB slots and `mlThmData.unsafe_namespace_thms`, serialize the normalized
live values with unambiguous tags, lengths and deterministic ordering,
and compare snapshot identity and exact ordered object pointers again
before publication.  The witness must include all semantic metadata
affecting admissibility, not just a pretty-printed statement. On load,
independently derive the live fingerprints, check the complete parent
closure and schema versions, then resolve each referenced saved name and
compare its full exact identity before rebuilding keys under the current
descriptor. Locally saved proofs and ML namespace values are eligible after
an identical context is recreated; changed or unwitnessed contexts stay
inactive. Capture is serialized with all HOL and namespace mutations. The
restricted implementation exposes opaque authority witnesses and checks
freshness on use. Its trusted replay, bootstrap and metadata coverage limits
below remain material; codec fixture measurements do not establish arbitrary
public restart compatibility.

Persistence authority requires `hhLearnDelta.persistence_context` or a
successful `persistence_context_of` promotion of an existing ordinary
context. Both fence exact namespace value objects and observed writes; the
latter avoids rebuilding the context's facts. Ordinary context construction
captures an opaque observer fence in constant time, but does not scan the
namespace or itself issue authority. A context constructed in an observed
command can promote only after commit and only while its context and observed
namespace remain unchanged. Extension carries an eligible fence without
authorizing an uncommitted command. Context mutation, observed namespace
ABA, unavailable observers and oversized namespace snapshots fail closed.
Trusted witnessed rebase refreshes the context fence but does not erase the
namespace fence. Raw namespace and command bypasses are unsupported.

The existing `DB.listDB_in` enumerates the named-theory map, not its
separate local or reverse maps. Current-context pointer rechecks detect a
`store_local` mutation in one session but do not enumerate local entries for
a portable witness. The implementation adds bounded local-binding
enumeration and mutation journals for the restricted authority. Unavailable
or uninstrumented local
data cannot be silently certified.

The import reader needs a one-read seam: open each source once, hash the
actual byte stream as it is consumed by the decoder, and bind the resulting
digest to that decoder result before making the imported tables visible.
Wrapping `TheoryReader.load_thydata_fn` and hashing its path separately is
insufficient because the path can change between reads. At heap creation,
install the same witness for preloaded imports and retain their initial
live binding/signature/axiom identities. For later imports retain the
original name-to-theorem and metadata results and compare live imported
slots and signatures against them; `Theory.hash_in` alone cannot detect
`DB.bindl`.  Unobserved or alternate readers, missing bootstrap coverage
and unsupported metadata are inactive, not silently trusted. The restricted
one-read reader and bootstrap record this evidence, but do not make arbitrary
alternate loaders or pre-existing heap state trustworthy.
Complete transactional import and public startup costs remain open.

For local portability, the trusted lineage begins at the certified import
root and records a length-framed, ordered stream of every successful
declaration, definition, axiom, retirement/recreation, DB binding and
namespace mutation, with complete canonical parameters and resulting
declaration identity references.  Assign deterministic lineage-local
identifiers by event position; never use a process-global kernel epoch
or pointer as a portable identifier. Fingerprint the event stream and its
root with SHA-256 under the stated collision-resistance assumption. During
a trusted fresh replay, instrument the same mutation APIs, bind each
live kernel object to its corresponding newly emitted lineage-local
identifier, and require an identical event stream fingerprint and exact
live binding/signature/metadata checks. A delete/recreate adds distinct
events and cannot equal the original lineage. Capture must reject gaps,
unobserved direct mutation, unsupported APIs and foreign theorem-valued
ML objects whose source lineage cannot be established. A restricted
observed-replay local DB fixture now demonstrates this approach for a saved
proof and local entries, including actual localmap enumeration and failure
after delete/recreate. It is not the complete production facility. It assumes
a trusted reader root and installation, observed replay with controlled inputs,
serialized callers and immutable trusted files. Its Poly/ML weak journal
anchors can be collected, in which case capture fails closed; pre-existing
large local-map enumeration has no measured hard setup bound. Unsupported
mutations, raw bypasses and incomplete lineage remain inactive. A trusted
replay must reproduce the same logical events and imports; otherwise retain
those records inactive. The SHA-256
witness does not itself authenticate the replay producer or authorize
arbitrary theorem-valued objects.

The current reader seam does not guarantee a complete transactional import:
its existing decoder can expose partial import state if decoding fails.
Unsupported or incomplete reader provenance must not issue authority.

A successful compatible load builds a private candidate, validates it
and rebases its document and premise keys using the *current* context. A
changed or unavailable witness retains the original evidence inactive. Do
not treat session serial equality as proof of compatibility. Preserve all
evidence and provenance. Distinct authorized owners may rebind to one active
proof; they remain distinct in retained storage while the active
projection deduplicates the proof. Installation belongs to the caller and
must publish only a complete candidate.

No stored feature hashes, runtime epochs, counts, document frequencies or
active flags are accepted from the file as authority. A loader validates
canonical framing, ordering, references, goal encoding and all existing
semantic limits, then recomputes feature hashes, activity, counts and
document frequencies in a private candidate. Incompatible revision, schema,
saved subject or premise leaves the evidence inactive; it is retained
for a later compatible context.  A malformed or unsupported snapshot
fails without changing the installed state.  The caller must certify its
context and serialize context mutation with load.  Loading does not create
a theorem from untrusted text or authenticate provenance.  The snapshot must
be trusted bytes from an authorized prior save in a trusted directory. CRC32
detects accidents, not forged records: a forged snapshot can fabricate proof
observations, since the loader does not recheck proofs. The internal codec
and `stored` APIs provide the necessary restore seam;
`observation_entries` alone omits provenance, raw features and inactive
descriptors and is not a persistence representation.

`hhDeltaIO` implements bounded whole-file replacement in an existing,
trusted parent directory. It writes an immutable snapshot to an exclusively
created sibling, handles short writes, syncs and closes the file, validates
readback, renames it
atomically over the target, then syncs the directory. A success receipt is
issued only after all those steps. Before rename, a failure leaves the old
target intact; a failure after rename reports publication with uncertain
durability, and the complete new target may already be visible. Never
unlink the old target as a replacement fallback. Orphan temporary files
are ignored, not replayed.  Durability assumes a local filesystem and
OS that honor same-filesystem atomic rename and file/directory fsync;
it is not a claim about failing hardware or network filesystems. Caller
serialization covers save, load, updates and reset; concurrent writers
and automatic saving are unsupported. The current codec implementation uses
process-global metering and comparison hooks: callers must also serialize all
`hhLearnDelta` calls against every codec operation across threads.

The TASK18 lifecycle must make successful load, including an empty snapshot,
atomically install a fresh owner lineage and publication fence and invalidate
all pre-load captures
and receipts; no serialized epoch is reused. A failed load must leave the
prior state, fence and handles valid. The installation and fence update must
be masked as one publication operation. A missing file is reported as missing;
access errors, oversized input, malformed input and unsupported versions are
errors, never an empty learner. Read-only load and in-memory learning work
without saving. Reset discards active and inactive evidence and advances the
owner epoch; it remains volatile until an explicit successful save. Normal
startup neither discovers nor imports legacy stores. Storage does not run
on a ranking call.

Historical TASK16 prototype evidence: the fixed fixture's independently
reconstructed R/M states completed
exact round trips with all observation, provenance and count fields checked.
For M, the snapshot was 108,286,043 bytes; durable prototype save took
2.156712 s and fixture-context construction plus load/rebind took 29.858257 s.
The separate TASK15 MaSh screen leaves 13.658831362 s of projected headroom.
A later instrumented public M sample measured 26.181343 s for complete
fixture-authority restore, including 24.888200 s of codec decode/rebind; its
remaining 1.293143 s includes receipt and snapshot checks and certification
of 8,534 live bindings. Its 286 per-file hashes took 0.033639 s and the
ledger seal 0.001517 s, including hashes precomputed for two kernel imports.
Adding that entire measured non-codec difference and all measured hash/seal
time to the earlier projection leaves 12.330532362 s. This combines different
single-process samples, may double-count work, and is an engineering design
estimate, not a mathematical bound, integrated-startup result or p95 claim.

A separate single 279-file read/SHA sample took 0.034464 s and excludes
certification, installation and rebind. The prebuilt public-startup sample
and kernel-base sample have complementary omissions and cannot be combined
into a proven pass: the first omits earlier reader hashes, while the second
charges ordinary base replay and omits two precomputed kernel-event hashes.
These earlier samples are prototype evidence, not acceptance of the final
integrated startup. TASK17 implements the internal components; TASK18 still
requires the complete public lifecycle and its acceptance tests.

A later instrumented M trace recorded a 58.209750496 s partial charge,
5.284449504 s below the separate 63.4942 s TASK15 median postload ceiling.
That figure adds a separately built heap's traced union to one current-process
sample; it is not a single-process measurement, statistical upper bound or
complete startup result. QUse hook initialization in the parent image is
unmeasured, and aggregate QUse/Context counts do not establish a complete
event inventory or coverage of unexecuted paths. The trace does not establish
TASK18 certification. Its controlled trusted-loader and serialized-caller
assumptions and all public-authority limitations remain.

The optimized grouped codec before the incidence-credit change was measured
in a controlled fixture-authority M sample. Its 8,192-observation snapshot
was 108,318,864 bytes; durable save
was 28.572466 s and read plus decode was 24.362993 s. The independent
incidence-limit fixture saved and restored 16,777,216 incidences. These are
individual fixture samples, not p95, full public startup or proof that every
combination of semantic limits fits the operational work budget.

## Versioned snapshot and limits

Choose one snapshot, not an append log. New snapshots use `HHDLTA02` by
default. The decoder accepts both `HHDLTA01` and `HHDLTA02`; `HH16P019`
identifies the measured fixture format only and is not accepted. Retained
snapshots preserve their wire format: saving a loaded V1 snapshot does not
automatically migrate it to V2.

Both versions use four-byte unsigned big-endian lengths, counts and
references. The outer envelope is the eight-byte magic, a four-byte body
length, the body, and eight lowercase hexadecimal CRC32/ISO-HDLC digits over
the preceding bytes. Require exact EOF. The outer body starts with the common
group marker 1, followed by a counted, ordered list of at most 64 independently
retained owners and a counted stamp table. The owner limit is an additional
operational bound. Owner payloads are independently checksummed.

V2 uses snapshot-local tables of atoms, descriptors, types, terms, goals,
bindings, documents and proof rows within each owner. Types and terms form
shared typed DAGs; goals and saved bindings refer to those shared recipes.
Documents refer to a saved binding or an anonymous goal and retain raw and
hashed features. Rows refer to documents, complete premise bindings and
provenance atoms. Sharing changes the wire representation while preserving
exact identities, complete proof evidence and the existing validation and
quota rules.

Legacy V1 owners use counted `HHDLTA01` payloads. Their bodies contain a sorted
unique interned-string table, a versioned descriptor
table and sorted proof records. Each nonempty owner has exactly one
descriptor: its original compatibility and schema plus an optional portable
witness. A missing witness is session-only and cannot authorize restored
evidence. Proof records contain the document key, descriptor reference,
optional saved-subject identity, hashed feature list, complete premise
identity list, nonempty provenance set, explicit representative provenance
reference, proof-reference byte base and incidence field. Signed hashed
features use canonical `Int.toString` bytes in counted strings. The parser
checks representative membership and rebuilds hashes and quota charges.

Stamps are four-word owner, proof, origin and sequence references, sorted by
owner and proof, with unique positive sequence numbers. Each refers to an
existing origin in the corresponding owner. They preserve the projection's
latest representative when several authorized owners map to one current
proof. A stamp for an inactive owner is retained but does not activate it.
Owners retain evidence independently; a live proof shared by authorized
owners contributes once to the active projection. A duplicate received under
a different witness is recorded in that witness's owner. If a suitable owner
does not exist, the update creates one. Counts and payload quotas apply to
the sum across all owners, including inactive ones; repeated evidence in
separate owners consumes quota separately. Descriptor and stamp control data
share the 16 MiB limit, and stamps are limited to 8192. Unsupported versions,
ambiguous or invalid references, noncanonical ordering and unused table
entries fail transactionally. CRC detects corruption, not malicious changes.

For inactive foreign recipes, check types, binding scopes, unique canonical
postorder and reachability without constructing unavailable HOL constants.
The codec's neutral hypothesis comparator follows `Term.compare`:
constructor rank, qualified kernel names (name then theory), type and child
order. Its omission of process-local epoch is justified only by the trusted
premise that each source observation was captured fresh in one context,
where one qualified symbol has one current epoch. A fabricated or untrusted
snapshot could lie about that premise; CRC and neutral comparison cannot
authenticate it. On compatible activation anonymous goals retain the same
exact typed DAG grammar and identity. Every distinct type recipe is checked
with current kernel constructors, in postorder from already checked child
types; every distinct constant instance is checked with `mk_thy_const`.
Constructor readback must preserve exact variable names, qualified symbols
and ordered type arguments. Readback type equality is metered, with pointer
shortcuts; no unbounded kernel type comparison is used there. Constant
matching retains its saturating unfolded-type precharge before each kernel
call, even when its native type was already cached. Shallow type construction
charges nodes and edges rather than repeatedly charging every unfolded
prefix. A compact type DAG cannot bypass the matching work limit.

No binder-dependent native goal assembly or full text re-encoding is needed:
the neutral typing/scope checks establish the term structure, while unique
exact recipes, strict hypothesis order and first-visit canonical postorder
determine exactly the numbering and bytes emitted by `goal_text`. Kernel
free-variable construction adds no name restrictions; structural application
typing and de Bruijn scope checks cover its combination/abstraction checks.
Live symbol validation and readback rule out constructor normalization.
The corrected previous roundtrip validator is retained as a fixture-only
oracle for valid/malformed language comparisons; it is not a public fallback.

A saved goal can instead use the exact statement of its captured up-to-date
theorem after full identity equality. Its neutral goal checks and source/
target arity accounting still run. Authority is certified before activation;
the final guard checks context identity and mutation generation, not a new
authority certification or namespace scan. Namespace mutation remains
serialized with decode. Removed work is not charged, so which valid inputs
hit a resource limit can change; fixed limits remain in force.
Keep original inactive records when symbols are missing; never invent
constructors.

A restricted two-process fixture uses a distinct reserved private alias
`@hh16.private.v1/foo` and schema `HH16.private-alias.v1`; it does not
reinterpret ordinary `namespace_tagTheory.foo` global bindings. It pins a
trusted bool.dat digest and private alias lineage, checks the imported TRUTH
binding, and uses a process-local Context mutation fence only for freshness.
It saved and reactivated one real imported-binding observation. Its preloaded
heap, trusted executor and saved bytes remain assumptions, and it does
not authorize the public global-namespace workflow. The earlier fixture
consumed a witness with known interruption defects. A new fixture uses the
corrected reviewed witness and passes injected interruption and failure
rollback checks; that does not prove arbitrary asynchronous interleavings
or provide a general authority.

The restricted authority issues an opaque `HH-AUTH-2` commitment binding its
portable lineage and namespace witness to the exact compatibility descriptor
and schema. A missing portable witness cannot activate a saved owner. The
compatibility string on its own, including any session serial, never
certifies a foreign process. Fixture authority strings do not establish the
production witness or public restart path.

The codec applies one comparison-scan budget across the entire snapshot,
including all owners. Decode derives it from the actual outer wire size.
After validating an owner's proof records it grants scan credit for rebuilding
the retained and active indexes: 256 bytes per validated feature-premise
incidence, capped across all owners at both the aggregate incidence quota and
the outer wire size. The extra scan is therefore at most 256 times the wire
size and 4,294,967,296 bytes. A forged incidence count is rejected before it
can grant credit. This permits the independent incidence-limit fixture, whose
long common document prefixes require repeated exact comparisons; it does not
guarantee every semantically bounded pathological state fits the work budget.
Encoding starts with a capped state-size-derived provisional bound, then
checks the accumulated scan against the final exact wire size before
returning. The selected policy includes a fixed floor, so it is not strictly
linear for small files. The codec has separate semantic, wire, bounded
scratch and operational work/byte-scan limits. These policies
can reject a pathological state that satisfies semantic quotas; errors must
preserve the
prior state rather than drop evidence. Its counters meter selected operations,
not all library work, CPU or allocation, and are not comprehensive hostile
resource or process-OOM protection. The codec reports resource failures
transactionally.

The codec masks interruptions while installing and restoring its private
restore-step and byte-budget hooks, and restores
the safe form of the caller's interrupt attributes during the actual
work.  `Thread_Attributes.with_attributes` converts `InterruptAsynch` to
`InterruptAsynchOnce`; exact asynchronous-mode preservation is not claimed. A
TASK16 current-prototype-016 test queued a real self-thread interrupt while
the restore hook was installed and checked propagation, cleanup and subsequent
load. The final grouped-codec fixture injects `Interrupt` through its test
authority before restore-step hook installation and checks codec-guard
recovery and a subsequent load. It does not interrupt that restore hook or
repeat the prototype's asynchronous self-thread interrupt test. These checks
do not
establish a supported concurrent API or production owner fence. The resource
counters meter selected operations rather than every instruction or allocation.

The loader derives rather than trusts feature hashes and quota fields. It
parses the exact framed document key to obtain its raw feature strings,
schema, compatibility and subject, verifies consistency with redundant
fields, hashes features using the declared extractor version, and recomputes
per-proof and global accounting exactly as `hhLearnDelta.add`
does. Charge each provenance from its own framed bytes; do not associate
the latest delivery's byte count with the first sorted origin. Validate
all framing, references, canonical ordering, set uniqueness and provenance,
reject unused entries and duplicate records, and perform all checks before
publication. The production codec performs these checks and separates
retained inactive state from the active projection. Fixture round trips do not
establish the
complete public lifecycle or authority outside the supported trusted replay.

Keep the existing limits: at most 8192 documents or observations, 512 raw
features per document, 128 premises and 4096 incidences per observation,
16777216 total incidences and 128 MiB semantic learned payload; inactive
records and every provenance count. The source eligibility cap remains 20
original dependencies. Bound descriptor/control data separately at 16 MiB,
at most 8192 referenced descriptors, and the whole file at 272 MiB including
header and CRC. Perform checked lengths and arithmetic before allocation.
A valid in-memory state may exceed the wire or scratch limit; report a limit
failure transactionally and do not prune it. Implementations must impose
an explicit bounded scratch/work limit and report it as a resource failure.

Portable records use the SHA-256 witness above rather than session serials.
Keep original portable and inactive records, and privately derive a current
session projection only after the trusted witness matches; do not rewrite
foreign evidence merely to fit the current session. Remap exact saved
names and their structural statements to the current descriptor, preserving
aliases, anonymous subjects, raw features and every provenance. Preserve
independently owned records when several map to one active proof.
Reject malformed or conflicting references transactionally. No saved count or
local serial authorizes activation. The fixture prototype uses an explicit
trusted fixed compatibility string supplied to `hhLearnDelta.context`;
it tests the codec, not the new portable witness or public restart path.

## Restart and implementation work

TASK17 provides internal `hhLearnDelta` snapshot and retained-store APIs,
`hhDeltaIO` bounded file operations, and the restricted reader, observer and
authority seams. Save results distinguish `Saved`, `NotPublished` and
`PublishedUncertain`; the completion callback reports publication while
interrupt delivery is masked. The caller must consume its result and update
its own publication bookkeeping under the appropriate interrupt mask.
Missing files are distinct from read errors and malformed snapshots.

The authority requires a trusted bootstrap and serialized observed replay.
It is not an authentication service for arbitrary descriptor strings,
fabricated contexts, raw compiler or loader bypasses, or forged snapshots.
A supported witness is checked again for freshness at capture and use; absent
or stale authority retains evidence inactive. Weak journal anchors can be
collected, causing fail-closed rejection. Reader failures are not a complete
transactional import, and supported replay does not cover all possible HOL
mutation paths.

TASK18 must integrate explicit load, installation, save and reset into the
public lifecycle, including atomic publication of the candidate and its
lineage fence. It must measure a complete public fresh-process startup and
first selection using the final integrated sources and representative inputs.
Historical fixture and prototype measurements above are not a substitute for
that acceptance result. A real process kill or injected I/O error tests the
implemented protocol, not hardware power-loss behavior.
