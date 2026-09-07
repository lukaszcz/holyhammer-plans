# TASK_06 handoff

Status: complete. Astra approved all acceptance criteria with R1–R7
resolved. Main commit: `7621ec169`. See REVIEW_06.md and FIXES_06.md.

## Interfaces and design

- `hhLearn.training_views` is the pure C/D/O/V boundary. Explicit C order is
  authoritative. `training_views_of_evidence` sorts raw inventory by
  ordinal/exact ID, skips unnamed rows for C before statement deduplication,
  chooses the first resolvable representative, and prepends accepted rows to
  reproduce legacy order. D/O/source evidence remains complete.
- Candidate and allowed bindings validate independently. Allowed ranking
  intersects by full `fact_id`, scores through C's name, and returns V's name.
  Saved aliases and differing local names work; unknown V stays retained and
  unranked. Query preparation and scoring remain shared with ordinary NB.
- `hhLearnData.source_proof_compare` exposes the existing canonical source
  key. Explicit construction merges equal sources with `replace_source_proof`
  before observation projection. Exact and incomplete-to-complete retries
  retain witnesses; contradictory complete resolutions raise TASK_05's error.
- Every raw source and projected/direct observation must reference canonical
  D, including incomplete/excluded sources. Raw metadata is checked before
  document or observation merging.
- N/df/T/S formulas, candidate-only kNN IDF, sixth-power weighting, human
  dependency order, MeSh, and compatibility constructors remain unchanged.

## Regression evidence

The harness pins explicit/evidence candidate rows and zero-similarity kNN
ties. Its zero-observation reverse fixture supplies the same reversed C/V pool
to generalized and legacy NB, proves the two generalized score totals are
equal with both T values at 1000, pins the expected full and top-one reverse
tie order against legacy, and checks the reversed human
dependency rows including each raw dependency list. Complete static legacy
N/df/IDF/T/S and score parts are compared for every candidate/feature.
Feature-distinct conjunction/implication goals assert shared and private
uncached features, reverse legacy rows, rankings, and a held-out feature. It
also covers a pure historical
same-name/same-statement pair under two valid bool revisions, independently
valid ambiguous names with the intended error, saved alias/local C-to-V names,
unknown V, competing documents, raw metadata conflicts, source retries and
contradictions, retained witness counts, missing incomplete-source documents,
unnamed predecessors, and direct/source witness merging once.

## Validation

Commands ran sequentially. Production was unchanged after the mandatory pass;
the subsequent R6 strengthening was test-only and received the required
focused rerun.

- Final production focused build: actual exit 0; log
  `/tmp/holyhammer-phase4-task06-fixes-focused-20260907.log`.
- Final production isolated harness: actual exit 0; log
  `/tmp/holyhammer-phase4-task06-fixes-selftest-20260907.log`.
- Mandatory `bin/build -t --seq=tools/sequences/upto-parallel`: actual exit 0.
  Its log ends with `Hol built successfully.` and no later fatal message:
  `/tmp/holyhammer-phase4-task06-fixes-upto-parallel-20260907.log`.
- Final tie-regression focused build: actual exit 0; log
  `/tmp/holyhammer-phase4-task06-ties-focused-20260907.log`.
- Final tie-regression isolated harness: actual exit 0; log
  `/tmp/holyhammer-phase4-task06-ties-selftest-20260907.log`.
- `tools/h4pedant/h4pedant src/holyhammer`: actual exit 0; log
  `/tmp/holyhammer-phase4-task06-ties-h4pedant-20260907.log`.
- `git diff --check`: actual exit 0; log
  `/tmp/holyhammer-phase4-task06-ties-diff-check-20260907.log`.

The previous mandatory log is rejected as evidence: it printed an earlier
success line but ended in a fatal link error. Overlap was suspected, not
established. No build-system change was made; the isolated sequential rerun
passed.
