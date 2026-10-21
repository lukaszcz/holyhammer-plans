# Phase 4 persistent learning: source investigation

Date: 2026-09-07. Audience: owner and Phase 4 implementers.
Status: research and implementation-plan review complete; all five owner
decisions approved. Implementation and performance measurements remain
future work.
This is a research report, not the implementation plan.

## Scope and provenance

Investigate the persistent-learning phase of
[the parent plan](../../PLAN_sledgehammer_parity.md), using the current
HOL4 implementation, the archived Isabelle implementation, and the local
papers. Identify architectural choices before writing
`.agent-files/PLAN_phase_4.md`. No implementation decisions are inferred
from missing requirements.

HOL4 source commit: `ff9c30e5196532918da5edd54745f6244dda3717`.
Planning-repository commit at investigation start:
`1697e9ffac9bccc24e6afb0e06e15a6b5f157227`.
Isabelle archive commit:
`f7e02b7e1f311d9c41ee075d22ff788b3e0de6db`, as recorded in
[the archive manifest](../../sources/README.md).

The deep-research skill's `update_plan` tool was unavailable in this
session's tool inventory. Research proceeded through discovery, focused
source audits, independent verification, and this synthesis. Two bounded
research workers audited Isabelle persistence and HOL4 build/lifecycle
interfaces; the coordinator audited the learner, live path, evaluation,
and literature, and independently read the consequential worker evidence.

The primary evidence is local and pinned. The author's online
[MaSh manuscript](https://www.cs.vu.nl/~jbe248/mash2.pdf) was also opened
successfully. Published runtime measurements are historical observations,
not promises about the current HOL4 implementation.

## 1. Fixed requirements and boundaries

The parent plan already specifies per-theory generated base files,
build-time extraction, a versioned per-user append-mostly delta journal,
delta-over-base precedence, compaction, background learning, configurable
state location, stale-base fallback, and explicit learning commands.
It places the minimized-success producer in Phase 5. These commitments
are requirements, not research-derived defaults. See parent decisions D5,
section 5, and section 7 Phase 4.

The Phase 3 plan fixes existing HOL4 feature extraction and the existing
kNN algorithm, alongside the NB port and MeSh. Its prohibition on
`src/AI/machine_learning/` changes was a Phase 3 constraint. Persistence
must state any Phase 4 change to those interfaces explicitly rather than
mistaking that historical constraint for an unexamined implementation
requirement. See [Phase 3 P3-1/P3-2 and section 3](../../PLAN_phase_3.md).

## 2. What the literature establishes

### 2.1 Durable examples and derived learner state

The MaSh paper stores tuples containing fact identity, visibility
parents, features, and proof dependencies. It separates cached
goal-independent computation from query-time ranking. It describes
incremental dependency-use and feature-use counts. These support a
distinction between durable training evidence and derived model state;
they do not prescribe a HOL4 disk format or memory mapping.
[MaSh paper](../../papers/mash2-jar2016.txt), sections 3.1–3.3,
text lines 217–250 and 302–310.

The paper distinguishes human proof data from minimized machine proof
data. Its explicit prover-learning mode replaces human dependencies
with a minimized machine proof. Anonymous successful goals are stored
as invisible training examples, so learning need not create a selectable
theorem. These are different operations whose HOL4 counterparts need
explicit semantics. Same paper, section 4.1, lines 478–503, and section
4.3, lines 578–595.

The paper's automatic learning begins on hammer invocation, including
synchronous processing below its stated new-fact threshold. The parent
HOL4 plan additionally specifies theory-load triggers and nonblocking
learning. Those are HOL4 requirements, not a literal port of the paper's
trigger policy. Same paper, sections 4.2–4.3, lines 524–595.

### 2.2 Changes and reusable identity

MaSh's paper leaves deleted facts in its model and filters unavailable
suggestions. Renaming is deletion plus addition; formula and proof
changes are not tracked. This explicitly permits degraded predictions
after edits. It does not establish the parent's stale-base validation
mechanism. Same paper, section 4.4, lines 602–637.

The HOL(y)Hammer paper describes a stronger alternative: recursively
content-name defined symbols, normalize and content-name statements,
and reuse proofs only when their dependencies exist in the new project
and precede the target. It explicitly discusses the difficulty of HOL
type identity. That design is a substantial alternative to the parent's
qualified-name identity, not an interchangeable hash function.
[HOL(y)Hammer paper](../../papers/arxiv-1309.4962-flyspeck-hh.txt),
section 3.3, lines 573–612.

### 2.3 Evaluation must control training chronology

The MaSh evaluation processes lemmas in theory/text order. Earlier
lemmas and their proofs may train later predictions. It does not train
on a target proof before testing that target.
[MaSh paper](../../papers/mash2-jar2016.txt), section 5,
lines 645–673.

The HOL(y)Hammer reuse protocol separately checks dependency chronology
to prevent cyclic training data. Its feature-extraction and training
timings concern the historical HOL Light system, not this branch's
cold-start target.
[HOL(y)Hammer paper](../../papers/arxiv-1309.4962-flyspeck-hh.txt),
lines 149–197 and 589–597.

## 3. Isabelle persistence: verified implementation details

All source references in this section refer to the pinned
[sledgehammer_mash.ML](../../sources/sledgehammer_mash.ML), unless
another module is named.

- Disk location is `$ISABELLE_HOME_USER/mash_state`, lines 132–133.
  Records encode proof kind, name, parents, features, and dependencies,
  lines 655–663 and 708–710. The version header is
  `*** MaSh version 20190121 ***`, line 651.
- Loading compares modification times, lines 665–680, and reconstructs
  learner vectors and frequencies from records, lines 699–703.
  Older versions are deleted and reset; newer versions raise a guard
  exception, lines 691–697. These are reference behaviors, not approved
  HOL4 migration rules.
- Saving appends dirty names or rewrites the file, with batches of 500
  records, lines 712–729. The saver uses direct write/append and catches
  I/O failure before advancing memory time and clearing dirty records,
  lines 728–737. It does not implement a transactional durable journal.
- Duplicate names are ignored during load: `add_node` catches
  `Symtab.DUP` and returns its original accumulator, lines 570–578;
  loading folds in file order, lines 684–695. Thus the pinned file
  reader must not be described as latest-record-wins. HOL4's explicit
  delta precedence requires its own defined replay semantics.
- The 30-second constant, line 1310, is a checkpoint interval checked
  between facts during batch learning, lines 1399–1404 and 1435–1439.
  Final commits also occur, line 1422. It is not an independent periodic
  disk-flush service. Individual proof workers update immediately,
  lines 1285–1302.
- New examples extend learner counts; changed dependencies trigger a
  model rebuild, lines 1366–1372. Serialization of final floating-point
  rankings is not the persistent model used here.
- Named fact nicknames use name hints. Local/unnamed nicknames use
  bounded crude printing, not a hash, lines 771–800. That printing omits
  types and reduces constant names to base names. It is not a suitable
  claim of structural identity for HOL4.
- Current facts supply the nickname-to-theorem lookup; unavailable
  names are discarded, lines 802–809. The access graph does not create
  theorem values.
- Dependency edge checks discard their updated graph via `(deps, _)`,
  lines 1238 and 1254. Active learning calls supply empty parent lists,
  lines 1294 and 1416. Persisted dependency lists still train the model;
  a description of the paper's visibility graph must not be substituted
  for these exact source operations.
- Anonymous examples have date/time/serial identities, lines
  1274–1276. Only used facts already known to the graph are retained,
  lines 1288–1290. Repeated equal proofs are therefore not inherently
  deduplicated by a structural example key.
- Reset deletes the file and clears the synchronized variable, lines
  762–764 and 1227. It does not cancel workers or establish a reset
  generation barrier in those operations.

The minimizer calls learning after obtaining minimized facts and before
subsequent preplay. Disabling minimization bypasses that callback.
See [sledgehammer_prover_minimize.ML](../../sources/sledgehammer_prover_minimize.ML),
lines 209–235 and 252–267, and
[sledgehammer.ML](../../sources/sledgehammer.ML), lines 661–663.
The launcher additionally passes chained facts to learning before
launching prover slices, lines 678–689. These facts prevent treating
the source as evidence for an exclusive reconstructed-success trigger.

The [development manual](../../papers/sledgehammer-manual-devel-root.tex),
lines 533–555, defines unlearn, learn_isar, learn_prover, and the two
reset-then-learn variants. HOL4's base-plus-delta arrangement introduces
an additional question: whether reset preserves or masks the base.

## 4. HOL4 identities, features, and training

### 4.1 The actual theory revision stamp

Kernel `Dep` IDs are `(theory name, theorem number)`; there is no
revision stamp in that datatype.
[Dep.sml](../../../src/prekernel/Dep.sml), lines 21–24.
The current harness already calls `Theory.hash thy` its `dep_stamp`.
[hhEval.sml](../../../src/holyhammer/hhEval.sml), lines 744–746.

`Theory.hash` reads the hash from the loaded theory graph. Export
computes SHA-1 over generated `.dat` content. That content includes
parent identities and theorem dependency tags.
[Theory.sml](../../../src/postkernel/Theory.sml), lines 303–305,
322, and 1110–1127;
[TheoryPP.sml](../../../src/postkernel/TheoryPP.sml), lines 722–765;
[ThyDataSexp.sml](../../../src/postkernel/ThyDataSexp.sml), lines 208–219.
Consequently, a rebuild with identical serialized data retains the
hash. The precise condition is changed data identity, not merely
running the build again.

### 4.2 Persisted feature IDs need a compatibility definition

`mlFeature.fea_of_goal` hashes string features to integers and deduplicates
them. The hash modulus depends on `Int.maxInt`: small-integer and
large/arbitrary-integer runtimes use different values.
[mlFeature.sml](../../../src/AI/machine_learning/mlFeature.sml),
lines 89–114;
[aiLib.sml](../../../src/AI/aiLib.sml), lines 34–50.
An integer-feature format therefore needs the actual hash regime and
extractor identity in its compatibility contract. Alternatively, a
canonical string representation can be hashed when loaded. These are
representation alternatives, not an approved change to Phase 3 features.

`hhLearn` already has a framed structural goal digest that includes
types, theory-qualified constants, binder positions, and a canonical
assumption set. It keeps free-variable and type-variable names.
[hhLearn.sml](../../../src/holyhammer/hhLearn.sml), lines 124–192.
It is not definition-based symbol identity. Choosing it for persistent
anonymous identities would need reconciliation with the parent's
printed-term nickname wording.

### 4.3 Preserve evidence completeness

The dependency table retains fetchable dependencies, original
dependency count, and an intact flag. Its public `dependency_entries`
projection loses the latter two fields.
[hhLearn.sml](../../../src/holyhammer/hhLearn.sml), lines 102–106
and 279–312. Persisting only that projection would change training
eligibility after reload.

NB rejects dependency training for definitions, broken dependency data,
proofs above the configured dependency limit, or dependencies absent
from the model. It excludes pure-logic dependencies and gives each
fact a self-training prior. These decisions must survive persistence
round trips.
[hhLearn.sml](../../../src/holyhammer/hhLearn.sml), lines 359–433.

The current NB trainer ties each training example to a candidate fact;
it has no independent proof-example input. Anonymous examples and
multiple proofs require a deliberate separation of candidate facts,
training examples, and model counts. The current `idf_nfacts` equality
check also makes the document-frequency population an explicit concern,
lines 359–380.

### 4.4 Live integration and cache invalidation

The public hammer path still calls `mlThmData.create_thmdata` before
`hhLearn.create_context`. Adding a base loader only to the harness's
`create_thmdata_for` would not accelerate that entry point.
[holyHammer.sml](../../../src/holyhammer/holyHammer.sml),
lines 176–189 and 202–208.

The learner context cache is keyed by current theory name and feature
rows. It is not keyed by a persistent model generation or changed
proof dependencies. A persistent update can therefore require a new
context even when feature rows stay equal.
[hhLearn.sml](../../../src/holyhammer/hhLearn.sml), lines 701–766.

The existing explicit context constructor accepts different candidate
and model theorem data, providing a useful partial-model integration
surface. However it still trains NB and constructs MePo/stature state
when called, lines 729–745. Base I/O latency alone cannot establish
end-to-end readiness.

## 5. Background execution and lifecycle

`TheoryDelta` provides theory load/export/new-theory and binding-change
events. The export event runs before scrub/serialization/hash
computation. `TheoryLoaded` follows sealing.
[TheoryDelta.sml](../../../src/postkernel/TheoryDelta.sml), lines 5–17;
[Theory.sml](../../../src/postkernel/Theory.sml), lines 1039–1045
and 1196–1198. An export hook is not a successful post-export callback.

HOL4's live context is process-global. `Context.snapshot` returns an
immutable value; `restore` emits no theory events. Context data slots
travel with the snapshot, but are not serialized into theory `.dat`
files. The interface explicitly forbids treating global restore as
an ordinary scoping operation.
[Context.sig](../../../src/prekernel/Context.sig), lines 14–40
and 67–95.

Consequences for the implementation plan: hook-only visibility caches
cannot cover restores; background code must not restore an old context
globally to inspect it; captured pure data and snapshot-aware interfaces
need an explicit boundary. Persistent training history and the current
set of admissible theorem values are distinct state.

HOL4's `Synchronized.timed_access` acquires an ordinary mutex before
applying the condition-wait timeout.
[Synchronized.sml](../../../src/portableML/poly/Synchronized.sml),
lines 42–57;
[Multithreading.sml](../../../src/portableML/poly/Multithreading.sml),
lines 95–118. A short timeout argument does not bound mutex acquisition,
disk work, or model rebuild time. This is a verified HOL4 fact, not a
claim about an unarchived Isabelle synchronization implementation.

Existing atomic-write helpers use temporary files and rename;
append helpers merely open, write, and close.
[aiLib.sml](../../../src/AI/aiLib.sml), lines 1086–1108.
POSIX advisory locking is already used in
[tttUnfold.sml](../../../src/tactictoe/src/tttUnfold.sml),
lines 1435–1458. Those primitives do not themselves define journal
transactions, reset ordering, valid-prefix recovery, or power-loss
durability. The requested persistence guarantees must determine their
composition.

## 6. Build and harness integration

The Poly/ML build driver builds and uploads each selected source
directory, then finalizes build bookkeeping. Its positional dispatch
accepts only an empty target list.
[tools-poly/build.sml](../../../tools-poly/build.sml),
lines 139–167 and 227–230. The shared
[build option datatype](../../../tools/build/buildcline_dtype.sml)
does not currently contain a learning-base option.

The harness already discovers theories from `sigobj/SRCFILES` plus
recursive `.dat` discovery and reports extra coverage.
[hhEval.sml](../../../src/holyhammer/hhEval.sml), lines 372–441.
It also locates source directories and loads theories by temporarily
changing working directory, lines 2707–2753. This is a headless worker
mechanism, not a safe concurrent REPL-loading operation. The base tool
needs a defined manifest, duplicate-name policy, prerequisite checks,
and partial-build coverage; discovering a `.dat` path alone does not
establish a unique loadable theory.

Current evaluation separates candidate-pool restriction from model
construction. `select_filter` builds a context from all target-theory
data before passing the chronological pool to `rank`.
[hhEval.sml](../../../src/holyhammer/hhEval.sml), lines 1542–1587.
`create_thmdata_for` includes the target's ancestors and the target's
DB facts; `build_context_for` trains on that full data.
[hhLearn.sml](../../../src/holyhammer/hhLearn.sml), lines 212–244
and 750–752.

Thus the existing candidate-pool restriction is not a held-out training
cutoff. Phase 4's learned-versus-static evaluation requires an explicit
training boundary, isolated user state, ordered updates, and enough
journal provenance to reproduce each model snapshot. This observation
does not alter the owner-approved historical Phase 3 acceptance record.

Current scheduler suggestions retain the original ATP-used lemma list,
while reconstruction can minimize its generated tactic text.
[hhSchedule.sml](../../../src/holyhammer/hhSchedule.sml),
lines 420–438;
[hhReconstruct.sml](../../../src/holyhammer/hhReconstruct.sml),
lines 38–57. The suggestion's `lemmas` field cannot be assumed to be
the minimized proof set. The Phase 5 learning producer needs a typed
result carrying its actual evidence; parsing printed tactic text is
not a principled substitute.

## 7. Decision and evidence gap ledger

The rows below track owner requirements, not uncertain source claims.
Decisions are recorded only after an explicit owner answer.

**Planning discretion, owner instruction 2026-09-07.** Surface only major
architectural decisions. Decide smaller questions with reasonable
judgment. This updates the initial question-by-question procedure:
the remaining ledger is an investigation checklist, not a promise to
ask the owner about every row. Ask only where a choice changes major
architecture, learning semantics, phase scope, or acceptance requirements.
Document smaller choices directly in the implementation plan, consistently
with the parent requirements and approved P4 decisions.

### Approved decisions

**P4-1 — Revision-scoped reuse (A), approved 2026-09-07.**
Bind persistent learning records to the theory revisions they depend on.
Keep historical records, but activate only records compatible with the
current theory revisions. Use HOL4's existing theory hashes for revision
identity. A changed theory can invalidate learning for unchanged facts
within it; that conservative granularity is accepted. Expose compatibility
through an extensible interface so finer fact-level revalidation or
definition-based identity can be added by a later explicit decision.

Alternatives presented: (B) fact-level revalidation of goals, premises,
types, and constant meanings; (C) recursive definition-based content
identity supporting renamings and cross-project reuse. Neither is part
of the approved Phase 4 compatibility policy.

**P4-2 — Canonical strings plus derived integer caches (C), approved
2026-09-07.** Canonical feature strings are the authoritative durable
records. Runtime-specific integer caches are regenerable and usable only
when their extractor and hash configuration match. Rebuilding those
caches does not require re-extracting proof features. This preserves
Phase 3's feature extraction and ranking algorithms while separating
durable evidence from its runtime representation. Portability is within
a compatible extractor schema; schema changes still require explicit
compatibility handling. `mlFeature.sig` already exposes `sfea_of_goal`.
No choice of a literal memory-mapping primitive is implied.

Alternatives presented: (A) versioned integer features only, tied to the
extractor and hash regime; (B) canonical feature strings only, hashed on
every load. Neither is the selected persistence architecture.

**P4-3 — Structural identity; names as metadata (B), approved
2026-09-07.** Use a versioned structural identity for the complete
assumption/conclusion pair of local and anonymous facts/goals, scoped
by P4-1 theory revisions. Display names are metadata. This explicitly
replaces the parent's printed-term nickname rule for unsaved facts.
Saved facts retain their qualified-name identities within revision
scope. Existing structural encoding at `hhLearn.sml` lines 124–192 is
an integration starting point, not definition-based content identity
or free-variable-renaming equivalence.

Alternatives presented: (A) name plus a printed-term hash using a
dedicated, versioned, fully typed printer; (C) persistent occurrence IDs
that distinguish separately observed instances. Neither is selected.

The existing feature extractor includes variable spelling
(`mlFeature.sml:31–34`), so structural statement equivalence must not
silently imply equality of extracted feature records. Any later
proof-example deduplication policy must specify its feature variant key.
The identity question does not decide when provisional facts may be
committed or which anonymous proofs may train the learner.

**P4-4 — Every distinct proof once (B), approved 2026-09-07.** Retain
every distinct eligible premise set and train once per distinct example.
Example identity includes goal identity, revision context, feature schema
and canonical feature set, and premise set. Different provenance for an
otherwise equal example enriches metadata without multiplying its training
contribution. Repeated runs and cache hits do not inflate training counts.
Different premise sets remain separate examples, so goals with more
distinct proofs carry more aggregate training weight. That tradeoff was
presented and accepted; no empirical superiority is claimed.

This explicitly separates fact-record delta-over-base replacement from
accumulating proof examples. A distinct human proof remains available
after a machine proof is learned. Candidate self-priors are not new
successful-proof observations. Success admission and the Phase 5 producer
boundary remain separate.

Alternatives presented: (A) one preferred proof per goal, with a minimized
hammer proof superseding human dependencies; (C) count every successful
observation, including repeated equal proofs. Neither is selected.

**P4-5 — Reconstructed minimized proofs only (A), approved 2026-09-07.**
Hammer-success training requires a minimized proof successfully
reconstructed in HOL4. Phase 4 provides the consumer interface and
tests; Phase 5 supplies minimized, reconstruction-verified proof events.
This is an admission boundary for durable proof examples, in addition
to the parent's requirement that advertised proofs be verified.

Alternatives presented: (B) minimized ATP-reported proofs regardless of
reconstruction; (C) separate reconstructed and ATP-only models with
ranking-time combination. Neither is selected.

### Implementation details delegated to planning judgment

| Requirement gap | Verified basis | Next action |
|---|---|---|
| Delta reuse after theory edits | Theory.hash and both papers' contrasting reuse policies | Resolved: P4-1, revision-scoped reuse |
| Portable persistence representation | Integer hash regimes; string features already exposed | Resolved: P4-2, canonical strings plus derived integer caches |
| Meaning of mmap-cheap | No literal storage primitive specified by parent | Specify derived-cache loading and measurable readiness; no unsupported mmap claim |
| Unsaved fact identity | Parent nickname policy; structural digest | Resolved: P4-3, structural identity with display-name metadata |
| Provisional fact persistence lifecycle | Sealing and silent restore; P4-1 revision scope | Specify provisional session state and commit after revision validation |
| Proof replacement, alternatives, repeated successes | One-example-per-fact trainer; MaSh anonymous nodes | Resolved: P4-4, every distinct eligible proof once |
| Success admission and Phase 4/5 boundary | Parent phase boundary; original lemma list in current suggestions | Resolved: P4-5, verified minimized events consumed in Phase 4 and produced in Phase 5 |
| Shared-process and crash guarantees | Global user path; available POSIX locks; nontransactional reference | Specify serialized commits and valid-prefix recovery within the approved journal architecture |
| Unlearn/relearn and pending jobs | Immutable base; reference reset lacks worker barrier | Define command semantics and reset-generation barrier |
| Build target behavior and corpus coverage | No current target dispatcher; existing harness discovery | Define optional post-build invocation and standalone tool |
| Held-out evaluation and cold-start threshold | Current training/pool split; parent exit wording | Specify isolated chronological evaluation and explicit measured readiness criteria |

The plan must retain existing approved architecture, document newly
approved decisions, and leave no unsupported performance promise.
Owner choices and delegated planning discretion can eliminate later
questions; remaining major choices are to be presented individually
rather than as an approval bundle.

## 8. Search record and stopping criterion

Discovery covered parent/Phase 3 plans, research indexes, paper/source
indexes, current module signatures, and both repository statuses.
Focused searches covered persistence and learning in the MaSh paper,
HOL(y)Hammer reuse, manual commands, MaSh state/load/save/update/reset,
current learner contexts and training, scheduler reconstruction results,
theory hashes and serialized dependency tags, feature hashing, context
restoration, build dispatch, theory discovery, atomic file writes,
advisory locks, timed synchronization, and memory-mapping identifiers.

The search found no filesystem memory-mapping implementation in the
audited HOL4 persistence-related modules; unrelated monadic `mmap`
functions are not such an implementation. This is a bounded source
search result, not a claim that Poly/ML cannot expose memory mapping.

Source discovery stopped after the consequential integration claims had
direct evidence. The five owner choices are now resolved. Focused
follow-up covered the selected storage primitives and concrete source
constraints exposed by the plan review, as recorded below. No unresolved
research or owner-decision blocker remains for this planning deliverable.
No compiled sources were changed and no performance benchmark was run.

## 9. Focused follow-up after the owner decisions

### Snapshot-aware feature extraction

Immutable theorem accessors and stored constant/type destructors can be
used against captured theorem values:
[Term.sml](../../../src/0/Term.sml), lines 872–879;
[Type.sml](../../../src/0/Type.sml), lines 161–168;
[Thm.sml](../../../src/thm/Thm.sml), lines 61–64.
However, the standard kernel's `dest_abs` calls `variant` on a binder
clash, and `variant` consults the current signature via `inST`.
[Term.sml](../../../src/0/Term.sml), lines 334, 367–382, 850–859.
`mlFeature` traversals reach this through abstraction opening and the
generic term walkers. Capturing theorem values alone is insufficient
to promise snapshot-independent feature extraction.

The owning DB and theory modules store immutable data in private
`Context.Data` slots. Their live readers can be factored into explicit
snapshot readers, without exposing those slots or restoring global state.
[DB.sml](../../../src/postkernel/DB.sml), lines 110–116 and 235–241;
[Theory.sml](../../../src/postkernel/Theory.sml), lines 160–167
and 250–259. Definition classification also needs the captured
user-definition names: the current helper otherwise materializes
constants through a live lookup.
[DefnBaseCore.sml](../../../src/1/DefnBaseCore.sml), lines 109–160.

### Generalizing the learner without changing its scoring formula

Candidate facts C, feature documents D, and proof observations O need
separate collections. The present trainer equates the IDF document
count with candidate count and self-trains every candidate.
[hhLearn.sml](../../../src/holyhammer/hhLearn.sml), lines 359–425.
Adding anonymous proof co-occurrences without adding their features to
D is invalid: the negative-score calculation requires an IDF entry
for every stored feature, lines 481–526.

The extension can keep the same NB scoring formula with one self-prior
per candidate, one IDF document per goal/feature/revision identity, and
one dependency-use contribution per approved distinct proof example.
This is a proposed materialization rule derived from P4-4, not a claim
that the current code already implements it. Anonymous documents do
not become candidate facts or kNN neighbors. The existing fact-based
kNN and human-Dep expansion remain the Phase 4 compatibility paths;
new proof evidence trains NB rather than adding a new ranking channel.

### Journal primitives

The official [Standard ML Basis Posix.IO specification](https://smlfamily.github.io/Basis/posix-io.html)
documents partial writes, `fsync`, immediate-failure `setlk`, and
blocking `setlkw`. An installed-Poly/ML type probe confirmed `fsync`
and `setlk` are present; `setlk` returns `FLock.flock`, not unit.
This verifies API availability, not filesystem-specific power-loss
guarantees. The plan must distinguish a queued update from a committed
one and define failure recovery explicitly.

### Build target parsing

Shared option parsing preserves positional arguments in `cmdline`
using `GetOpt.RequireOrder`.
[buildutils.sml](../../../tools/build/buildutils.sml), lines 337–343
and 414–415. Recognizing a named post-build target can use that existing
dispatch, without a second argument parser. Options remain before the
positional target. The two build drivers need matching semantics.

## 10. Final synthesis and artifact verification

The completed [Phase 4 implementation plan](../../PLAN_phase_4.md)
distinguishes verified current behavior from proposed interfaces and
delegated implementation choices. Its review resolved the following
contract issues:

- Incomplete human dependency evidence remains a source record until
  fully resolved; it cannot become a truncated canonical proof example.
- Distinct-proof deduplication retains separate eligibility witnesses.
  Audit provenance alone does not multiply training contributions.
- Chronological cutoffs cover candidate facts, feature documents, and
  proof observations independently. Query extraction adds no training
  document.
- Shared base-manifest publication is serialized, and journal reset,
  commit, compaction, and recovery have explicit generation semantics.
- Captured feature extraction accounts for binder spelling and namespace
  probes. Heap lifecycle hooks detach and rebuild process-local learning
  resources across save/load.

These are implementation specifications, not claims of implemented or
measured behavior. The plan supplies dependency-ordered work packages,
source references, adversarial tests, a bounded held-out comparison, and
an explicitly declared readiness budget. Performance, platform behavior,
and implementation correctness must be established by those future gates.

Artifact verification checked Markdown local-link targets, heading and
code-fence structure, table structure, tabs, and trailing whitespace.
The root implementation checkout remains unchanged. The planning
deliverables are the new plan and this research report in `.agent-files`.
