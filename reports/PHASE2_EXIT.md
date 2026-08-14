# Phase 2 exit-criteria audit

Date: 2026-08-14.  Source state: HOL commit
`f25871c404016d4368a0927ba0a868860fc82c70`.

Status: all seven criteria hold.  The full S30-v3 gate and bounded K replay
are complete, both numeric gates pass, the paired anchor derivation has zero
mismatches and zero prover spawns, the legacy diff is empty, and the final
build, hermetic selftests, live smoke, and style checks pass.

## 1. Per-slice format, encoding, and lambda selection

Status: met.

The frozen one-wave schedule contains the eight Phase 1 FOF anchors followed
by eight Phase 2 profiles.  The appended profiles cover TX0, TX0-minus, TH0,
TH1, native FOOL and native higher-order encodings, lifting, combinators, and
native lambdas, including the three documented parser-failure substitutions.
Slice construction validates every `(format, type_enc, lam_trans)` triple
against its prover.

The complete gate has 24,721 unique cells and exactly 16 recorded profiles in
every cell.  The corrected slice-contribution table in
`PHASE2_SCHEDULE.md` accounts for all 13,198 ATP proofs and all 11,155 kernel
reconstructions.  The bounded K replay selected `vartypeAbbrev2`, replayed
one complete 16-profile cell from producing slot 1, found all slices in the
exact private cache, included the new formats, and observed no prover spawn:

```text
TASK13_K_WITNESS=vartypeAbbrev2,1,1,0
```

The golden schedule, rotation, option-validation, distinct-problem-key, and
journal-v3 selftests provide the hermetic source-level evidence; TASK_11 P
provides the pinned live sample-scale format and parse-back evidence.

## 2. Full-corpus S30-v3 gate and anchor equivalence

Status: met.

The completed same-commit journal fold passes both numeric non-regression
thresholds:

| run | goals | proved | reconstructed | result |
|---|---:|---:|---:|---|
| S30-v2-fresh | 24,721 | 12,522 | 10,806 | baseline |
| S30-v3 | 24,721 | 13,198 | 11,155 | +676 / +349; pass |

```text
TASK13_GATE_COUNTS=24721,13198,11155,9696,4538,3485
TASK13_BASELINE_COUNTS=24721,12522,10806,9696,4163,3320
```

The gate journal has digest
`d2b145c9a16710611dcb61acdfc8e0635fd8acc46259e9ac2bddda7ca50c3318`
and is byte-identical to its durable copy.  Its accepted envelope records
528,616 wall seconds and 9,123,460.265773 accounted CPU seconds, including
all controlled-boundary recovery:

```text
TASK13_GATE_JOURNAL=24721,d2b145c9a16710611dcb61acdfc8e0635fd8acc46259e9ac2bddda7ca50c3318
TASK13_TIMING_SECONDS=528616,9123460.265773
```

The first mechanical layer compares all eight frozen profiles and normalized
full-time argv for every goal.  Its baseline and gate TSVs each have 197,768
rows, are byte-identical, and have SHA-256
`6973a9241be97aee6c3aa6cc39b0ed17232d2ecd16efe1c56e8947ad343bea24`:

```text
TASK13_ANCHOR_TSV=197768,6973a9241be97aee6c3aa6cc39b0ed17232d2ecd16efe1c56e8947ad343bea24
```

The cache monitor retained a useful but explicitly observational union.  It
contains 177,947 of the 196,149 historical baseline request keys; the other
18,202 may have been created and pruned between hourly snapshots, so absence
from this union is not treated as negative gate evidence:

```text
TASK13_ANCHOR_CACHE_OBSERVED=196149,390587,177947,18202,afd08c3739a80c86e28cae9f46426c3d03640fa138cc7f157ad82cc4457bf85f
```

The second acceptance layer is the full-corpus paired derivation.  In a
prover-free HOL worker it independently constructs the baseline and gate
anchor schedules, asserts identical selector maxima and selected-premise
lists, records a SHA-1 digest of every per-slice premise prefix, exports both
problems, builds the normalized prover argv, and compares the complete
`hhCache.key_of` requests.  All 197,768 pairs are equal, their per-theory
logs record zero prover spawns, and their 195,973 unique keys and complete
row file are pinned by this tuple:

```text
TASK13_ANCHOR_PAIRED=197768,195973,0,f912edbe9b1c98e3b932ccfeeac7ed0434d924fe9bcdef2d29605a7cc8e18a0e,fa3cf7cb3efdd8da8c27145ab8112e3a702b11d6ed82f2af0dbc562e89b93000
```

The fixed historical thresholds remain separate and have not been weakened:
historical S30-v2 is 12,531 proved / 10,797 reconstructed, and historical
B30 is 9,507 / 8,050.

## 3. Journal-v3 higher-order subset

Status: met.

The subset is defined only by the stored Boolean `ho = true`, not by theory
names.  Baseline and gate contain the same 9,696 goals, and the final audit
compares their sorted `(goal_id, ho)` mappings byte-for-byte.

| run | HO proved | HO reconstructed | result |
|---|---:|---:|---|
| S30-v2-fresh | 4,163 | 3,320 | baseline |
| S30-v3 | 4,538 | 3,485 | +375 / +165; strict pass |

Both required counts strictly improve.

## 4. Soundness and kernel reconstruction

Status: met.

The architectural boundary admits only reconstruction-verified suggestions;
ATP success alone never creates a HOL theorem.  Hermetic scheduler tests
check that failed reconstruction neither verifies nor stops the schedule.
The grammar-pollution regression test is named
`hhLamTrans does not pollute the term grammar`.

The live soundness matrix covers all eight active Phase 2 encodings and two
cardinality-dependent non-theorem fixtures.  The final pinned smoke records
all eight encodings and both fixtures, with no SZS theorem and no end-to-end
verified suggestion.  The refreshed hermetic build passes all scheduler and
grammar-pollution tests.

## 5. Used-axiom parse-back across formats

Status: met.

The export-linked hermetic corpus covers plain `thm.` identifiers,
monomorphic `thm<digits>.` copies, generated `lam.` definitions, `help.`
axioms, and declaration prefixes.  It checks unescaping, collapse of copied
theorems to original HOL names, removal of generated names, and
deduplication.  Eight versioned E, Vampire, and Zipperposition recordings
cover every active new-format profile and parser substitution.

The final pinned smoke passes all 13 goals.  It exercises SZS parsing, live
used-axiom parse-back, and Metis reconstruction for every active new-format
profile.  The refreshed hermetic selftest passes all eight versioned
recordings and all eight export-linked golden problems.

## 6. Legacy surfaces and deleted module

Status: met.

The path-restricted comparison uses the Phase 1-complete source state
`976e2845cd637a9e24d3e08265f8587666d0c271`.  It covers the implementations
and signatures of `hhTranslate`, `hhExportLib`, `hhExportFof`, all TF0/TF1/
TH0/TH1/S-expression dataset exporters, `mleCombinLib`, the `holyHammer`
signature, and the TacticToe implementation and signature.  At this stage it
is empty.  This includes restoration of the inert `(* combinTheory *)`
comment in `hhExportLib.sml` after the paired derivation.

`hhTptp.sml` and `hhTptp.sig` are absent.  A source-only exact-module search
returns no references while deliberately excluding the live
`hhTptpProblem` module.  The scheduler selftest independently checks byte
identity of a generated legacy FOF problem.

## 7. Build, hermetic tests, style, and reports

Status: met.

The required final commands passed on 2026-08-14:

```text
bin/build -t --seq=tools/sequences/upto-parallel
src/holyhammer/smoke.exe
tools/h4pedant/h4pedant -l src/holyhammer
```

The exact build ended with `Hol built successfully.` after refreshing and
running the hermetic HolyHammer selftest target.  The final-check record has
`build`, `smoke`, and `h4pedant` status `pass` and
`selftest_hermetic = true`.  It verifies eight soundness encodings, two
soundness fixtures, eight versioned parse-back recordings, eight golden
problems, and 15 named kernel/parse-back/schedule selftests.

The preparatory smoke exposed the scheduler test's documented early-stop
cache-fill case: one sibling slice had not yet stored its entry when the
first verified proof stopped the schedule.  Only that exact one-spawn,
one-miss diagnostic was accepted as setup; a separate invocation against
the same isolated cache then passed 13/13 goals and its own measured cache
repeat with zero spawns.  The final h4pedant log is empty.

`PHASE2_SCHEDULE.md` and this report are version-controlled.  The TASK_13
auditor independently folds the journals, reproduces every evidence tuple,
verifies all seven statuses, and checks that both reports and the user
documentation are fully staged.

## Overall result

Pass.  All seven Phase 2 exit criteria are supported by the current gate,
cache, anchor, source-diff, build, smoke, and style evidence.
