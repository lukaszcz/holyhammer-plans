# TASK_05 review

Decision: changes requested. The implementation covers much of the intended
record and codec surface, but the five findings below prevent acceptance.
Review baseline: `b213cdcfd`; reviewed the actual three-file implementation
diff, TASK_05, HANDOFF_05, TASK_06, the applicable root/HolyHammer AGENTS
instructions, and the requested Phase 4 plan sections. No production files,
branches, worktrees, commits, or task-completion records were changed.

## Findings

### R1 — P2: Exact witness identity omits the dependency source tag

Location: `src/holyhammer/hhLearnData.sml:718` (`source_witness` canonical
construction), and `:812` (witness deduplication).

`dependency_source` is serialized but omitted from the canonical string used
by `source_witness_compare`. Construct two otherwise identical witnesses
with complete empty evidence, one `KernelDependencies`, the other
`SuppliedPremises`. Both are permitted by the public constructors. They
compare equal, and an empty-premise observation containing both keeps only
one. Which evidence kind survives can depend on insertion order. This loses
metadata before encoding and violates exact witness/provenance union and
the requirement to distinguish original source evidence.

Include the dependency source discriminator in witness identity. Add a
regression that merges the two witnesses in both orders and verifies both
source kinds survive encoding/decoding with identical canonical output.

### R2 — P2: Active source proofs bypass premise revision compatibility

Location: `src/holyhammer/hhLearnData.sml:1122` (`active_part` source-proof
filter), contrasted with the observation filter immediately below it.

Source proofs are filtered solely by their document variant. Their resolved
premises are never checked against the activation scope. For example, a
local owner whose statement is `T` has only the bool/min scope, while its
complete proof may use a saved list-theory premise. Under a bool-only
activation the source proof remains in `merged_active`, and
`source_proof_projection` returns an observation with the incompatible list
premise. A directly stored copy of that same observation is filtered out.
If the evidence contains only the source proof, no row count changes and
`merged_history` is empty as well. Thus the two public representations of
the same proof disagree about revision applicability and retention.

Apply premise revision compatibility to source-proof activation/projection,
retaining excluded source evidence in history. Define the treatment of
incomplete witnesses explicitly so later resolution remains possible. Test
the local-owner/foreign-premise case with and without an explicitly stored
observation, and across incomplete-to-complete merging.

### R3 — P2: The pure structural decoder accepts noncanonical internal frames

Location: `src/holyhammer/hhLearnData.sml:35-111`, especially `:58-60` and
`:72-73`; historical identity reconstruction at `:1363`.

The newly added framing validators use `Int.fromString` without requiring
the complete input to be a canonical decimal. A sequence count encoded as
`2x` is read as 2; zero-padded frame lengths are also accepted. Structural
validation does not require assumption lists to be sorted and unique, and
bound-variable positions are accepted without checking binder depth.
These forms cannot be produced by the structural encoder. The final
`encode_evidence evidence = text` check does not fix this: historical
constructors preserve the supplied statement string verbatim. In particular,
a saved fact's canonical identity excludes its statement, so corrupting the
internal framing of its statement needs no change to its fact ID/index.

Validate canonical decimal spelling and exact framing (for example, check
parsed/reconstructed sequences byte-for-byte), sorted unique assumptions,
and structural bound-variable validity without consulting live Context/DB.
Add negative decoder fixtures that mutate saved statement strings while
preserving canonical outer JSON, including a correctly framed `2x` count,
leading-zero lengths, duplicate assumptions, and an out-of-scope bound
variable. These are distinct from rejecting trailing outer JSON whitespace.

### R4 — P2: Cross-set deduplication can erase inconsistent saved metadata

Location: `src/holyhammer/hhLearnData.sml:1088-1097` (`merge_sets`), especially
the document combine function at `:1092`; also `merge_observation` at `:851`.

`evidence_set` correctly validates saved-ID statement consistency before its
own deduplication, but `merge_sets` discards duplicate document records
before invoking that validation. Two separately valid sets can contain the
same saved fact identity and feature-document identity, with different
statements inside their document subjects. This is possible because saved
identity deliberately excludes statement metadata. The document merge
chooses the left record silently, so the eventual consistency check sees
only one statement and succeeds. Equal observations likewise retain only
the left document; right witnesses do not necessarily mention the owner.
Source-proof replacement has analogous metadata-loss boundaries.

Validate all fact occurrences from both inputs before any merge/deduplication
can drop them, or validate equivalent metadata at every combine boundary.
Add regressions merging individually valid conflicting document-only sets
and conflicting observation sets, and exercise source replacement directly.
The existing within-one-set consistency check is insufficient for the
base/delta API used by independent store/base consumers.

### R5 — P2: Fact records lose inventory order needed for canonical candidates

Location: `src/holyhammer/hhLearnData.sml:753-780` (fact fields), `:1009`
(sorting facts); `src/holyhammer/hhLearnData.sig:165-177` (fact contract).

Aliases preserve order inside an individual row, and raw dependencies have
their own order. Neither records the ordering of distinct inventory facts.
`evidence_set` sorts the fact list by exact fact ID and feature variant, so
two inputs with reversed source order become indistinguishable. This matters
for different saved names with equal statements: `hhLearn.create_thmdata_for`
at `hhLearn.sml:149-164` keeps the first statement occurrence from the
captured inventory. TASK_05 explicitly requires source order/canonical
resolver ordering while retaining those distinct saved identities. TASK_06
cannot recover the original representative from canonical sorted rows alone.

Persist sufficient source-order/canonical-representative metadata alongside
the exact fact rows (with defined merge precedence), expose it in the public
contract, and round-trip it. Test two same-statement saved facts whose source
order differs from lexical identity order; the later pure projection must
be able to reproduce the captured representative without live DB access.

## Acceptance and evidence

- Acceptance 1 is incomplete because of R1, R3, and R4. The decoder is pure,
  versions/counts/indexes are checked, and ordinary escaped/empty round trips
  are covered. Internal structural canonicality and cross-set identity
  consistency remain incomplete.
- Acceptance 2 is incomplete because of R1, R2, and R5. Broken/empty evidence,
  original counts, independent DB class/definition flags, per-witness
  eligibility, and the direct incomplete-to-complete source helper are
  represented. Source revision activation and inventory source ordering
  remain gaps.
- Acceptance 3 is incomplete because of R2, R4, and R5. Fact-level variant
  precedence is implemented independently of container packaging, but the
  full active/history contract and model-readiness contract need correction.

Existing tests in `selftest.sml:223-395` cover the straightforward round trip,
empty data, direct source completion, original counts, ordered aliases, and
one extractor-incompatibility merge. They do not cover the counterexamples
above. The handoff's claimed validation is supported by the retained focused
HolyHammer log, the standard-sequence log ending `Hol built successfully`,
and the empty successful h4pedant log. No redundant full build was run for
this read-only review. Findings above are from concrete constructor/control
flow analysis; additional runtime regression fixtures were not run by this
reviewer.

No inference, serialization, HolSmt, live theorem reconstruction, or training
implementation was added by this task. Those boundaries are respected.

## Follow-up review after FIXES_05

Decision: R1–R5 are resolved. Changes requested for R6 below; no remaining
correctness finding from the original review. This section supersedes the
original acceptance assessment while preserving the historical findings.

Reviewed the current actual three-file diff from `b213cdcfd`, FIXES_05, and
the updated HANDOFF_05. The scope and AGENTS requirements remain respected.

- R1: witness canonical identity now includes the dependency-source tag.
  The regression checks both insertion orders and retention through the
  codec, so the original empty-source collision is closed.
- R2: source activation checks every known resolved premise across all
  retained witnesses. It does not infer scopes from unresolved IDs. Excluded
  originals enter history, while compatible incomplete sources survive for
  later completion. The local-owner/foreign-premise source-only, explicit
  observation, and cross-merge cases are covered.
- R3: frame lengths/counts/indices require exact canonical decimal spelling;
  assumptions must be strictly ordered and unique; bound indices and binder
  types are checked. The negative codec fixtures use a single saved-statement
  occurrence in a document-only set. The successful valid-statement
  substitution control rules out rejection merely from conflicting repeated
  metadata or malformed outer JSON. No live Context/DB use was introduced.
- R4: the shared occurrence collector and canonical-ID map validate all
  base/delta inputs before activation and lossy combinations. Public source
  and observation constructors/combiners also check the relevant combined
  metadata. The original document/observation/source counterexamples are
  covered and rejected.
- R5: nonnegative inventory ordinals survive fact construction, exact-row
  delta precedence, and encoding/decoding. The public inventory comparator
  and per-theory rebasing contract provide the information the independent
  candidate projection needs. The round-trip test contains both opposite-
  lexical-order, equal-statement saved facts and checks their recovered order.

### R6 — P2: Document membership validation is quadratic on ordinary evidence

Location: `src/holyhammer/hhLearnData.sml:1083-1089`, the `document_ids` list
and `document_present` predicate inside `evidence_set`.

Each source proof and observation calls `List.exists` over the full canonical-
sorted document list. With N unique documents and one proof referencing each
document, validation performs N(N+1)/2 document identity comparisons. Adding
one explicit observation per proof repeats that work. Each comparison uses
the complete canonical document string. This is an ordinary shape of the
learning evidence, not malformed input. Decoding and the intermediate/final
constructors in `merge_evidence` all pass through this validation, so future
base/store consumers cannot avoid this cost through their public API.

Build one exact canonical-document set/map after document validation and use
indexed membership for all source/observation references. A `String.compare`
map keyed by `document_canonical` preserves the exact identity contract and
reduces membership validation to O((D + S + O) log D) string comparisons.
Keep the existing missing-document error and saved-metadata validation before
deduplication. Verify both accepted present references and rejected missing
references through `selftest.sml`; a timing-dependent regression is unnecessary.

This is a bounded correction to the current data constructor, required for a
usable independent base/store/model contract rather than a request to implement
later readiness benchmarking. No wall-clock slowdown is claimed: the finding
is established directly by the nested list traversal and its normal input shape.

Follow-up validation evidence: the retained fixes selftest log records `OK`
for all six new regression groups; the fixes standard-sequence log ends in
`Hol built successfully`; the fixes h4pedant log is empty. A fresh read-only
`git diff --check` also passed during this review. No production changes or
redundant build/test run were made by the reviewer.

The functional acceptance gaps identified in R1–R5 are closed. Final acceptance
remains pending R6's constructor correction and appropriate validation.

## Final review after R6 correction

Decision: approved for TASK_05 acceptance. All findings R1–R6 are resolved;
there are no outstanding review findings. This decision supersedes the
earlier change requests, which remain above as review history. Approval does
not mark the task complete or authorize/create a commit.

The final R6 change constructs one `Redblackset` using `String.compare` over
complete `document_canonical` strings and uses its membership operation for
both source-proof and direct-observation references. This preserves exact
document equality, including the feature result, without relying on digest
uniqueness. The shared saved-metadata validation still precedes document
deduplication and indexing. The existing missing-document error is preserved.

The two new negative tests reference a different feature document for the same
consistent saved fact/variant, with that document absent from the supplied
set. Separate tests exercise source-proof and direct-observation rejection;
they cannot succeed merely from a saved-metadata conflict. Existing populated
constructor and codec cases continue to exercise accepted references. No
regression was found in the R1–R5 fixes or their tests.

Acceptance 1 is satisfied by the full record codec, explicit validation, and
escaped/empty/malformed/identity regressions. Acceptance 2 is satisfied by
retained source evidence, independent classification/admission/eligibility
witnesses, inventory order, and complete-only source projections. Acceptance 3
is satisfied by exact per-fact/variant precedence, revision-aware activation,
witness union, retained incompatible history, and the public pure contracts.
The implementation remains within TASK_05; later model/base/store work has
not been imported.

Final evidence inspected: `/tmp/holyhammer-phase4-task05-r6-holmake.log`,
`/tmp/holyhammer-phase4-task05-r6-selftest.log` (including both missing-document
tests and the earlier review regressions reporting `OK`),
`/tmp/holyhammer-phase4-task05-r6-upto-parallel.log` (ending
`Hol built successfully`), and the empty successful R6 h4pedant/diff-check
logs. FIXES_05 and HANDOFF_05 agree with the actual code. No redundant build,
production edit, branch, worktree, commit, or tracker-completion change was
made during this final review.
