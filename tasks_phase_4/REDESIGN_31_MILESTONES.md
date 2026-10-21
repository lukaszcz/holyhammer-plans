# Task 31 prepared-selector implementation milestones

**Superseded, 2026-10-21.** These are historical milestones of the stopped
platform. Follow [PLAN_31_revised.md](../PLAN_31_revised.md) for the owner's
lightweight replacement and relative performance requirements. Do not resume
this artifact implementation from the milestones below.

Implementation checkpoints for the 2026-10-19 owner redesign. None is a
replacement for TASK_31's acceptance criteria, and none is claimed complete.
Existing b891/Q diagnostics describe the historical reconstruction path.

1. **Producer and portable indexed segments.** Generate directly usable
   feature, dependency, count, identity, reference and eligibility data from
   validated canonical inputs. Establish the producer/build/configuration
   authority and immutable publication boundary. Attach handles with bounded
   block access and integrity checks; arbitrary self-claimed headers cannot
   grant validated status. Exercise exact producer parity, malformed and
   replaced blocks, cancellation, relocation and read-only use narrowly.
2. **Exact composed selector consumers.** Use those segment indexes directly
   from the pure learner. Retain segment handles rather than rebuilding
   corpus maps, real weights or complete vectors at startup/first query.
   Preserve scoring arithmetic, accumulation/tie order, candidate pools,
   human-dependency expansion and lazy requested MePo/MeSh work. Check new
   and overlapping ancestor combinations against canonical references.
3. **Public session integration.** Route actual public hammer calls through
   retained attachments and immutable overlays. Preserve configuration,
   extraction-environment, context-restore and freshness fences. Resolve
   theorem values for selected premises. Measure loading-time attachment
   as well as post-load work; instrument forbidden reconstruction seams.
4. **Indexed user recovery and affected updates.** Bind portable snapshots
   to actual store/epoch/generation/committed prefix under the transaction
   protocol. Restart from the bound prefix plus committed suffix, with
   explicit strict recovery for bad/lagging indexes. Cover updates,
   retractions, reset, competing writers, crashes and heap restart through
   affected integration harnesses; retain all existing durability contracts.
5. **Derived production, seal and measurements.** Reuse Task 30's original
   canonical corpus, fixed goals/episodes and stores. Produce new derived
   selector artifacts once, validate their parity and seal a new consumer
   identity. Record precisely which integration/measurement evidence changes.
   Run the required 80 cold observations and repeated warm public calls,
   matched original kNN reference and update/restart cases in isolation.
   Recovery observations remain separate from valid normal attachment.
6. **Acceptance and landing.** Distinct reviews accompany completed source
   milestones; Root validates and fixes every valid finding. Only complete
   acceptance evidence permits the Task 31 main commit and separate progress
   commit. Tasks 32/33 retain their existing fixed cohorts and execution
   identities unless an explicitly justified compatibility change is needed.

## Composition facts checked in the current source

The producer must retain enough exact indexed information to preserve these
rules for new source combinations and overlays, not only one preassembled
whole-library view:

- `hhLearn.training_views_of_ordered_evidence_using` selects the first named
  fact for each exact statement in inventory order, then prepends selected
  facts. Candidate order is therefore reversed. Equal statements belonging
  to different theories can change the representative in a subset view.
- Candidate kNN TFIDF uses C. NB IDF uses distinct document identities D,
  including documents that are not candidates. Each candidate has one
  self-prior. Adding independent per-theory models is insufficient.
- An observation contributes once after exact identity/witness union. It
  requires an eligible, admitted, non-definition, intact witness within the
  original dependency limit and membership of every premise in C. Effective
  NB premises then exclude pure-logic facts. A changed representative can
  therefore change observation eligibility and counts.
- Document/reference ownership, merged witnesses, exact aliases, full-key
  collision checks and shared-ancestor deduplication remain mandatory.
  Hashes locate records; they do not establish semantic equality.

## Chosen composition boundary

Use exact owner/membership indexes and conditional sparse contributions.
The producer may certify an ownership partition only after proving it:
the normal base capture owns its theory's rows, its saved-document subject
contains the scoped owner fact, and a projected observation contains that
document identity. Repeated ancestor handles must coalesce first. Scalar
document populations and feature frequencies may then compose across proven
disjoint owners. Generic overlapping/imported inputs require exact identity
union/membership handling and cannot claim that partition from headers.

Candidate contributions retain statement representative conditions. A
candidate requires its owner and the absence of an earlier selected equal
statement occurrence. Observation contributions additionally require every
premise representative, original witness eligibility and the effective
pure-logic projection. Index conditional contributions by requested
candidate/feature, so the scorer can obtain exact integer counts directly
without constructing a fresh whole-corpus model. Retain a directly usable
population summary for every supported view. A new theory or overlay uses
reverse statement/premise indexes to update affected conditions and counts.

This defines the required semantics, not a claim that a particular condition
encoding, portable representation or query implementation is finished.

Configured-service integration decisions: retain prepared state per service,
bound to its actual options, store, selection, instance and epoch. Keep the
legacy materialized-result API truthful; indexed worker batches and their
durable/current state need no fabricated model bridge. Memory-ready previews
may expose exact pending contributions but cannot authorize history, cursor
advancement or publication. Commit from the real durable predecessor and
rebuild canceled/reset previews from that predecessor. Source validation uses
the separately bound ancestor validation closure; only selected facts normalize
into C. A small HH lifecycle bridge registered before index retirement drains
Session once, unwinds once after dependent gates reopen, and leaves fresh-load
resumption to the later Session callback. Preserve partial-failure/unsupported
behavior without changing the kernel lifecycle API. These decisions authorize
the next narrow implementation batch, not corpus measurements.

## Loaded-binding freshness constraint

`DB.bindl` can replace a sealed theory's bindings without changing its theory
hash or emitting a `TheoryDelta` event. Therefore hash/parent equality and
hook notifications alone cannot certify that attached candidate bindings are
unchanged. `DB.thy_in` enumerates the submap and is unsuitable as a cheap
per-call guard. A narrow opaque immutable per-theory binding snapshot/version
can establish reuse without exposing context-slot internals or traversing
theorems. Completed-load provenance must survive `Context.restore`; changed
bindings invalidate the affected attachment. Late installation or missing
provenance requires a genuine validated baseline or explicit recovery.
`TheoryReader` populates DB before generated `Theory.load_complete`, providing
a completed-load seam. Any foundation changes need affected postkernel tests
and build invalidation accounting, not unchanged prover/platform reruns.

## Next pure-consumer integration constraints

The first artifact API does not yet supply every selector input. Extend its
producer indexes before connecting the public path:

- Expose an ordered iterator over prepared NB feature/count rows. The direct
  scorer must use scalar/indexed counts and preserve each accumulator's old
  feature order. Its source must not call the diagnostic bulk-count exporter
  or restore a corpus-sized `nb_model` before scoring.
- Keep the prediction layout compact: pool exact long identities once and
  reference them with bounded portable offsets/row identifiers. Pack feature
  vectors and sparse rows into pages rather than requiring a separate file
  and full canonical-key copies for every scalar query. Exact identity pages
  remain available for collision/union validation; ordinary scoring should
  primarily read prepared integer arrays. The first boundary fixture's page
  counters alone do not establish whole-corpus storage or query efficiency.
- Preserve ordered human `Dep` expansion, resolvable-name/alias lookup,
  induction/simp/definition/locality metadata and exact candidate order.
  An NB observation's premise set is not the ordered human dependency list.
- Retain a separate exact conclusion identity for MeSh proposition equality:
  current `conclusion_keys` groups alpha-equivalent conclusions, whereas
  candidate statement deduplication uses full statements including hypotheses.
  Do not substitute a full-sequent or document key for this relation.
- Prepare MePo's typed pseudo-constant vectors and raw multiplicity frequency
  contributions. `pconsts_in_term` and `count_term_consts` have different
  traversal/counting purposes. Preserve both and their ordering. The existing
  special-fact logic may resolve/walk the bounded selected shortlist during
  the query; it must not rediscover all corpus conclusions at attachment.
- Keep the dependency direction acyclic: pure selector interfaces belong
  below the artifact/session layer. They can consume explicit indexed views;
  the learner must not acquire a direct dependency on its artifact producer
  merely to replace materialized tables with accessors.
- Integrate generated authority without making early theory modules depend
  on HolyHammer (which itself requires those theories). Trusted generated
  companion/registry modules are one suitable build seam. Keep normal data
  imports separate: choosing an arbitrary base-data directory must not
  implicitly execute an untrusted ML anchor or treat its headers as proof.
  Count any companion attachment during theory loading in total readiness.
- Compose independently produced roots through stable owner/group identities
  and exact global representative/witness/document union. Shared ancestors
  and a new separately generated theory must work without regenerating old
  canonical evidence or requiring a per-user assembled model cache.

These are source-derived integration requirements, not additional validation
rounds. Exercise changed scoring against existing independent selector oracles
at that checkpoint, retain unchanged producer/foundation coverage, and keep
whole-corpus measurement for the completed normal-path integration milestone.

No new full-corpus preparation, profile, measurement run or Task 32 restart
is authorized by this checklist. Execution follows the current handoff's
specific dependency milestone, with focused tests and reused passing evidence.

## Composition and storage decisions for the next milestone

Use stable theory/revision/extraction owner identities and exact pooled keys.
Coalesce repeated selected owners before scalar composition; a source's
opaque validated build binding and the producer's owner-partition proof are
required. Independently produced segments must work together without
regenerating old canonical sources. A generic overlap that lacks this proof
must retain exact identity/witness union rather than sum independent models.
Membership conditions must distinguish artifact-local group labels from
stable selected owners. Resolve statement representatives globally in the
specified owner order, including an earlier equal statement from another
root. A selected ancestor must never count twice merely because two roots
contain it. Do not invent authority from equal headers or hash locators.

Pack prediction rows and sparse counts into bounded indexed pages. Pool long
fact/document/statement/variant identities once per segment and reference
portable row IDs or offsets from prediction arrays; external identities may
be interned locally and compared exactly across segments when needed. A
single file and repeated full canonical key per scalar is not the production
layout. Permit per-owner production from the same validated source capability,
so publishing a new theory does not retain all library indexes at once.
Retain exact identity collision checks and bounded cancellation at the block
boundary. Attachment reads directories only, without loading a row per fact.

The pure scorer accepts explicit callback/iterator views below the artifact
layer. For NB, normalize only goal features once, then stream each candidate's
ascending feature/count rows while preserving the old separate positive,
absent and negative accumulator order and expression association. Do not use
the bulk diagnostic count exporter or restore a whole nb_model. For kNN,
compute C population/frequencies from selected representatives, visit the
prepared sorted candidate vectors in original order and preserve right-fold
sum_real, zero-score candidates and String.compare top-N ties. Query-specific
scans are legitimate measured scoring; a preparatory corpus model/lookup pass
is not. Retain existing canonical learners as independent fixture oracles.

Ordered human dependencies, conclusion-only alpha-equivalence, statures and
MePo typed pseudo-constant/multiplicity inputs must survive production. Their
source-derived requirements above still apply; do not replace conclusion-only
equality with full statement equality or dependency order with an NB set.
After this milestone, actual public capture/session attachment and indexed
store recovery remain required before any sealed full-corpus measurement.

For independently built roots, the document ownership partition does NOT
prove candidate statement classes disjoint. Exact C population may stream
prepared class summaries with O(selected-segments) cursor state and exact
cross-root equality/representative checks. This reads compact summaries, not
vectors or evidence, and constructs no corpus maps or model weights. Evaluate
it once per query, keep C-DF limited to requested feature postings, and expose
this query composition/population work in counters/timing. A retained exact
view generation can reuse its proven scalar until an affected update; header
addition or an approximate hash union is not an alternative. D/DF may use the
separately proved document ownership partition. This does not authorize an
eager model pass at attach or a hidden first-query model restoration.

Narrow implementation evidence should remain proportionate: one frozen private
source commit, actual command/log/exit and concise reuse/cleanup notes suffice.
Reuse existing command-owner helpers where appropriate, but do not introduce
new redundant inventories or per-small-check receipt layers. Durable external
experiments retain their required execution identities and joins.

Retained-runtime build policy for the direct-consumer checkpoint: build the
changed `hhPreparedSelector.uo` production closure (including changed learner,
data, Base and MePo interfaces). Reuse the existing textual `selftest.uo`
loader only if it already loads that closure and current `selftest.sml`; the
actual selected harness must typecheck and execute its new dispatch/fixture.
Do not rebuild the full selftest target merely to regenerate unchanged theory
fixtures after dependency mtimes advance. Two attempted builds reached that
unrelated edge before consuming changed HH sources; preserve their failures,
restore only the six exact qualified companions, and use the narrow closure.
No theory proof, configure, heap or prover repeat is required by those failures.

Direct-reader bottleneck decision: v6's narrow phase output reached all tiny
canonical/owner productions by6.412s, then the first shared-owner parity
remained unfinished after300s. A1MiB functional cache alone did not resolve
it. The pool reader reparses/copies an entire roughly60KiB V leaf for every
integer node. Retire that exact untimed fixture with actual joins and preserve
the passing producer prefix. Fix the reader with lazy, budgeted authenticated
page offset indexes: validate dense V row IDs once per touched page, retain
first ID plus record slices, then address requested rows directly. Parse
framing into slices with bounded polling, charge index/vector/header storage,
and keep oversized work bounded and operation-local rather than retaining it
outside the cache ledger. No attach-wide indexes or corpus dictionaries.
Preserve exact byte comparisons and scoring association. Narrow page/index
reuse, eviction/cancellation and direct-oracle checks qualify this change;
no new producer-format pass, broad suite or full-corpus profile is warranted.

## Public selector pool is distinct from canonical NB C

Root independently checked Session.prepare_selector_rows: append_binding keeps
all current eligible source occurrences, then reverses the accumulator back to
original source order. Its unused seen list does not remove equal statements.
The resulting public selector pool R is different from canonical NB C, which
chooses first full-statement representatives and reverses candidate order.
Preserve both projections. The reviewed direct C-only consumer/oracle remains
valid for canonical views; do not substitute it wholesale for public R.

Produce separate indexed R occurrence/order/population/frequency projections.
Public NB iterates authoritative R order but scores only NB-known entries from
the C/D model; public kNN and MePo use actual R vectors/order/weights. MeSh must
retain unknown names, aliases and conclusion-only equivalence. Generic explicit
thmdata APIs preserve caller-provided pool and weights. This is exact existing
source behavior, not a selector policy change. Keep work counters unambiguous;
no runtime corpus R dictionary/TFIDF context pass. Query-specific scanning and
score state are measured query work. The later original-develop reference must
report any actual differing candidate inputs rather than imply matched pools.

## Public metadata provenance decision

Owner-local simp/induction booleans do not reproduce public stature semantics.
Compose prepared simp ADD/REMOVE actions in target_theories_in order (distinct
from R source order), retain exact REMOVE qualification, save shape-induction
separately, and consult the current owner's actual TypeBase conclusion classes
(or all selected classes when current is NONE). Global definition membership
uses its own metadata generation; unchanged feature/count segments stay shared.

Root approved prepared-selector-public-20261019/METADATA-PLAN.md with genuine
metadata provenance in TheoryReader/LoadableThyData. Late capture of current
snapshots cannot certify data edited before companion import. Keep immutable
import/map receipts coherent with Context restore, reject ambiguous preexisting
merges without deleting data, promote only unchanged Pending input, and mark
ordinary edits dirty. Use actual complete input integrity including sharing
maps; raw sexp reference numbers alone do not bind decoded strings/terms.
Retain only a small origin identity/digest plus current per-tag receipt, dropping
old Pending/readmap graphs after decode. Provider-instance identity and actual
derived AncestryData/DefnBase inputs must bind typed/global metadata. Ordinary
global edits invalidate proof; a proven-parent reset can establish it afresh.
No snapshot-only, header-only or revision-only authority is acceptable.

These additions do not change inference or theorem/.dat serialization. Batch
foundation/public source, rebuild only affected loaders/stock heaps once and
exercise genuine pre-install edits, Pending promotion, restore and public
selectors narrowly. Reuse unchanged kernel/platform/prover/count/cache evidence;
no whole-corpus measurement at this implementation checkpoint.

## Indexed user protocol decision

At private dd614eeb3, Root approved a portable, locally authenticated indexed
user snapshot bound to the actual store/epoch/committed prefix, policy and
immutable page root. The producer authentication anchor is outside configurable
imported base/state data; matching file headers alone confer no authority.
Only strict recovery or a verified predecessor plus validated canonical suffix
can create a publishable generation. Missing local authority uses explicit
strict recovery; it never loses canonical evidence. No arbitrary data ML is
executed and no key material enters a portable heap.

Preserve interior-corruption detection through bounded streaming verification
of actual prefix bytes without decoding historical evidence. A producer-
authenticated exact prefix digest transfers prior strict validation; do not
redundantly reparse or rehash every old frame. Check the needed header/boundary
binding, then strictly decode only the suffix. This is linear prefix-byte I/O,
not constant-time restart; measure it honestly. Warm invocations retain the
proven immutable prefix under the cooperative append/replace contract and use
bounded boundary/suffix freshness checks, rather than rehash old bytes at rank
entry/exit. Cold reopen/commit integrity checks detect unread prefix mutations;
no instantaneous arbitrary-mutation detection is claimed for warm snapshots.
Retain existing locking, sync/acknowledgment,
reset, compaction and lifecycle contracts. Reuse unchanged durability evidence
and test the changed protocol seams narrowly.

Retain exact per-document/observation reverse terms. Base/user overlap uses
conditional signed corrections and exact witness union, not addition of
independently aggregated models. Unchanged base segments remain shared.

Keep the canonical v2 F/O/P/R/S semantics. The plan retains historical evidence;
source/revision/environment changes retract active-view references, whereas
hh_unlearn is the durable reset. A new schema for arbitrary durable retirement
is not justified without a concrete existing requirement that v2 cannot
represent. The proposal in evidence USER-INDEX-PLAN.md is amended by this
decision. Next implementation batch is the prefix/suffix and authenticated
snapshot boundary, followed by exact overlays and real public updates. No
full-corpus measurement or old Task30/32 store modification is authorized here.

Maintenance decision: compaction may explicitly enumerate/materialize validated
USER canonical records under the existing operation budget; no new streaming
canonical-order index is needed. Preserve all inactive history. Normalize,
encode and stage outside the filesystem lock from one verified generation.
Under the full root owner, check actual predecessor integrity/cursor and reject
or rebase an advanced suffix before fsync/atomic replacement. Oversized work
fails before mutation. No base/model enumeration or old journal decoding.
The private U enumerate/prepare/publish path combines its genuine production
provenance with an actual Store publication proof binding exact staged bytes
and source cursor to reauthenticate unchanged index pages. Raw Store receipt
tuples or arbitrary caller-provided records cannot authorize U retargeting.
Publish the matching index/restart hint after canonical replacement; a crash
between them uses explicit recovery. Normal post-maintenance restart consumes
the bound index. Keep canonical durability acknowledgment independent of
index publication success; account for explicit maintenance costs separately.

Active admission decision: a history/regime MAC does not replace Base.sanitize
live checks. Factor the existing relevant sanitizer rules minimally below Base
so canonical and prepared paths share exact raw-input, raw-ID-resolution,
source-proof class/definition/pure and inactive cross-source consistency rules.
Pure indexed expected-row accessors grant no live authority. The opaque active
certificate can be minted only from genuine prepared sources plus actual
Context/namespace and validated changed/imported user records. Its authenticated
binding identifies actual owner/build/root/extraction/regime validation and
retains per-record dependency routes. Matching cold restart reuses this proof;
source/namespace/new-owner changes invalidate affected records only. History-only
or imported generations remain unadmitted until validated. No mandatory base
input traversal, old user replay, arbitrary callback/header signer or duplicated
weaker sanitizer is allowed. Include this with real public/worker integration;
no new broad Base rewrite or corpus validation is justified at this checkpoint.

## Closed-owner production decision after the all-owner census

The reviewed census separates actual guarded rejection from unadmitted formula
sums.95/280 owner envelopes exceed4GiB; deleting all five compact-changed
families counterfactually still leaves70 over. Metadata, sparse fields and
repeated canonical walks all contribute. This rules out another owner-specific
factor patch. The completed17 products remain historical engineering evidence.

Root chose a new private consuming ValidatedSource-to-descriptor transaction,
with one canonical-value/integer IR and a declared thin numeric production
layout. Borrow canonical keys; use explicit uncached exact comparison and deep
streaming codec leaves. Reuse the existing normalization/hash semantics.
Keep owned retained maps and separately bounded union/sort/snapshot/serialization
workspace; reserve before allocation under the same4GiB cap. Replace old
families only against a complete allocation/ownership map for this new route.
Generic reusable Producer/oracle APIs and existing formats remain supported.

The new layout may omit duplicate aggregate compatibility views, but must keep
exact D/O witness/reference terms, source admission/false-mode/raw-resolution
indexes and genuine MePo/MeSh/stature/provenance metadata. Adapt diagnostic and
mixed-format dispatch explicitly: omission cannot mean empty data, and recovery
must retain unchanged prepared sources. Normal prediction cannot reconstruct a
whole corpus model. Stream source/metadata, pool and numeric outputs directly
from the IR, preserving semantic counts/order/eligibility and atomic authority.

One author implements this coherent boundary with narrow codec/cache/budget/
semantic/public-USER checks, then distinct review. No further census, production
relink, full-corpus retry or measurements precede clearance. Preserve fixed
Task30 inputs and Task32 execution. Four superseded producer executables were
retired separately; CLEANUP_31_PRODUCER_ARCHIVES.json records622553776 logical
bytes removed and exact retention amendments. Current producer and all sealed
consumers, source, inputs, roots, partials and raw receipts remain.

## Logical sequence extents and bounded materialization

Actual thin production996086c93 completed67 owners then stopped at words with
one of two indistinguishable64MiB guards. The failed field/length is unknown;
no OOM/4GiB rejection was reported. Distinct result/source review is accepted.
Both producer intern and structural reader currently treat expanded logical
sequence length as if it required one contiguous string. Root chooses:

- Keep IntInf logical S/J extents with exact framing/progress/child-ID/depth
  validation. Encode shared children before applying actual atom-size limits.
- Preserve64MiB materializer/blob and4GiB producer caps. Give remaining actual
  limit failures distinct causes and actual lengths; no blanket cap deletion.
- Compare authenticated pooled bytes through bounded private cursors for index
  collision proofs and numeric cross-root identity/order. Preserve exact bytes,
  ties and checkpoint/cancellation semantics; digests never assert identity.
- Traverse required public/MePo/generic candidate aggregates as indexed nodes,
  preserving API result/order without constructing one expanded whole string.
- Keep opaque JSON admission as its existing distinct bounded consumer path;
  do not add a new parser without evidence that this path is implicated.

One focused author batch and distinct review precede another production action.
A shared-DAG regression must exceed64MiB LOGICALLY with bounded physical leaves,
permit structural traversal and decline explicit overlarge string export.
Reuse unchanged evidence; no further census/profile or canonical preparation.
