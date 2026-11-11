# Phase 4 implementation plan: persistent learning

**Current replacement scope:** remove the persistent selection platform and
redesign lightweight learning around matched `develop` kNN performance for
every method. Local execution is autonomous under the common contract;
replacement implementation remains incomplete.
[PLAN_31_revised.md](PLAN_31_revised.md) supersedes the architectural and
Task 31 execution requirements below where they conflict. Existing completion
records remain historical evidence, not a reason to retain the machinery.
Do not resume artifact production or Task 32 from historical commands.

## Active replacement architecture and performance contract

The [revised plan](PLAN_31_revised.md), [local task index](tasks/TASK_INDEX.md)
and [TASK_02 decisions](tasks/evidence/TASK_02/DECISIONS.md) are the active
replacement specification. TASK_02 autonomously adopts L1/D1–D5 policies;
local TASK_03–27 proceed when predecessor evidence passes, without owner
approval or A1 resume receipt. TASK_04 previously froze contract v1; its
supporting evidence and applicability to current source must be requalified
without loosening that contract. The prospective
[population amendment](tasks/POPULATION_AMENDMENT.md) governs qualified current
inputs when old exact material is unavailable. The sandbox-scoped common contract retires host
ownership/worker-stop and exclusivity gates:
manage only task-launched processes, with observable limits/noise and no
privileged probes. No pre-existing worker cleanup is an acceptance duty.

- Use direct HOL theorem data and existing kNN scoring/dependency semantics;
  provide kNN, MePo, NB/MaSh and MeSh without method substitution. Construct
  only requested methods. Check local theorem/context/namespace freshness.
- Consume verified proof observations as sparse affected-count updates.
  Preserve distinct-eligible-proof-once, exact identity/feature variants,
  revision compatibility and checked minimized-proof admission. Observations
  do not create anonymous kNN neighbors. Preserve independent prover,
  translation, scheduling, reconstruction and evaluation improvements.
- Declare realistic and maximum supported learning state/growth, memory,
  update/reset and overflow outcomes. Do not silently drop observations.
- Keep ranking independent of storage. After M3 all-method performance success,
  TASK_16 chooses one minimal persistence boundary from measured size/save
  costs; no format, journal/snapshot pair, cache service or worker is prescribed.
  In-memory acceptance is not durable save. Adopt explicit human acquisition
  and explicit saving, single-writer caller-serialized access, volatile reset
  until save, and retained inactive incompatible evidence. These agent-made
  decisions explicitly replace automatic saving, multiwriter safety and
  durably completed reset; malformed/unsupported load preserves file/memory.
- Compare every method in empty and representative nonempty normal state with
  pinned natural develop kNN and separately labelled matched-candidate kNN as
  needed. Measure process-to-result, post-load first result including setup/
  restore, real warm public calls, batch, load work, RSS/I/O and updates/restart.
  TASK_04's frozen numerical/noise/per-goal/state/matrix contract requires
  <=1.10x median AND p95; requalify evidence for the consumed runtime.
- Retire generated whole-library canonical catalogs, prepared selector/image
  banks, layered caches, metadata-only attachment/zero-rebuild counters,
  snapshot-plus-tail restoration, source-admission/allocation ledgers and
  learning-service/worker/heap lifecycle requirements as replacement mechanisms.
  Retire the <=10-second/80-run artifact gate, not by claiming it passed.
  No automatic legacy-store discovery, migration or restoration is required;
  legacy stores are unsupported and optional offline migration is outside the
  local series. See TASK_02 for historical-section dispositions and testable
  adopted policies.
- Old TASK_32 stays paused with its C7 epoch identity recorded; its original
  runtime and state are unlocated. No replacement learner may enter that run.
  Out-of-scope effectiveness and held-out experiments require separate
  authorization, declared epochs and isolated stores. Local TASK_03–27
  engineering work remains autonomous under the common contract. TASK_33
  retains matched restart,
  statistics and loss-investigation duties. TASK_34 audits the final product,
  documentation, evidence and actual fresh-process workflow, after replacement
  Task 31 and the independent evaluation duties pass. Local TASK_27/Task 31
  closure alone does not close Phase 4 or implement the Phase 5 live producer.

## Historical plan and previous implementation status

**Everything below this boundary is the historical 2026-09-07/2026-10-19
specification.** Its numbered architecture/performance sections, imperatives,
work packages and acceptance criteria are not an additional active replacement
contract. P4-1–P4-5 approvals remain approval history; retained semantic intent
and adopted behavioral changes are explicitly distinguished above and in
TASK_02. Keep old results and sealed evidence in their original epochs.
Do not execute commands below as current instructions.

Status: implementation in progress; owner decisions recorded 2026-09-07;
build-generated selector redesign approved 2026-10-19.
Task acceptance and landing evidence are tracked in
[PROGRESS.md](tasks_phase_4/PROGRESS.md). Earlier implementation measurements
remain historical evidence; the redesigned normal path is not yet implemented
or certified.
Owner: Łukasz. Parent: [Sledgehammer parity plan](PLAN_sledgehammer_parity.md),
section 7 Phase 4, and decisions D4–D5.

This plan applies to HOL4 commit
`ff9c30e5196532918da5edd54745f6244dda3717`. New implementation work branches
from `origin/develop` and incorporates the required completed Phase 0–3
changes; a checkout without those interfaces is not an implementation
baseline. PRs target `develop`. Do not modify the parallel HolSmt project.

Paths below are relative to the repository root unless linked otherwise.
New module names and signatures below are proposed implementation APIs,
not claims that those modules already exist.

## 1. Outcome and phase boundary

Phase 4 makes learning evidence persistent and reusable across sessions.
Built theories supply generated base records. User theories and approved
proof observations supply a per-user journal layered over those records.
The learner consumes an immutable, revision-compatible view of both.
Integer features and trained indexes are disposable derived caches.
The normal path attaches build-generated, directly usable selector data.
Canonical evidence is the durable rebuild/audit representation; ordinary
startup and premise selection must not reconstruct the whole evidence corpus.

The implementation must provide:

1. `hammer-learn-base`, callable independently, through an optional
   `bin/build` target, and by `hhEval`, with explicit theory coverage.
2. Build-generated selector artifacts attached to their loaded theory
   builds, avoiding whole-library feature extraction, canonical decoding,
   validation and model rebuilding on the normal path. Missing or invalid
   artifacts use an explicit recovery path.
3. Incremental human-proof learning, persistent user-theory records,
   duplicate-proof suppression, model publication, and background commits.
4. A reconstruction-verified, minimized-proof consumer contract for
   Phase 5, exercised using kernel-checked fixtures in Phase 4.
5. `hh_learn`, `hh_unlearn`, and `hh_relearn`, with defined asynchronous
   completion and reset semantics.
6. Isolated chronological evaluation, persistence/recovery tests, and
   separate measurements of cold attachment/readiness, warm per-goal
   selection, and changed-state updates on a sealed corpus/machine profile.

Phase 5 supplies live minimized-proof events. Phase 4 does not move the
preplay ladder or prover minimizer into this phase. The existing
`hhSchedule.suggestion.lemmas` field is the original ATP-used list even
when reconstruction minimizes its tactic text; it is not a substitute
for that future producer. See
[hhSchedule.sml](../src/holyhammer/hhSchedule.sml), lines 420–438, and
[hhReconstruct.sml](../src/holyhammer/hhReconstruct.sml), lines 39–54.

The parent already chooses an append-mostly journal, background learning,
base files, state location, and stale-base fallback. This plan implements
those choices. It does not add a database service, external learner,
new ranking algorithm, or global definition-based identity system.

## 2. Owner decisions and delegated details

The owner requested that only major architectural decisions be surfaced
and delegated smaller details to implementation-planning judgment.
The following five choices were presented separately with alternatives,
pros, cons, and one recommendation, and explicitly approved.

| ID | Approved choice | Consequence |
|---|---|---|
| P4-1 | A: revision-scoped reuse | Keep historical records; activate only records compatible with the theory revisions on which they depend. A changed theory may invalidate otherwise unchanged facts. |
| P4-2 | C: canonical feature strings plus derived integer caches | Durable evidence survives a change of integer hash regime; compatible integer caches avoid repeated conversion. Extractor-schema compatibility remains explicit. |
| P4-3 | B: structural identities for local/anonymous facts and goals | Full assumption/conclusion identity is independent of display names. Saved facts retain qualified names within their theory revision. This replaces the parent's printed-term rule for unsaved facts. |
| P4-4 | B: every distinct eligible proof once | Different premise sets remain separate observations. Repeated equal evidence merges provenance without increasing counts. Goals with more distinct proofs contribute more weight. |
| P4-5 | A: reconstructed minimized hammer proofs only | ATP-only outcomes do not train this model. Phase 4 implements the consumer and tests; Phase 5 produces live events. |

Rejected alternatives were finer fact-level or definition-based reuse;
integer-only or string-only storage; printed-term or occurrence identity;
one preferred proof or counting every observation; and ATP-only training
or separate verified/unverified models. The complete decision record and
source audit are in
[the Phase 4 research report](research/phase4-persistence/report-source.md).

The following are explicit **plan decisions under delegated judgment**:

- Keep existing NB score constants, kNN similarity, feature families,
  MeSh weights, MePo parameters, and slice tables. Generalize the NB
  training input to support P4-4; do not retune the selectors.
- Preserve candidate-only kNN and the existing human-`Dep` expansion.
  Additional proof observations train NB. They do not introduce anonymous
  kNN neighbors or a new dependency-voting channel.
- Use a single shared journal with POSIX advisory locking, framed
  transactions, synchronized commit acknowledgments, and atomic
  compaction. Use the existing SML implementation and filesystem APIs.
- Treat open-theory bindings as provisional until their revision can be
  established. An anonymous proof using only sealed revisions need not
  wait for an unrelated ambient scratch theory to be exported.
- Implement the parent's “mmap-cheap” intent as attachment of directly
  usable, build-generated selector artifacts. Eager canonical reconstruction
  is a recovery/audit path, not the normal startup algorithm. Use indexed
  buffered access or memory mapping with explicit ownership and integrity
  checks; literal memory mapping is an implementation option, not a claim.
- `hh_unlearn` clears user learning, retaining the generated base;
  `hh_relearn` performs reset followed by a scan of the captured current
  context. These are user-delta operations, not base-file deletion.
- Define readiness as completion of the requested selection context,
  rather than merely returning from a background-job launch. Section 12
  separates attachment, full first-use readiness and warm per-goal selection.

Owner redesign decision, 2026-10-19: normal preparation should be negligible
relative to actual selection. Move goal-independent work to artifact
generation and changed-state updates, rather than repeatedly optimizing a
mandatory whole-library decode/validate/merge/train pipeline. Sections 7.4–7.5
define the required architecture. This adds no new ranking algorithm or
relaxed identity/eligibility rule. TASK_31 owns the remaining implementation,
integration and measurement work; earlier completed tasks retain their
historical acceptance evidence, without implying this redesign is complete.

These decisions are specifications to implement and test, not empirical
claims about the current system.

## 3. Verified foundations and corrections

### 3.1 HOL4

- `Dep` IDs contain a theory name and theorem number, not a revision.
  The existing harness's `dep_stamp` is `Theory.hash thy`.
  [Dep.sml](../src/prekernel/Dep.sml), lines 21–24;
  [hhEval.sml](../src/holyhammer/hhEval.sml), lines 744–746.
- `Theory.hash` is derived from exported `.dat` bytes, which include
  parent identities and dependency tags. Identical serialized rebuilds
  retain the same hash. Use this actual meaning of revision.
  [Theory.sml](../src/postkernel/Theory.sml), lines 1096–1127;
  [TheoryPP.sml](../src/postkernel/TheoryPP.sml), lines 722–765;
  [SharingTables.sml](../src/postkernel/SharingTables.sml), lines 351–368
  and 443–456. `ThyDataSexp.tagwrite` additionally handles theorem tags
  in auxiliary theory data.
- `mlFeature` hashes string features with a modulus selected from
  `Int.maxInt`. Integer feature IDs require a hash-regime identifier.
  [aiLib.sml](../src/AI/aiLib.sml), lines 34–50;
  [mlFeature.sml](../src/AI/machine_learning/mlFeature.sml), lines 89–114.
- Current NB training retains original dependency count and completeness
  before filtering. Exporting only `dependency_entries` loses information.
  [hhLearn.sml](../src/holyhammer/hhLearn.sml), lines 102–106, 279–312,
  and 403–425.
- At the Phase 0–3 baseline, the live hammer obtains theorem data through
  `mlThmData.create_thmdata`; changing only the harness constructor would
  not accelerate the public entry point. Phase 4 must attach prepared data
  on the actual public path as well as in the benchmark.
  [holyHammer.sml](../src/holyhammer/holyHammer.sml), lines 176–208.
- `Context.restore` is silent. Snapshot data slots travel with the
  context; global reference caches do not. A worker must not restore an
  old context globally to inspect it.
  [Context.sig](../src/prekernel/Context.sig), lines 14–40 and 67–95.
- `Synchronized.timed_access` acquires a normal mutex before its timed
  condition wait. It does not impose a total latency bound on work inside
  the critical section.
  [Synchronized.sml](../src/portableML/poly/Synchronized.sml), lines 42–57;
  [Multithreading.sml](../src/portableML/poly/Multithreading.sml), 95–118.
- Candidate-pool restriction in `hhEval` is not a training cutoff: the
  context is trained from the target-theory inventory before the pool is
  passed to ranking. Section 11 introduces explicit training views.
  [hhEval.sml](../src/holyhammer/hhEval.sml), lines 1542–1587;
  [hhLearn.sml](../src/holyhammer/hhLearn.sml), lines 212–244 and 750–752.

### 3.2 Papers and Isabelle source

The MaSh paper separates persistent examples from cached goal-independent
computation, describes invisible anonymous proof examples, and evaluates
learning chronologically. It does not specify HOL4 memory mapping or a
current cold-start bound. See
[A Learning-Based Fact Selector for Isabelle/HOL](papers/mash2-jar2016.txt),
sections 3.1–3.3, 4.3, and 5, manuscript pages 5–7 and 11–13.

The archived Isabelle implementation rebuilds model data from persisted
records and extends counts for newly learned examples. Its changed-proof
path rebuilds counts. Its saver uses direct append/rewrite, and duplicate
record names are ignored on loading; it is not the transaction/replay
protocol required here. Its 30-second interval is a batch checkpoint,
not an independent flush thread. See
[sledgehammer_mash.ML](sources/sledgehammer_mash.ML), lines 570–578,
651–737, 1310, 1366–1372, and 1399–1422.

The HOL(y)Hammer paper retains alternative minimized proofs and describes
definition-based reuse with chronological compatibility checks. P4-1
chooses a different, theory-revision granularity; P4-4 retains alternative
evidence without importing the paper's identity subsystem. See
[HOL(y)Hammer](papers/arxiv-1309.4962-flyspeck-hh.txt), section 3.3,
lines 553–612.

## 4. Module boundaries

Every new module has a `.sig`, an explicit dependency rule where needed,
and hermetic coverage through `selftest.sml`.

| Module | Responsibility |
|---|---|
| `hhLearnData` | Versioned identities, canonical records, exact equality, feature-document/proof keys, codecs, and compatibility descriptors. |
| `hhTheoryInventory` | Shared built-theory manifest, unique resolution, coverage, and captured runtime inventory; factored from harness discovery. |
| `hhLearnBase` | Per-theory extraction, base manifests, validation, reader, and headless generation entry point. |
| `hhLearnStore` | Journal replay/commit/reset/compaction, file-lock adapter, derived-cache storage, recovery, and committed generations. |
| `hhLearnSession` | Context capture, provisional facts, worker queue, immutable model publication, config snapshot, and public learning controls. |
| `hhLearn` | Existing selectors plus generalized pure NB materialization and incremental updates. Contains no disk I/O or worker lifecycle. |
| `hhReconstruct` | Existing reconstruction plus a narrow checked-evidence adapter for the Phase 5 producer contract; no preplay-ladder rewrite. |

The dependency direction is data/codec → inventory/base/store → session
integration. `hhLearn` consumes data types and pure projections; it does
not depend on `hhLearnSession`. The session layer orchestrates the learner
and storage. `holyHammer` uses the session layer. `hhEval` uses explicit
views and store handles, rather than the interactive singleton.

Keep artifact production/full validation separate from runtime attachment.
The generator produces both canonical evidence and indexed selector data;
the session owns immutable attachments and incremental overlays; the pure
learner consumes prepared counts/arrays through explicit views. A dedicated
artifact module/signature is appropriate if it clarifies this boundary.
Do not make ranking depend on opening the canonical audit catalog.

Keep configuration snapshots separate: add `learning_options` and
`learning_snapshot` to `hhConfig` instead of adding persistent-learning
fields to every prover-schedule record. A hammer invocation captures
both option records once.

Narrow shared-source changes are required for snapshot reads and binder
opening, specified in section 8. These are within the repository and
must receive kernel/library checks. They do not change inference rules,
theorem serialization, kernel dependency allocation, or HolSmt.

## 5. Canonical data and identity

### 5.1 Distinguish four identities

1. **Theory revision:** theory name plus `Theory.hash`, with its parent
   revision closure. The ur-theory's empty hash is an explicit tagged
   special case, not a generic unknown-hash value.
2. **Saved fact:** qualified theorem name plus owner theory revision.
   Retain its actual dependency ID, source class, and exact statement
   identity as validation metadata. Never use the dependency number as
   a cross-revision identity.
3. **Local/anonymous goal:** a versioned structural encoding of the full
   assumption set and conclusion, with relevant type/constant theory
   revisions. Names are presentation metadata. Preserve free-variable
   and type-variable names; normalize bound-variable positions and
   assumption-set ordering, as the existing structural encoding does.
4. **Feature variant:** goal/fact identity, extractor schema, exact
   feature-input representation, and extraction-environment witness.
   Two alpha-equivalent statements can have different variable-name
   features. Structural identity alone must not collapse those variants.

Factor the current framed structural encoding from `hhLearn` into
`hhLearnData`, retaining existing `structural_goal_sha1` behavior through
its public compatibility wrapper. Its present location is
[hhLearn.sml](../src/holyhammer/hhLearn.sml), lines 124–192.
Use an explicit digest algorithm tag. A digest indexes records; exact
canonical identity decides equality when an indexed key matches.

Use existing in-process SHA-1 support for initial framed record digests
and keep that choice versioned. This follows current theory/cache
infrastructure, not an assertion of collision-free hashes. Reject
inconsistent canonical data under an existing identity; do not merge it
solely because its digest matches.

### 5.2 Durable records

The following is a schema sketch; representations remain abstract in
signatures so storage changes do not propagate into callers.

```sml
type theory_revision
type fact_id
type goal_id
type document_id
type observation_id
type revision_scope
type feature_variant
type source_witness

datatype provenance = HumanProof | HammerSuccess

type dependency_evidence =
  {raw_ids : (string * int) list,
   original_count : int,
   intact : bool,
   resolved : fact_id list,
   unresolved : (string * int) list}

type proof_observation =
  {id : observation_id,
   document : document_id,
   premises : fact_id list,
   witnesses : source_witness list,
   provenance : provenance list}
```

`source_witness` retains each source's dependency evidence, classification,
and admission evidence. Equal premise sets can be supported by different
human/hammer witnesses with different original counts or eligibility.
Do not flatten those witnesses into one arbitrarily selected record.

A fact record additionally contains its saved/local kind, statement
identity, feature variants, owning revisions, DB class, definition and
pure-logic training flags, and captured human-dependency order. Preserve
raw source metadata needed to recompute eligibility. Context-dependent
locality and simp status are selection metadata, not immutable training
facts baked into every base file.

A document contains the canonical string feature set and its goal/fact
identity and revision scope. A proof observation references a document
and a sorted, duplicate-free premise identity set. Its key includes the
document identity and premise set; excludes timestamps, prover choice,
cache status, and provenance. Provenance records may retain those fields
for audit without making them additional statistical observations.

For human proofs, preserve original count and unresolved IDs even when
the resolved set is empty. A broken proof and a genuinely empty proof
must remain distinguishable. Store incomplete evidence as a source-proof
record keyed by its owning fact/revision and source evidence, outside
canonical observations. Only complete resolution creates its final
observation projection. Later resolution replaces that source projection
atomically; a partial resolved set never becomes an alternative proof.

Candidate aliases remain recorded. Do not merge saved names merely
because their conclusions match, and do not rewrite dependencies to an
alias that the current Phase 3 training projection would reject. Preserve
the current inventory's canonical representative and ordering rules
when constructing its candidate projection; all original names remain
available to the theorem resolver.

### 5.3 Base/delta merge and invalidation

- A compatible delta fact record takes precedence over the corresponding
  base fact record. The match includes revision and extraction variant;
  a newer incompatible record cannot shadow a valid older revision.
- Distinct proof observations are set-unioned by P4-4. An equal
  observation merges provenance and source witnesses. Learning a machine
  proof does not erase a distinct human proof.
- Activate an observation only after every required theory revision
  matches the captured view and every required premise has an admissible
  identity. Candidate visibility is checked separately at ranking/export.
- Historical incompatible revisions remain stored. Ordinary compaction
  does not silently age them out. `hh_unlearn` is the explicit operation
  that discards user learning.
- A missing, stale, malformed, or incompatible base is a data-source
  miss for that theory. Extract from the captured live inventory. Do not
  create theorem values from feature records, and do not auto-load an
  unimported theory because the journal mentions it.
- A journal from an unsupported newer schema is left untouched. Report
  persistence as unavailable, continue from compatible base/live data,
  and do not append an older format. Supported older schemas use explicit
  migration through a new file; unknown schemas are never guessed.

## 6. Pure model semantics

### 6.1 Separate candidates, documents, and observations

Let `C` be learned candidate facts, `D` unique feature documents, `O`
distinct eligible proof observations, and `V` the current allowed
candidate pool. Every candidate and every observation references a
document in `D`. Anonymous documents are not candidates.

Document identity excludes premise sets. Two proofs of the same
goal/feature variant add two observations but only one IDF document.
An exact repeated proof adds neither. Do not infer an alias between a
saved fact and an anonymous goal using approximate matching; linking
them requires the actual save/promotion relationship.

Use the existing NB score formula with these counts:

```text
N       = |D|
df(f)   = number of documents in D containing feature f
idf(f)  = ln(N) - ln(df(f))

T(c)    = prior_weight
          + sum over o in O of [c is a premise of o]

S(c,f)  = prior_weight * [f occurs in c's document]
          + sum over o in O of
              [c is a premise of o] * [f occurs in o's document]
```

In the formulas above, interpret "premise of o" as membership in `P(o)`,
the effective training-premise projection after eligibility and pure-logic
filtering. Observation identity retains the complete original premise
set; it is not keyed by this filtered projection.

The existing prior weight is 1000; each eligible distinct observation
has unit weight. Keep the current score constants and formulas at
[hhLearn.sml](../src/holyhammer/hhLearn.sml), lines 359–433 and 486–526.
Every feature in `S` must have an IDF entry. A new anonymous document
can change IDF once and train its premises; it gets no candidate
self-prior and cannot be fetched as a theorem.

Keep kNN's feature-weight population and candidate rows separate from
NB's document population. Its weights remain the existing sixth power
of IDF over candidate theorem data. Human-`Dep` expansion retains its
existing ordering. Multiple stored proofs affect NB counts; they do not
change this expansion or the MeSh formula in Phase 4.

### 6.2 Eligibility and exact compatibility case

Human proof eligibility preserves Phase 3 behavior: exclude definition
training, reject broken dependencies, apply the original dependency-count
limit before dropping unavailable facts, require the model's dependency
membership condition, and remove pure-logic dependencies. Preserve the
existing self-prior independently of human-proof eligibility.

An observation is active when at least one of its retained source
witnesses satisfies the training policy. Count it once, even if several
eligible witnesses support it. Adding audit tags alone changes no counts;
adding the first eligible witness activates one contribution, and losing
the last eligible witness retracts it. Preserve eligibility metadata for
each witness instead of conflating eligibility changes with mere
provenance updates.

Hammer evidence must first satisfy P4-5. Apply the same bounded dependency
training limit and pure-logic projection to admitted observations. Keep
admitted evidence even when a learner's eligibility rule currently
excludes it, so a versioned future policy can rematerialize it without
rerunning a proof. Definitions remain candidate facts with self-priors;
their automatic package-generated human proofs are not new observations.

Retain `train_nb` and `train_nb_from_thmdata` as compatibility constructors.
The generalized constructor takes explicit `C`, `D`, and `O`. For the
static case with exactly the old fact rows and one human dependency row
per fact, it must reproduce IDF, counts, score parts, and rankings.
Do not preserve an accidental stale global feature-cache result as an
alternative definition of feature extraction; section 8 defines the
uncached captured-context reference.

### 6.3 Incremental operations and publication

Expose pure operations along these lines:

```sml
type training_view
type model
type model_delta

val rebuild : training_view -> model
val apply_delta : model_delta -> model -> model
val validate_model : model -> unit
```

Maintain integer sufficient statistics, document reference counts,
observation membership, eligible-witness membership, and reverse
contribution indexes. New candidates
add one prior; new documents adjust `N` and `df`; new observations add
their dependency contributions. Audit-provenance-only changes adjust none;
eligibility transitions apply the activation rule above.
Retractions reverse those exact contributions. Model validation requires
nonnegative counts, all referenced documents present, and `S(c,f) <= T(c)`.

IDF changes invalidate derived real weights and any cached negative-score
terms. Compute them from the new generation; do not mix old weights with
new sufficient statistics. Use deterministic iteration and tie ordering.
Store integer sufficient statistics in selector artifacts. Derive the
weights needed by a query from its retained generation, or reuse compatible
weights; do not eagerly rebuild every real weight at session attachment.
An update sequence and a full rebuild of its final canonical records
must agree on counts and rankings.

A worker builds a new immutable generation and publishes it only after
it is complete. Ranking retains a single generation for an entire
invocation and all its slices. Include model generation, source-view
identity, feature schema, policy version, and selection metadata in
context cache keys. The current `(theory, feature rows)` key is
insufficient for proof-only updates.

## 7. Base generation and derived caches

### 7.1 Shared theory manifest

Factor the existing `hhEval` theory discovery and directory resolver into
`hhTheoryInventory`. Reuse one manifest for base generation and evaluation.
It records theory names, source/object/data paths, hashes, parent closure,
loadability status, and explicit exclusions with reasons.

Start from the built output inventory, reconcile with `.dat` discovery,
and verify that each entry can be loaded through the intended compiled
artifact. Report stale outputs and duplicate theory names; require an
explicit resolution in the manifest instead of taking the first path.
Support symlink and copied/relocated output layouts. Do not equate the
number of files found with certified corpus coverage.

Run theory loading in isolated headless processes. Respect the dependency
order and avoid mixing incompatible same-name theories in one process.
Do not load arbitrary source files or change the live REPL's directory.

### 7.2 Per-theory extraction

For each sealed theory:

1. Capture its revision and ancestor identities and its full `DB.thms`
   inventory, including definitions and axioms as candidate sources.
2. Extract canonical string features through section 8's shared extractor.
   Preserve the exact source representation and environment witness.
3. Build a dependency-ID index once from the captured DB. Resolve aliases
   deterministically using the existing lookup order. Record original
   dependency IDs/count, completeness, resolved names, and source order.
4. Capture training classification and document/proof records. Do not
   prefilter away evidence that is needed to recompute eligibility.
5. Write a complete temporary artifact, validate its records and closure,
   and install it under an immutable name containing the schema/extractor
   and content identities. Then publish the manifest reference.
6. Produce the directly usable selector artifacts in §7.4 from that same
   validated input. Verify exact counts, deduplication and ranking parity
   against the canonical reference before atomic publication. Canonical
   generation success alone does not certify the new selector output.

Store generated per-theory artifacts under
`$HOLDIR/src/holyhammer/basedata/`, never committed. A revision-named
subdirectory isolates different revisions. Immutable variant filenames
also distinguish different extraction environments within one revision.
Serialize shared manifest updates with a separate stable base-manifest
lock: reread the latest manifest, merge the completed entry, validate,
and atomically publish. A plain read-modify-rename without this lock is
insufficient because it can lose another builder's entries.
The manifest selects the applicable revision/variant. Both
canonical base data and derived integer artifacts reside under this
generated root when writable.

Generation is resumable by manifest identity and per-theory digest.
Reuse only validated complete artifacts. A failure marks that theory
incomplete and returns a failing tool status; it must not announce
whole-corpus success. Partial-build output is explicitly labeled partial.

### 7.3 Cache hierarchy

Derived integer data is indexed by:

```text
canonical data digest
feature/extractor schema and extraction variant
integer hash algorithm and actual modulus
kernel/raw-representation schema where relevant
training-policy and learner-constant versions
revision/training-view identity and committed journal generation
```

The canonical string records are authoritative. Generate integer features
with the unchanged hash function, then deduplicate again after hashing:
different strings can collide to one existing integer feature.

Use a versioned binary cache with explicit lengths, integer encoding,
byte order, counts, and integrity checks. Store sparse count arrays and
indexes, not marshaled SML pointers, theorem values, or runtime heaps.
Reconstruct real weights from counts. Never treat a runtime heap image
as the portable evidence required by P4-2.

Precompute per-theory integer features and composable count contributions
during the build tool, together with the lookup structures in §7.4.
Cache assembled views under
`<state_dir>/learning-cache/`. An assembled cache is a speed aid, not a
prerequisite for using a new combination of ancestors. Validate the view's
deduplication/proof projection before summing per-theory contributions;
do not double-count aliases or shared ancestors. Establish reusable exact
projection/ownership information at generation and changed-state seams;
do not repeat the complete canonical merge at every startup or query.

If `$HOLDIR` is read-only, read valid base data there and put derived
session caches under the user state directory. Missing base data is
recomputed from live captured theories. Ordinary interactive use does
not attempt to update the installation directory.

### 7.4 Build-generated selector artifacts and their validation boundary

Separate two representations:

- **Canonical evidence:** portable, exact records for auditing, rebuilding,
  migration and imported-data validation. Retain P4-1–P4-5 and all current
  corruption, duplicate, ordering and compatibility rules.
- **Selector artifacts:** immutable, versioned indexed data usable directly
  by kNN, NB and requested MePo/MeSh selection. Include candidate feature
  vectors, dependency lists, candidate/document frequencies, sparse NB
  sufficient statistics/contributions, identity/resolver directories and
  the reference/eligibility information needed for exact incremental updates.

Generate and validate these together with the theory build, or through the
standalone resumable base tool. Store explicit portable arrays, offsets and
indexes, not serialized theorem objects or SML pointers. An optional native
heap attachment is only an acceleration of the same portable data and must
obey the existing save/restore protocol; it is never the durable evidence.
Avoid a single global object graph whose full decoding is prerequisite to
accessing any theory's selector data. Bound resident memory and support
on-demand segment/block access.

The attachment binding must identify the actual loaded theory revision and
parent closure, extraction schema/environment variant, integer regime and
learner policy/constants. User overlays additionally identify store, epoch,
committed generation and journal prefix. These are small headers/directories
and already retained loaded-theory identities, not reasons to reconstruct
every current theorem statement or repeat feature-input comparisons.
Namespace/environment changes invalidate the affected extraction variants.

Define how an artifact obtains validated status and how that status survives
publication and attachment. An arbitrary file cannot acquire authority by
claiming matching headers. Pin immutable artifacts to their validated producer
and actual loaded build, validate structural/integrity information before
using a block, and reject replacement, truncation, corruption or incompatible
bindings. Digests locate/check bytes; they do not replace exact canonical
identity or prove arbitrary metadata consistent. Preserve a full-validation
path for imported/unbound data and a rebuild path for invalid artifacts.
The implementation must document this proof/ownership boundary and test
malformed inputs, rather than omitting checks to achieve a timing target.

Validate canonical consistency, duplicate-proof suppression, alias ordering,
shared-ancestor/document deduplication and eligibility during generation and
affected updates. Retain immutable typed lookup/projection information for
reuse. Composition of overlapping theory segments must preserve §6 exactly;
blind addition of per-theory counts is forbidden. A new ancestor combination
must work from prepared segments without requiring a prior per-user assembled
cache or a complete evidence replay.

### 7.5 Runtime attachment, queries and updates

The normal path is:

1. Attach each theory's validated selector segment when that theory loads,
   or lazily on first access through the same cheap attachment interface.
   Reuse an existing attachment while its build/configuration remains valid.
2. Restore a compatible user index/model snapshot and replay only its
   committed journal suffix. Bind the snapshot to store/epoch/generation and
   prefix; validate the suffix under the existing transaction protocol.
3. Retain one immutable combination of base segments and the user overlay
   for an invocation. Resolve candidates through the loaded theory handles.
4. Extract the new goal's features and score the requested selectors directly
   from prepared vectors/counts/indexes. Preserve exact score arithmetic,
   candidate availability, deterministic ties and dependency expansion.
5. Process new theories/proofs, retractions and reset as incremental changes
   to affected contributions, reference counts and bindings. Publish a new
   immutable generation; unchanged segments remain shared.

Attachment establishes handles and reads small headers/directories; its
work follows newly attached segment metadata, not every fact, feature or
proof in those segments. Do not eagerly deserialize all vectors, rebuild
corpus-sized resolver/lookup dictionaries or combine every sparse count
into a fresh model. Use prepared segment indexes and composable lookups;
resolve actual theorem values for the selected premises. Query-specific
scans needed by the unchanged scoring algorithm remain measured query work.
Moving an eager setup pass into a lazy first-query thunk does not remove it.

Original kNN uses weighted feature overlap and needs no iterative training.
Keep that scoring and its candidate-only population. An inverted feature
index is optional and requires parity including zero-score candidates and
tie/summation order; introducing approximate nearest-neighbour search is
outside this redesign. Prepared NB counts likewise avoid retraining the
unchanged base; changed IDF populations still take effect exactly.

For valid prepared artifacts, traces must show zero whole canonical audit
catalog decodes, zero re-extraction or full feature-input traversal of
unchanged base theorems, zero whole-library canonical merges/model rebuilds,
and no replay before the selected user snapshot prefix. On warm calls,
unchanged attachments/indexes are reused; goal work and bounded changed-state
checks remain. Missing/stale artifacts or an absent/incompatible user snapshot
may require recovery/rebuild, which must be explicit, correct and cancellable.
Temporary fallback must never be reported as full learned readiness.

Attaching data during theory loading must be visible in theory-load and total
process measurements. Moving the same whole-library work before a timing
boundary does not satisfy this architecture. Do not promise literal zero I/O
or a measured latency before implementation and measurement.

## 8. Snapshot-safe extraction and context lifecycle

### 8.1 Explicit source views

Introduce narrow read-only snapshot APIs in the modules that own context
slots: DB inventory, theory graph/hash/metadata, and classification inputs
from ThmSetData/DefnBaseCore/TypeBase. Capture one immutable `Context.t` and
read all these inputs through it. Do not expose private slot internals.
Enumerating references is allowed in the worker; feature walks and
dependency resolution must not repeatedly consult the live DB.

For namespace theorem values, capture actual values and binding names on
the foreground path that owns the namespace. Workers do not compile or
execute namespace lookup strings. Namespace identities are an explicit
local kind; the legacy synthetic `namespace_tag` is only an adapter for
existing APIs and cannot collide with a saved theory identity internally.

Selection visibility belongs to the captured logical context. Store
context-relative inventory/view tokens in `Context.Data`, so restoring a
context restores its view. Durable journal state belongs to the process
service and survives a logical restore. Hook notifications enqueue work;
they are not the sole proof that a view is current.

Publication must compare the captured source token, current context view,
retirement/freshness information, and reset generation. A completed old
job may contribute compatible historical records, but cannot install an
obsolete candidate set into a newer context. A ranking invocation obtains
actual theorem values from its captured admissible inventory and validates
their freshness at the live use boundary.

### 8.2 Preserve feature semantics under concurrency

The standard `dest_abs` freshens conflicting binder names using `variant`,
which consults the live term signature. Generic term walkers and quantifier
destructors can invoke it indirectly. See
[Term.sml](../src/0/Term.sml), lines 334, 367–382, and 850–862, and
[mlFeature.sml](../src/AI/machine_learning/mlFeature.sml), lines 56–74.

Add the narrow kernel-neutral API:

```sml
val dest_abs_using :
  (string -> bool) -> term -> term * term
```

The predicate answers whether a fresh variable name must be avoided.
The standard kernel factors the existing algorithm over this predicate;
ordinary `dest_abs` continues supplying `inST`. The experimental kernel
retains its existing direct binder decomposition. Add the declaration to
`src/prekernel/FinalTerm-sig.sml` and implement it in both kernel variants.
Do not add `Context.t` to this signature: kernel opaque sealing would
require unnecessary type-sharing changes.

Factor `mlFeature`'s existing algorithm over a supplied binder opener.
Replace implicit binder opening in term walking, `zeroed_term`, and
quantifier decomposition. Preserve feature families, traversal order,
term/type deduplication, variable spelling, and the size cutoff. Ordinary
APIs use the current opener; a new captured-context entry point supplies
membership in the captured immutable term signature. Avoid the existing
global mutable feature caches inside background workers.

Record the fresh-name membership queries and their true/false answers as
an extraction dependency witness. A cached variant is usable only when
the same answers hold in the captured context. An unrelated new constant
does not invalidate it; a changed queried answer requires re-extraction.
Never publish a partial witness after failure or interruption.

The feature-input fingerprint must preserve binder spelling, independently
of P4-3's alpha-normalized goal identity. For saved facts, use the exact
revision-bound theorem representation. For local inputs, use a versioned
binder-preserving representation; `Term.write_raw` plus a deterministic
typed atom table is an available implementation basis, with an explicit
kernel-format tag. Do not key this cache by `goal_compare`, which ignores
binder names. Durable document identity also includes the resulting
canonical feature set, as P4-4 requires.

The reference behavior is uncached `sfea_of_goal` evaluated while its
captured context is current. Exact equality against that reference,
including binder-clash fixtures, is required. This removes dependence
on accidental reuse by the old global cache; it does not change the
feature algorithm or normalize away variable-name features.

### 8.3 Provisional and sealed data

Theory-load hooks enqueue a cheap capture request after sealing.
New/updated/deleted bindings and theory/symbol changes invalidate the
relevant live view and schedule coalesced work. Installation of the
learning service also scans the already loaded context, so theories
loaded before HolyHammer initialization are not missed.

Hooks perform no term traversal or disk operation. Contended queue access
coalesces a dirty/rescan request instead of waiting for training. Learning
exceptions become service diagnostics; they must not propagate through
the export hook and abort a valid theory export. Require a rescan after
a missed/coalesced event before declaring a view current.

Open-theory bindings get a session-local source generation. They can
participate in current candidate selection and provisional learning but
do not pretend to have a final `Theory.hash`. At successful sealing or
subsequent load, match captured identities and dependency information
against the completed artifact, promote matching records to the final
revision, and recompute anything changed. `ExportTheory` itself fires
before successful serialization and is only a notification to inspect
later, not proof of a completed export.

For an anonymous success, its revision scope includes every relevant
type/constant owner and named premise revision, plus their closure.
If these are sealed and resolvable, the observation can be durable even
inside an open scratch theory. If it uses provisional symbols or local
premises that lack a durable identity, retain it provisionally; promote
only after exact validation. Do not silently drop an unresolved premise
and store the remainder as the proved set.

## 9. Journal transactions, recovery, and workers

### 9.1 Files and transaction format

Use `hhConfig.state_dir()` for the parent-defined location and override.

```text
<state_dir>/state                 canonical append-mostly user journal
<state_dir>/state.lock            stable advisory-lock inode
<state_dir>/learning-cache/       disposable derived views
<state_dir>/learning-recovery/    preserved invalid/migration artifacts
```

The journal header contains magic, format version, store identity, reset
epoch, and snapshot generation. Transactions contain an epoch, sequence
number, previous committed digest, operation count, byte length, canonical
payload, payload digest, and an explicit commit trailer. Payload records
use deterministic field ordering and escaping from the existing JSON
infrastructure; frame lengths are byte counts, not character counts.

Operations distinguish fact/variant upsert, observation insertion,
provenance merge, and reset. All operations in a committed transaction
apply together. Frames make valid-prefix recovery possible without
treating any parseable later line as independently committed.

### 9.2 Shared-process commit protocol

There is one process-local writer service per canonical state-directory
identity. It owns the lock descriptor. Keep a local mutex as well as the
interprocess advisory lock, because process locks do not serialize two
threads in the same process. Never rename or unlink `state.lock` during
compaction or reset.

The writer:

1. Prepares immutable candidate operations outside the filesystem lock.
2. Obtains the interprocess lock with cancellable retry/backoff; only
   background/control work may wait for it.
3. Reopens and validates the current journal header and committed tail,
   incorporates other writers' commits, and checks the captured epoch.
4. Removes duplicate operations by exact identity and constructs the
   next transaction from the latest committed state.
5. Writes the full frame, handles partial writes, synchronizes the file,
   and only then reports a committed generation.
6. Releases the lock; model rebuilding and publication occur outside it.

Use POSIX `setlk`/`fsync` through a small platform adapter. The
[Standard ML Basis specification](https://smlfamily.github.io/Basis/posix-io.html)
documents immediate lock failure, partial writes, and file synchronization.
The installed Poly/ML APIs were type-probed during research. Verify the
adapter on supported Linux targets; never silently fall back to unlocked
writes when locking is unavailable. Per the owner's 2026-09-16 decision,
macOS persistence validation is outside Phase 4.

Queued, materialized-in-memory, and committed are separate statuses.
An I/O failure retains pending work and reports the persistence error;
it cannot clear dirty state or acknowledge durability. Automatic retry
is bounded/backed off and does not flood the REPL.

### 9.3 Crash recovery and compaction

Replay only complete, sequence-valid, digest-valid transactions. An
incomplete final frame is an uncommitted tail. Under the writer lock,
preserve the tail for diagnosis and repair to the last committed prefix
before appending. A malformed committed frame or interior checksum error
is corruption: preserve the file and stop writes, rather than skipping
the record and continuing with an invented state.

Compaction builds a new canonical snapshot outside the lock from an
identified committed generation. Under the lock, verify that generation;
if the journal advanced, incorporate the new suffix or retry. Write and
synchronize a temporary file in the same directory, atomically rename
it over `state`, and synchronize the directory where supported by the
platform adapter. Preserve store identity, epoch, and monotonically
advancing generation. Readers with an older open file retain a coherent
old snapshot and reopen for the next generation.

Maintain a separately versioned, atomic indexed selector snapshot of an
identified committed prefix, including contribution/reference counts and
all §6 membership/eligibility state. Normal restart restores this snapshot
and validates/replays only the suffix. Specify a verifiable prefix binding
without deserializing the complete historical journal; size/mtime or a
self-asserted digest is insufficient. Preserve the corruption, crash, reset,
concurrent-writer and commit-acknowledgment contracts. A lagging/missing/bad
index cannot lose evidence or acknowledge an uncommitted prefix: use the
strict canonical recovery path, rebuild the index and report that recovery.
The canonical journal remains authoritative and retains historical evidence.

File synchronization and atomic rename define the requested commit
protocol. Report the tested filesystem/platform contract; do not claim
stronger power-loss guarantees than the platform supplies. Buffered
queued observations can be lost if a process exits before commit, so
provide explicit `flush`/`await` for scripts and tests.

Default compaction trigger: journal bytes exceed 64 MiB and exceed four
times the canonical live snapshot size. These are configurable maintenance
thresholds, not learned ranking parameters. Compaction deduplicates and
rewrites records; it does not discard retained historical proof evidence.

### 9.4 Worker lifecycle and reset barriers

Use one coalescing worker queue per service. Batch commits on a 30-second
maximum pending-work interval, on explicit flush, and on graceful shutdown.
Check work/cancellation between bounded batches; no long computation or
disk I/O holds a mutex needed by normal query access.

Foreground invocation captures context and options and reads an available
immutable view. It never waits for the journal lock or for training.
If no compatible completed view is available, selection uses the current
base/live fallback and exposes the pending status; it does not use a model
with incompatible revisions. Small publication locks use nonblocking
access, with a compatible already captured view or fallback on contention.

Normal process exit attempts a final bounded flush. Heap save uses an
explicit quiescence boundary; it must not serialize a live worker, lock
descriptor, or pending job callback.

Add a small generic heap-lifecycle registration interface at the portable
runtime layer, avoiding a dependency from that layer to HolyHammer.
`hhLearnSession` registers before-save, after-save, and after-load actions.
Invoke the boundary around the supported exports in
`tools-poly/hol.ML` (`create_heap`) and `Portable.save_heap`, and after
the supported `loadState` path in `tools-poly/hol.ML`. Update maintained
HolyHammer checkpoint drivers that call `saveChild` directly to use the
same wrapper. Other direct checkpoint callers must use this documented
boundary whenever learning has been initialized.

Before save, stop acquisition, drain/commit queued evidence, join the
worker, close file descriptors, detach mutexes/process handles, and remove
user-derived published views from the saved context. If quiescence or
commit fails, abort the heap save with an error rather than dropping
pending evidence. After save, the original process may restart its
service. After load, initialize fresh synchronization state and reload the
canonical journal before publishing any user-derived view. Registered
lifecycle functions are code; pending job closures and OS handles are
process resources and are never stored as durable state.

Test an actual heap saved after learning was initialized and work queued,
then loaded in another process after an external journal update/reset.
Verify fresh resources and recovery from that journal, not the saved
process's old memory generation. Runtime hooks described here are new
implementation work; they are not assumed to exist already.

Reset is an ordered transaction that increments the persistent epoch.
Within the initiating session, immediately retire the old user-derived
view and fence new automatic work behind the pending reset. Old queued
jobs carry the earlier epoch and are rejected at commit. Other processes
observe reset when refreshing the journal and cannot append old-epoch
jobs after it. Explicit command completion means the reset is committed;
a queued receipt does not claim this has already happened.

## 10. Interfaces and integration

### 10.1 Public controls and configuration

Expose an opaque job/ticket and explicit status/wait interfaces:

```sml
type learning_job
datatype learning_status =
    Queued | Running | Completed | Failed of string | Cancelled

val hh_learn : unit -> learning_job
val hh_unlearn : unit -> learning_job
val hh_relearn : unit -> learning_job
val hh_learning_status : learning_job -> learning_status
val hh_learning_wait : learning_job -> learning_status
```

`hh_learn` captures the current context and learns compatible human
evidence without invoking ATPs. `hh_unlearn` clears user learning while
retaining base data. `hh_relearn` performs that reset and scans the
captured context after the barrier. Wait is an explicit blocking API for
scripts; ordinary hammer calls and command enqueueing remain asynchronous.
An internal `flush` returns the committed generation or a typed failure.

Add separately validated learning options for automatic learning,
base directory override, commit interval, compaction thresholds, and
derived-cache use. Default learning is on; disabling it stops automatic
acquisition/writes while permitting read-only use of existing compatible
data. An explicit `hh_learn` request can still run. Evaluation supplies
its own read/write policy and store handle; it never inherits the user's
automatic learning setting or journal implicitly.

Expose structured diagnostics: active/base/delta fact counts, document
and observation counts, pending jobs, model/committed generations,
missing/stale bases, incompatible revisions/schemas, last persistence
error, and cache hit/rebuild counters. Integrate these with future
`hh_info` rather than implementing the Phase 7 UX now.

### 10.2 Live selector and TacticToe surfaces

Route `hh_goal` through the session's captured inventory and feature/base
projection before `main_hh_result`. Preserve `holyhammer`, `hh`, `hh_pb`,
`main_hh`, and `main_hh_lemmas` call shapes. For callers supplying explicit
`thmdata`, that argument remains authoritative for candidate availability
and ordering; compatible persistent evidence may enrich NB but must not
add candidates outside it.

Remove DB fetches from worker-side learner/context construction by adding
explicit captured-data constructors to `hhLearn`, `hhStature`, and
`hhMePo`. Keep existing constructors as foreground compatibility wrappers.
Construct MePo lazily when a requested filter needs it. Do not eagerly
build a complete unused selector while claiming base loading is fast.

The public entry points must use §7.5's attached segments and retained
overlay, including after restart. Compatible base kNN/NB data is immediately
usable through those handles; a complete canonical load/merge/model rebuild
must not be a prerequisite for an ordinary call. Preserve invocation-wide
generation and freshness fences and validate only affected changes. The
explicit `thmdata` compatibility entry keeps its authoritative candidate pool.

Keep TacticToe's `main_hh_lemmas` hook working without changing its public
type. It receives only currently resolvable theorem names. Any TacticToe
feature extraction it performs before that call is measured separately;
do not claim the hammer eliminated work outside its entry boundary.

At every ranking/export boundary, enforce the actual candidate pool,
including after dependency expansion. Never rely on a learned access
graph to authorize facts. Cached ATP success remains subject to live
reconstruction; it does not bypass P4-5 or create a new observation.

### 10.3 Phase 5 checked-evidence contract

Define an abstract checked reconstruction result owned by reconstruction,
containing the captured goal, the final supplied premise identities and
theorem values, the kernel theorem produced by replay, and minimization
completion/provenance. The theorem must discharge the full goal under
its allowed assumptions. Do not use a bare `verified : bool` as the
learning boundary.

The consumer checks revision compatibility, goal/theorem agreement,
complete premise identity resolution, and the presence of the minimization
result before constructing a `HammerSuccess` observation. Concretely,
the theorem's conclusion must be alpha-equivalent to the captured goal
conclusion, and every theorem hypothesis must match an allowed captured
assumption. Extra hypotheses reject the event.

Retain the parent's oracle policy: the hammer introduces no new oracle
tags. Check result tags against the captured premise/background theorem
tags used by the reconstruction boundary, rather than rejecting ordinary
loaded theorems merely for `DISK_THM`. HOL4 introduces that marker when
reading theorem data; see [Tag.sml](../src/prekernel/Tag.sml), lines
34 and 76–77. A fixture that adds a new oracle tag must be rejected.
The reconstruction module
owns the relationship between the final premise set and the replay
that produced the theorem; a caller cannot substitute an unrelated list.

Phase 4 adds this narrow record/interface and hermetic construction via
the actual reconstruction boundary. Phase 5 changes the minimizer/preplay
producer to return it and enqueue learning after success. No parsing of
printed tactic source to recover premises is permitted.

If minimization is disabled, not completed, or reconstruction fails, no
hammer-success event is admitted. A minimizer's valid completed result
need not claim globally minimum cardinality. Explicit assumption-only
proofs with an empty named premise set may be recorded as documents;
they add no dependency-use counts. Local assumptions belong to the goal,
not invented saved-theorem dependencies.

### 10.4 Build command

Provide a standalone `tools/hammer-learn-base` wrapper around a headless
SML entry point. It accepts an explicit manifest/theory selection, output
root, and resume flag; defaults to the validated built-theory inventory.
It reads built artifacts and generates data, without rebuilding sources.

Recognize the optional target:

```text
bin/build -F hammer-learn-base
```

It performs the selected build and then generates base data for the
validated resulting inventory. Options precede the target under existing
`GetOpt.RequireOrder` parsing. `-F` is explicit for a full build; partial
sequences produce a labeled partial manifest. Check that the generator's
compiled prerequisites exist; fail actionably rather than silently
skipping base generation when a partial sequence excludes HolyHammer.

Implement matching dispatch in `tools-poly/build.sml` and
`tools/build/build.sml`, sharing invocation logic. The current drivers
reject nonempty positional targets; no new parallel option parser is
needed. Update help text and ensure an ordinary build without the target
does not generate base data.

## 11. Evaluation protocol

### 11.1 Separate source visibility from training availability

Add an explicit training-view parameter to evaluation. It specifies the
candidate inventory, available document/fact records, permitted proof
observations, theory revisions, and a chronological cutoff. Evaluation
must project canonical evidence before materializing counts; filtering
only the final ranked list is insufficient.

Exclude the target and future fact rows from `C` and their feature
documents from `D`, as well as their proofs from `O`. Extracting query
features does not insert the query into `D`. Before each measured query,
apply every unmeasured predecessor in the sealed stream at its proper
position. Select only applicable feature variants for the captured view;
inactive historical variants cannot affect IDF.

Keep existing journals readable and label their historical semantics.
New persistent-learning conditions require a new journal version with
training-view provenance. Do not reinterpret Phase 3 measurements as
held-out results or change its owner-approved acceptance record.

This is chronological learning replay over a compiled corpus. It controls
candidate, document, and proof availability; it does not claim to replay
every original editor/namespace or simplifier-state mutation. Capture and
hash the extraction and selection-metadata environment used by both
conditions so that this shared environment is explicit and reproducible.

### 11.2 Held-out theory suite

Use a deterministic outcome-independent suite selection:

1. Build and seal the full current theory/goal manifest and topological
   order. Resolve ties by bytewise theory name and theorem dependency
   number, with qualified name as the remaining tie-breaker.
2. Select eight theories containing at least 32 eligible theorem goals,
   by the lowest digest of `phase4-heldout-v1` plus theory identity.
   If fewer qualify, use all qualifying theories and report the reduced
   suite; never pad it with outcome-selected goals.
3. Hold each selected theory's proof observations out of its initial
   model. Its imported ancestors provide the initial base. Construct
   the candidate chronology from actual theory dependencies and prior
   facts, never from outcome order.
4. Process every prior fact in order to establish the training stream.
   Select up to 128 measured goals per theory by the lowest digest of
   goal identity, then evaluate them in chronological order. This bounds
   prover work without pretending a selected goal has no predecessors.

Each selected theory is an independent evaluation episode. Its initial
training excludes itself, even if it was an ancestor or a target in a
different episode. Store handles and caches are isolated per episode
and condition. Hash both the complete update stream and measured subset.

### 11.3 Matched conditions

Use the same candidate inventory, feature availability, IDF-document
arrival schedule, prover versions, fact limits, and 30-second timeout
in paired conditions:

- **Static proofs:** imported human observations are fixed. Earlier local
  facts become candidates/documents with their normal self-priors, but
  their local proof observations do not train the model.
- **Incremental human proofs:** after a goal has been evaluated in both
  conditions, release its original human-proof observation and all other
  prior source facts according to the sealed stream. Never release the
  current goal's proof before its query.
- **Restarted incremental:** repeat the same training transitions with
  fresh worker processes at declared checkpoints, recovering only from
  base plus committed delta. Its model counts, rankings, and manifests
  must equal uninterrupted incremental execution.

Measure `mash` and `mesh` using E/128 and Vampire/96 one-shot cells. Keep
MePo/kNN deterministic ranking controls and a bounded ordinary schedule
smoke sample. No full-stdlib 24-slice rerun is required for a storage phase.

Phase 4's real effectiveness comparison concerns human-proof learning.
The checked hammer-success consumer is tested with real kernel proof
fixtures. Live hammer-success effectiveness is measured after Phase 5's
producer lands; do not claim it was measured here.

Report proved/reconstructed counts and paired deltas, per theory and
overall, with the exact paired outcomes and the existing paired
binary-difference normal 95% interval. For wins `w`, losses `l`, and
paired goal count `n > 1`, use `delta = (w-l)/n` and standard error
`sqrt(((w+l)/n - delta^2)/(n-1))`, multiplied by
`1.959963984540054`. With fewer than two goals report no interval.
This is the method already implemented by
[paired-result.jq](../src/holyhammer/tools/phase3-s30v5/paired-result.jq),
lines 3–14. Label it a goal-level descriptive interval: it does not model
within-theory dependence or establish generalization beyond the sealed
suite. Report each theory separately and impose no significance gate.
Investigate
every lost goal without changing the sealed suite or tuning constants.
The parent requires measuring the delta, not a guaranteed positive delta;
an observed loss is reported honestly as a Phase 8 tuning input.

### 11.4 Journal and resume semantics

Record for every query:

- Source-view, candidate-pool, feature-document, and observation digests.
- Cutoff, episode, learning condition, source ordering, reset epoch,
  model generation, and committed journal generation.
- Base manifest, extractor/hash regime, model-policy identity, requested
  filter, selected premise digest, and normal prover/reconstruction data.
- Queue/ready/commit status and extraction/cache timing counters.

The unit of resume is a completed paired goal plus its following learning
transition. Write the evaluation checkpoint and required learning-store
generation durably before marking that unit complete. On restart, recover
the exact prefix; replay of an equal observation is idempotent. Never mark
a goal completed before the learning transition required for its successor
is recoverable. A cached prover outcome cannot stand in for a missing
training-state certificate.

## 12. Validation and measurable exit criteria

### 12.0 Validation follows changes and dependency milestones

All acceptance requirements below remain mandatory. Validation is staged
so defects are found before dependent measurements, while valid passing
evidence for unchanged components is retained.

| Stage | Required validation |
|---|---|
| Implementation, TASK_01–29 and later fixes | Batch related edits; run narrow tests for changed behavior and affected dependencies. Add meaningful regressions with the implementation. Run broader checks when the changed contract requires them, such as both kernels for a new shared kernel API. |
| Before experiments, TASK_30 | Audit retained correctness/build/kernel/platform/prover evidence, fill missing or invalidated coverage, check changed integration paths, and complete one successful full-corpus preparation and seal before outcomes. |
| Experiments, TASK_31–33 | Consume TASK_30's fixed inputs and resumable stores; perform the required readiness, paired, and restart measurements. Changes invalidate only the evidence and measurements that depend on them. |
| Closure, TASK_34 | Audit every acceptance requirement against valid evidence, exercise the final documented user workflow in fresh processes, and check documentation. Repeat expensive checks only if a relevant change or failure invalidated them, or required evidence is missing. |

Retained evidence must identify its command, result, source/dependency and
runtime identities, kernel/platform/prover configuration where relevant,
and the contract it covers. A different commit alone does not invalidate
unchanged components. Explain why reused evidence still applies; a changed
implementation, dependency, sealed input, environment assumption, or a
failure contradicting that result requires affected checks to be repeated.
Missing, failed, or out-of-scope evidence never counts as passing coverage.
Record the specific invalidation reason before an expensive rerun. Do not
repeat checks merely to refresh a receipt, after a documentation-only
change, or because another task starts.

Freeze source, test files and runtime outputs before a harness consumes
them, including tests loaded at execution time. Use its declared working
directory, heap, and dependencies; batch fixes before rebuilding. A
passing gate on that frozen candidate is reusable until invalidated.

TASK_30 preparation produces the full experiment inputs: the corpus,
separate stores, deterministic manifests and seals. It is required work,
not an optional extra test. Verify outcome-independent selection, exact
coverage, episode/condition isolation and working restart behavior before
TASK_31–33 consume it. Its successful integrated preparation/dry-run is
reused; do not launch another whole-corpus preparation or duplicate dry-run
solely for a certificate. Failed preparation still requires a successful
replacement after targeted fixes; reuse unaffected inputs and evidence.

If a later fix changes sealed inputs or execution semantics, validate the
changed integration path, produce a compatible seal and repeat affected
measurements; never combine incompatible observations. Documentation-only
changes do not trigger new corpus production or measurement runs. Keep
bulk preparation and validation separate from timed readiness trials.

### 12.1 Correctness tests

Add meaningful selftests grouped by contract. Use §12.0 to schedule
execution and reuse passing evidence; this matrix is not a requirement
to rerun all groups at every task or milestone.

| Group | Required cases |
|---|---|
| Identity/codec | Qualified-name revisions; hypothesis changes; types; same base-name constants from different theories; alpha-equivalent goals with distinct feature variants; arbitrary escaped strings; unsupported versions; malformed sizes; exact duplicate detection. |
| Feature capture | Ordinary uncached vs captured extraction; binder clashes; nested binders/closures; queried/unqueried constant changes; both directions of witness invalidation; concurrent context change; both kernel implementations. |
| Dependencies | Broken vs empty proof; original count over the limit despite few resolvable premises; missing model members; aliases; deleted/rebound names; definitions and pure-logic projection. |
| Model | Static compatibility; one self-prior; multiple proofs share one document; audit-only updates do not change counts; first/last eligible witness activation/retraction; pure-logic training projection; incomplete evidence cannot alias a smaller proof; anonymous documents never become candidates; retraction/rebuild equivalence; IDF invalidation. |
| Base | Round-trip against live extraction; stale theory/parent revision; incompatible hash regime; missing/corrupt base; partial build; duplicate theory resolution; concurrent builders and variant publication; read-only installation; copied output layout. |
| Prepared selectors | Exact canonical/count/ranking parity; actual loaded-build binding; unbound self-claimed headers rejected; corrupt/replaced/truncated blocks; new/overlapping ancestor combinations; zero full-corpus preparation on valid cold/warm paths; indexed snapshot plus tail, lagging index and reset races; original kNN parity. |
| Journal | Partial header/frame/trailer; interior corruption; short writes; failed sync; concurrent commits; duplicate retries; compaction racing append; reset racing an old worker; newer schema is untouched. |
| Lifecycle | Load-before-service initialization; provisional save/promotion; failed export; silent restore; stale publication; namespace capture; graceful shutdown; interrupted flush; heap restart. |
| Proof boundary | Reconstructed minimized fixture admitted; ATP-only/reconstruction failure rejected; incomplete premise resolution; duplicate cache replay; empty named premises; invalid conclusion or extra theorem hypotheses; new oracle tag rejected and ordinary disk marker accepted. |
| Evaluation | Independent target/future leakage sentinels for candidates, IDF documents, and observations; query extraction adds no document; episode isolation; equal restarted rankings/counts; incomplete paired checkpoint; model digest mismatch; forbidden ambient user journal. |

Use real subprocesses for interprocess-lock, abrupt-exit, and restart
tests. Use injected file operations/failpoints for deterministic partial
write and synchronization failure coverage; these complement actual
subprocess tests rather than pretending thread-only tests cover crashes.
Use bounded barriers and deadlines, not timing-sensitive sleeps, for
concurrency tests.

### 12.2 Attachment, cold readiness and warm selection benchmarks

The architectural acceptance requirement is negligible goal-independent
preparation on the valid-artifact normal path (§§7.4–7.5), independently of
the existing 10-second whole-session ceiling. A result below 10 seconds
does not excuse mandatory whole-library evidence reconstruction. Prove
normal-path work counters and artifact accesses as well as elapsed time;
label recovery.

Measure from a fresh HOL process after its declared theory-loading
boundary to completion of the requested selection context and rankings.
Also report total process-start-to-readiness and theory-load time. A
returned job ticket or a temporary MePo-only result does not satisfy full
learner readiness.

Report selector attachment time/bytes during theory loading AND after that
boundary, then user snapshot/tail recovery, goal feature extraction and each
requested selector's query work. Record how much of each stage overlaps.
The fixed goal batch includes actual ranking; it is neither pure preparation
time nor the latency of a single warm call. Count all attachment work in
the end-to-end report even when it occurs before the post-load timer.

Seal the executable/kernel, machine CPU/memory, OS/filesystem, loaded
theories, base manifest, selected goal batch, and cache setup. Run 20
fresh processes for each condition and report every observation, median,
nearest-rank p95, peak resident memory, and bytes read/written:

1. Valid build-generated per-theory data, empty user delta, and no
   assembled per-user model cache. Prepared base selector segments, including
   sparse counts/indexes, are present and allowed. Their attachment must not
   trigger a canonical rebuild merely because this per-user cache is absent.
2. Valid base plus a committed user delta, with a compatible assembled
   cache/indexed snapshot. Restore the snapshot and committed suffix;
   report suffix size/work and include a matching nonempty-tail case.
3. Same evidence with all derived selector artifacts removed, requiring
   canonical string conversion, index/model rebuilding and publication.
   This is explicit recovery cost, not normal startup.
4. Missing/stale base fallback, reported separately as recovery cost.

The declared **engineering budget is p95 <= 10 seconds** for conditions
1 and 2 on the sealed whole-stdlib profile. This makes the parent's
“usable in seconds” requirement testable; it is a plan-level budget,
not a measured result or a promised speedup. Record feature extraction
counts and require zero re-extraction of valid matching base rows.
Condition 3 must give identical data/rankings; its conversion cost is
reported. Condition 4 must remain correct and responsive to cancellation.

“Fresh process” does not mean a cold OS page cache. Report OS-cache
conditions explicitly. Do not require privileged cache-dropping commands
for the standard gate or label warm-page-cache results as physical
cold-disk measurements.

Separately measure warm public calls for every requested filter, with an
unchanged attached corpus/model and new goals. Predeclare goals, candidate
views and repetitions; obtain at least 20 observations per selected goal and
filter, and report per-goal and pooled median/p95, feature extraction,
scoring/context times and bytes/work counters. Add change/update/retraction
and snapshot-plus-tail restart cases. Confirm unchanged segments are reused
and work follows the changed data rather than the entire prior corpus.
The cold 10-second ceiling is not a warm per-goal latency allowance. This
redesign sets no additional numeric warm-call SLA without an owner decision.

Measure the original `develop` kNN path (or an explicitly source-identical
reference harness) on comparable theory/goal/candidate inputs, with cold and
warm cases separated. Keep baseline/runtime identities and report any input
or lifecycle differences. Do not infer the baseline's preparation cost or
ordinary-call latency from the expanded selector benchmark. Preserve exact
kNN outputs and report added attachment/query overhead explicitly.

If the budget fails, profile extraction, conversion, sparse counts,
MePo construction, and I/O separately and optimize within these contracts.
Do not relax the threshold, omit selector construction from timing, or
claim unmeasured performance to close the phase.

Earlier 16–17-second diagnostic points describe the eager reconstruction
implementation, not an intrinsic preparation requirement or a measurement
of `develop`. Keep their raw evidence and frozen consumers. Reuse valid
canonical inputs, suites, stores and unaffected correctness evidence; derive
and validate the new selector artifacts once, freeze a new consumer identity,
and record exactly which integration/measurement evidence is invalidated.
Never edit old seals/stores in place or mix old/new observations. The
redesign alone does not authorize another full canonical preparation,
restarting an experiment, changing its outcomes or resetting a journal.

### 12.3 Build and integration checks

Apply §12.0's change and milestone policy to these required contracts.
TASK_30 consolidates their passing evidence before experiments; TASK_34
checks that it remains valid. Neither milestone automatically reruns all
checks from earlier tasks.

- After a batch of compiled-source edits, run the affected directories'
  `selftest.sml` harnesses through Holmake with the correct heap band.
  New or changed shared kernel APIs require standard and experimental
  kernel coverage; retain those results while the relevant code and
  dependencies remain unchanged.
- `bin/build -t --seq=tools/sequences/upto-parallel` is the repository's
  kernel/library sanity pass. Run it after a batched compiled change at
  the affected integration/dependency milestone when no applicable pass
  exists. Reuse a valid pass rather than rebuilding for every edit,
  fixer, task transition, or report. It does not replace affected
  HolyHammer directory tests. Full builds use `-F` explicitly.
- Run HolyHammer's affected hermetic tests for changed integration paths.
  Reuse pinned-prover smoke results when executable bytes, configuration,
  and relevant execution paths are unchanged. Retain standalone/full/
  partial build-target and missing-prerequisite evidence; repeat only
  affected cases when build behavior changes or coverage is missing.
- Check changed-file style with `tools/h4pedant` and repository whitespace
  checks. Follow existing Makefile recipe-tab conventions; source files
  contain no tabs or trailing whitespace and normally stay below 80
  columns. Documentation-only edits need documentation checks, not builds.
- Persistence lock/rename and crash/restart contracts require real Linux
  process evidence. Reuse it while the adapter, lifecycle dependencies,
  and platform assumptions remain valid; changed integration still needs
  targeted restart coverage. macOS persistence validation is outside
  Phase 4 by owner decision.

Phase 4 exits only when these checks pass, recovery and restart invariants
hold, user-theory evidence survives a new process, the held-out comparison
is recorded, and the readiness gate is measured and met. No Phase 5 live
learning result is necessary for this phase's exit.

## 13. Implementation work packages

Each package lands its tests with its implementation. Dependencies below
are technical dependencies, not permission checkpoints.

| Package | Work | Depends on | Acceptance |
|---|---|---|---|
| W1 | Add snapshot readers and `dest_abs_using`; factor captured feature extraction and witness generation. | Existing Phase 3 | Exact uncached reference behavior, no live-context reads in worker path, both kernels compile. |
| W2 | Implement `hhLearnData` identities, documents, observations, versioned codecs, and eligibility metadata. | W1 for feature variants | Round-trip and identity adversarial tests; approved decisions represented without information loss. |
| W3 | Generalize NB to C/D/O; add incremental/retraction operations and retain compatibility wrappers. | W2 | Static equality, P4-4 count invariants, incremental/rebuild equivalence, unchanged kNN/MeSh scoring. |
| W4 | Factor `hhTheoryInventory`; implement `hhLearnBase`, per-theory generator/resume and validated selector-artifact publication. | W1, W2 | Coverage, exact canonical/selector parity, immutable build binding, real-theory round-trip and stale/missing recovery. |
| W5 | Implement journal framing, lock adapter, replay, commit, reset epoch, migration, and compaction. | W2 | Multi-process and injected-failure recovery tests; no acknowledged lost commit. |
| W6 | Implement directly usable selector segments, exact contribution composition, indexed user snapshots and optional assembled caches. | W3, W4, W5 | Source/attached/rebuilt views agree; normal attachment avoids full canonical reconstruction; bad bindings use safe recovery. |
| W7 | Implement `hhLearnSession`, captured-context lifecycle, provisional promotion, commands, shutdown, portable heap-lifecycle hooks and checkpoint wrappers, and diagnostics. | W3–W6 | No training/I/O under query locks; restore/reset/publication races covered; actual initialized-service heap restart; persistence across fresh processes. |
| W8 | Wire public hammer entry points and explicit-data TacticToe hook; add lazy captured selector constructors and Phase 5 consumer contract. | W7 | Existing API smoke tests, pool enforcement, checked proof fixtures, no premature live producer. |
| W9 | Add standalone wrapper and optional build target to both drivers; document generated data handling. | W4, W6 | Full/partial target behavior, non-target build unchanged, read-only installation path tested. |
| W10 | Add explicit training views, journal version/provenance, paired chronological runner, and resumable state transitions to `hhEval`. | W3, W5, W7, W8 | Leakage sentinels, isolated stores, restart equality, rejected incompatible resume. |
| W11 | Consolidate valid evidence, integrate the prepared-selector redesign, seal fixed inputs, then measure cold attachment/readiness, warm queries and bounded held-out comparisons. | W8–W10 | Normal-path zero-rebuild contract and all section 12 gates with independently checkable evidence. |
| W12 | Audit acceptance evidence, exercise the final user workflow, and update documentation, release notes, and the phase closure report. | W11 | Owner decisions and measured limits accurately documented; no claims for deferred Phase 5 features. |

W3, W4, and W5 can proceed independently once their shared data contract
is fixed. W6 and W7 must not precede that contract with temporary formats
or stubbed locking. Resolve failures in the shared abstraction rather than
adding prover-, theorem-, platform-name-, or benchmark-specific exceptions.

The 2026-10-19 redesign is remaining TASK_31 work, covering the necessary
extensions to W4/W6–W9/W11: prepared artifact production, validation and
attachment, indexed user recovery, public query/update integration and
cold/warm measurement. Implement and validate these dependency milestones
before the final 80 trials; do not treat TASK_31 as measurement-only.
Completed TASK_01–30 remain historical milestones. Their earlier acceptance
does not establish the new normal-path contract. TASK_32–33 preserve their
sealed cohorts; a shared-source/runtime change needs explicit compatibility
and invalidation accounting before any replacement execution epoch.

## 14. Documentation and closure artifacts

Update `src/holyhammer/README`, build help, and
`release-notes/next-release.md` with state paths, generation, recovery,
commands, read-only behavior, and the Phase 5 handoff. Update ignore/clean
rules so generated base/cache files are never committed and normal clean
operations do not erase the user's journal.

At TASK_34, audit all acceptance evidence under §12.0 and exercise the
final documented workflow: generate/load base data, learn a user-theory
proof, persist it across a fresh process, recover/restart, and use the
checked-consumer fixture. Check actual user-facing commands and generated
file handling. Reuse valid earlier kernel, platform, prover, preparation
and measurement evidence; repeat expensive checks only for invalidated or
missing coverage. Do not claim closure from an evidence inventory alone.

Write `.agent-files/reports/PHASE4_EXIT.md` containing:

- Exact code, toolchain, theory/base, runtime, and training-policy hashes.
- Passed/failed correctness, build, platform, and recovery checks.
- Readiness observations and the declared budget, with timing boundaries.
- Normal-path zero-rebuild/access counters; selector artifact provenance,
  attachment costs, warm per-goal distributions and matched kNN baseline;
  incremental-update and indexed restart evidence, with recovery separated.
- Held-out manifests, proof/candidate chronology, paired counts/deltas,
  model-generation certificates, and investigation of losses.
- Cross-session user-theory and checked-consumer evidence, clearly
  distinguishing the deferred Phase 5 producer.

Generated benchmark journals and runtime artifacts belong under isolated
ignored evaluation directories; the report links their sealed manifests
and digests. New research reports remain under `.agent-files/research/`.

At implementation closure, update the parent phase description to state
the approved structural identity and distinct-proof semantics, canonical
strings/derived-cache split, actual `Theory.hash` stamp, and measured
readiness. Do not overwrite its historical Phase 3 evidence or mark later
phase capabilities complete.
