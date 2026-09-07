# TASK_06 review

Current final decision (2026-09-07): **APPROVED — all TASK_06 acceptance
criteria met; R1–R7 and the residual R1/R6 items are resolved.** Earlier
findings and intermediate decisions below are retained as review history.

Initial decision: **changes required; not approved**.

Reviewed the actual uncommitted implementation against main baseline
`108b69319`, TASK_06, HANDOFF_06, TASK_05 records/merge contracts, TASK_07
interfaces, PLAN_phase_4 §§1–4, 6.1–6.2, 12.1, and both applicable AGENTS.md
files. Parent checklist/notes were guidance, not evidence of completion.
No production files were edited and no branches, commits, or subagents
were created during this review.

## Findings

### R1 — P2: Preserve legacy reverse candidate order and tied kNN results

Location: `src/holyhammer/hhLearn.sml:462`, `:554–567`, `:588–601`.

Both constructors ultimately sort candidates in ascending captured ordinal.
Legacy `create_thmdata_for` (`hhLearn.sml:151–165`) and
`mlThmData.add_thmfea` prepend each accepted inventory row: they choose the
first duplicate representative but return accepted rows in reverse order.
The new candidate-only kNN input therefore changes its ordering. This is
observable even though weights and kNN formulas are unchanged: with two
candidates a then b and a zero-similarity query, new `thmknn ... 1 []`
returns a, while the legacy reversed rows return b. The focused repro below
confirms this. Explicit C input also cannot preserve already projected
legacy order because the constructor sorts it again.

Fix the projection contract: choose representatives in forward captured
order, then produce the legacy reverse accepted order. Preserve explicit
already-projected C ordering or document and enforce an equivalent ordering
that actually matches legacy rows. Add an uncached static fixture comparing
exact candidate rows, human-dependency row order, NB ties with the same
pool, and kNN ties against the legacy reference. Reversing the list only
inside the convenience constructor is insufficient if `training_views`
subsequently sorts it ascending again.

### R2 — P2: Do not silently discard a shared C/V identity with another name

Location: `src/holyhammer/hhLearn.sml:419–428`, `:621–626`.

Candidate validation accepts a saved fact's recorded alias, and local facts
accept explicit resolver names. Allowed validation accepts the primary
saved name (or any nonempty local name). However, `allowed_known` requires
both the exact fact ID and identical resolver strings, silently dropping
an entry when the IDs match but names differ. A candidate bound to its
recorded `boolTheory.alias_binding` and V bound to the same saved ID's
`boolTheory.nb_view_a` both pass validation, yet `nb_rank_allowed ... n=10`
returns no candidate. Local facts have the same inconsistency.

Choose an explicit contract and enforce it. The narrow fix is to reject
inconsistent C/V bindings for a shared exact ID during construction, with
an explanatory error; alternatively score via C's exact index and return
V's captured resolver binding. Do not silently turn an exact intersection
member into an unknown fact. Cover saved aliases and local resolver names,
as well as the genuinely unknown V case that must remain accepted.

### R3 — P2: Enforce source-proof consistency before projecting observations

Location: `src/holyhammer/hhLearn.sml:533–536`, `:547–549`.

The public explicit constructor independently projects every supplied
source proof. It does not reject duplicate source identities or apply
TASK_05's source replacement/merge contract. Two kernel source proofs with
the same owner, document, provenance, original raw dependency ID/count but
different complete resolutions are accepted and become two observations.
The same pair correctly raises `complete proof changed premises` when
passed to `hhLearnData.replace_source_proof`. Thus the new public boundary
can turn contradictory captures of one source into distinct training
proofs, bypassing the canonical data contract. The evidence convenience
path avoids this because `evidence_set` already rejects duplicate source
keys; the explicit path must also be sound.

Reject duplicate source identities consistently with `evidence_set`, or
canonicalize them through the shared TASK_05 replacement contract before
projection. If merging, preserve all original incomplete/excluded witness
information and reject contradictory complete premise sets. Reuse or
expose the exact shared source-key operation rather than inventing a
second key. Add tests for contradictory complete captures, exact retries,
and incomplete-to-complete replacement, checking observation counts and
retained witness information.

### R4 — P2: Validate documents of retained incomplete source proofs

Location: `src/holyhammer/hhLearn.sml:537–544`.

Document presence is checked only on projected observations. An incomplete
source proof projects to NONE and escapes this check. Consequently
`training_views {candidates=[], documents=[], source_proofs=[broken],
observations=[], allowed=[]}` succeeds even though `broken` references a
feature document absent from D. TASK_05's `evidence_set` rejects exactly
this missing reference. The retained training view is therefore not a
complete canonical input for later rebuilding/retraction, and its D omits
a source document without any diagnostic.

Check every raw source proof's document against the same exact D set,
including incomplete and excluded sources. Add a regression that uses no
candidate and no complete observation, so neither unrelated presence check
can mask the missing-source-document condition.

### R5 — P2: An unnamed local row must not suppress a later named candidate

Location: `src/holyhammer/hhLearn.sml:556–567`.

The convenience projection marks a statement as selected before checking
whether `fact_name` supplies a resolver. An earlier local `fact_record`
with aliases=[] and a later saved fact of the same statement are both
valid evidence records. `select` keeps only the local row; `mapPartial`
then drops it, leaving C empty even when V contains the named saved fact.
The focused repro returns candidate count 0. A document/evidence-only row
has thereby prevented a resolvable theorem from receiving its candidate
row and prior.

Resolve candidate names before admitting a row into the seen-statement
set, or explicitly reject unnamed fact rows at the convenience boundary.
Prefer skipping them for C while retaining D/O/source evidence, so the
first resolvable representative survives. Add a regression with an
unnamed earlier local row and a later named saved row; assert the actual
selected ID/name and prior, not only a general alias count.

### R6 — P2: Strengthen meaningful public-boundary regression coverage

Location: `src/holyhammer/selftest.sml:5189–5499`, particularly
`:5346–5357` and the static/captured comparisons.

Several claimed checks do not exercise the advertised boundary:

- `ambiguous_name` gives b the primary name of a without recording it as
  b's alias. It fails `valid_candidate_name` before reaching duplicate-name
  validation. Give both candidates independently valid bindings with the
  same name, then assert the intended error.
- `stale_allowed` reuses the same revision/name with inconsistent statement
  metadata. It tests metadata rejection, not full-ID intersection across
  distinct revisions sharing the same resolver name. Add a valid pair of
  different revision IDs and verify V survives while the old learned row
  is not ranked by name alone.
- The actual captured/uncached comparison does not compare N, every T,
  every IDF value, and score parts for every candidate. The separate
  synthetic comparison checks only selected frequencies and uses the new
  ascending row convention. Add a complete static reference comparison
  with shared and private features, a genuinely held-out feature, and
  ties, using the actual legacy projected row order (R1).
- There is no targeted regression for two competing documents sharing one
  exact candidate variant, raw conflicting saved metadata hidden behind
  equal document/observation identities, or duplicate direct/source
  observations merging distinct eligibility witnesses once. These are
  important new public-constructor branches, unlike the existing TASK_05
  tests which cannot establish that TASK_06 invokes its own checks.

Add these tests alongside the focused regressions requested in R1–R5.
Keep negative fixtures otherwise valid and check the intended error, so
an unrelated earlier rejection cannot make them green. No incremental
TASK_07 operations are requested here.

### R7 — P2: Mandatory build evidence is not a clean passing run

Location: `HANDOFF_06.md` validation section and
`/tmp/holyhammer-phase4-task06-upto-parallel.log:734–737`.

The log contains `Hol built successfully.` at line 734, but ends at line
737 with:

```
*** FATAL: Unable to link old file ".../src/holyhammer/hhExportTf1.sig"
  to new file ".../sigobj/hhExportTf1.sig": File exists
```

The handoff's unqualified exit-0 claim cannot establish that the required
check passed. Parent independently confirmed the contradictory log and
suspects overlapping invocations; that cause is not established by this
review. After fixes, run one mandatory build at a time, await every process
session, use a fresh unique log, and record its actual exit status. Re-run
the affected HolyHammer harness and whitespace checks after final source
changes. No build-system patch is justified without an isolated failure.

## Reproduction and verification

A standalone temporary `selftest.sml` using the implementation's fixture
constructors was compiled through Holmake, not piped into `bin/hol`:

```
bin/Holmake -C /tmp/holyhammer-task06-review selftest.exe
(cd /tmp/holyhammer-task06-review && ./selftest.exe > repro.log)
```

Both completed with exit 0. Source and output remain under
`/tmp/holyhammer-task06-review/`. The output is:

```
unnamed predecessor candidate count: 0
new tied kNN: boolTheory.nb_view_a
legacy reversed tied kNN: boolTheory.nb_view_b
missing source document accepted: true
TASK05 rejects same conflict: true
contradictory same source accepted: true
same exact ID different valid name rank length: 0
candidate order: boolTheory.nb_view_a,boolTheory.nb_view_b
```

The implementation's existing HolyHammer selftest log ends in passing
checks. Its focused-build, pedant, and diff-check logs are empty, consistent
with success but not independent exit-status evidence. The mandatory build
was not repeated during review because the identified issues require a
subsequent source-fix validation cycle. Repository production diff remains
unchanged by review.

## Acceptance assessment

The central N/df/T/S implementation uses unique D, exact observation IDs,
unit contributions, one candidate prior, complete-premise membership
before pure-logic filtering, and any eligible witness. Definitions retain
priors; anonymous documents stay out of C/kNN; eligible proofs owned by
unselected saved aliases remain available. Exact C-to-document association
is indexed and metadata checks inspect raw occurrences before lossy
merging. Legacy scoring/MeSh formulas and constructors remain intact. The
new model retains immutable canonical source information and introduces
no live DB, Context restore, disk, or worker dependency in its pure path.
These are substantial completed parts of TASK_06.

Acceptance 1 is not met because actual legacy candidate/tie behavior is
changed and its full static reference checks are incomplete. Acceptance 2
is substantially implemented for well-formed inputs, but constructor
consistency gaps and the unnamed-candidate loss must be fixed. Acceptance 3
has useful coverage, but the above boundary regressions and clean mandatory
validation are still required. All findings are current TASK_06 scope;
none should be deferred to TASK_07.

## Follow-up review after R1–R7 fixes — 2026-09-07

Final decision for this revision: **changes required only for the remaining
R1/R6 regression coverage and associated handoff claims below**. No remaining
production correctness defect was found in the reviewed diff.

Re-read the actual complete diff against `108b69319`, FIXES_06, HANDOFF_06,
and the final selftests. The following original findings are resolved:

- R1 production: explicit C preserves caller order; convenience projection
  selects forward and prepends accepted rows. The regression asserts exact
  reverse candidate names and the previously failing kNN tie result.
- R2: exact ID lookup now retains `(C scoring name, V return name)` pairs.
  Saved aliases/local bindings and independent unknown V are exercised.
  Query preparation remains outside the candidate loop.
- R3: equal source keys use the existing public `source_proof_compare` and
  `replace_source_proof` before projection. Exact retries, retained incomplete
  witnesses, completion, and contradictory complete resolutions are covered.
- R4: source documents are checked even when their proofs are incomplete.
  Its negative fixture has no unrelated candidate/observation failure.
- R5: unnamed rows no longer enter C's statement seen-set; the regression
  verifies the later saved name and its prior while retaining documents.
- R6 otherwise: ambiguous-name fixtures now reach the intended diagnostic;
  saved same-name/same-statement distinct revisions are constructed through
  validated historical decoding and do not intersect. Captured conjunction
  and implication goals assert shared/private features and compare complete
  N/df/IDF/T/S and every candidate's score parts. Competing documents, raw
  metadata conflicts, and ineligible-direct/eligible-source merging are
  covered. The direct-only and merged controls distinguish activation from
  accidental unconditional contribution.
- R7: the fresh mandatory build log
  `/tmp/holyhammer-phase4-task06-fixes-upto-parallel-20260907.log` ends cleanly
  with `Hol built successfully.` and contains no fatal error. The final
  focused selftest log contains passing new boundary tests and ends cleanly.
  HANDOFF records actual exit statuses and explicitly rejects the old log.
  This review's `git diff --check` also passed. No redundant build was run.

### Remaining R1/R6 — P2: Commit the claimed NB tie and reverse human-order tests

`selftest.sml:5485–5493` creates an explicit reverse view with no observations,
which is suitable for a genuine NB tie. However, it only queries kNN.
`selftest.sml:5777–5780` asserts its candidate names and kNN result; there is
no NB ranking/tie assertion for this view. The captured and synthetic NB
comparisons both train a once and b zero times, so T(a)=1001 and T(b)=1000;
they do not establish equal-score ordering. Searching the TASK06 section
finds no other NB tie fixture.

Likewise the sole human-dependency-order assertion (`:5759–5769`) still uses
the original forward explicit C list. It does not check the reverse view or
the convenience projection. FIXES_06 says tests pin “human order, NB ties,”
and HANDOFF claims rankings/ties for the reference fixture; that evidence
is not present as claimed.

Add a small assertion using the existing no-observation reverse view and
an equal-prior legacy model: assert equal score totals, then compare
`nb_rank_allowed`/`nb_rank` with the same reverse V/pool for an empty query
and n=1 (and preferably the full tied list). The view currently has allowed=[];
supply its reversed exact allowed entries for the NB check. Also assert
`training_human_dependency_order` for the reverse convenience view, including
the captured per-row dependency lists, not just its length. Re-run the
focused harness and whitespace checks, and align HANDOFF/FIXES with what
is actually asserted. No production change or mandatory full-build rerun is
needed for these test-only additions.

Acceptance assessment: core behavior for all three TASK06 criteria now
passes source review and the reported focused validation. Approval remains
pending the specifically requested deterministic regression evidence above;
this is not a request for TASK07 implementation or broader testing.


## Final residual review — 2026-09-07

**Approved.** Reviewed the final test-only changes and updated HANDOFF_06 /
FIXES_06. The residual R1/R6 request is resolved:

- The reverse explicit fixture now supplies matching reversed C and V.
  Both candidate totals are asserted to be 1000, and the zero-query score
  totals are asserted equal, establishing a genuine tie.
- Full and top-one `nb_rank_allowed` outputs are checked against both the
  explicit expected reverse ordering and legacy `nb_rank` with the same
  reversed pool.
- `training_human_dependency_order explicit_reverse` is compared with the
  exact reversed names and captured raw dependency lists.
- The existing kNN tie assertion remains. The independent convenience
  projection row-order regression also remains in place.

The final isolated harness log
`/tmp/holyhammer-phase4-task06-ties-selftest-20260907.log` contains the new
passing `explicit C preserves projected order and tied rankings` assertion
and ends cleanly. HANDOFF records actual exit 0 for the corresponding
focused build, isolated harness, pedant, and diff checks. This review also
ran `git diff --check` successfully. Production code did not change in this
last test-only step; the previously reviewed clean mandatory build remains
applicable, so no redundant full build was performed.

Final acceptance assessment: TASK_06 criteria 1, 2, and 3 are met. Static
uncached compatibility, exact candidate/document/observation separation,
eligibility and evidence retention, alias/resolver behavior, deterministic
ordering/ties, and mandatory validation have adequate implementation and
regression evidence. All original findings are closed. No remaining
correctness, completeness, maintainability, or applicable-instruction issue
was found that blocks landing this task. No TASK_07 work was required or
absorbed into this review.
