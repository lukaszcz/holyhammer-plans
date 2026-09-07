# TASK_07 review fixes

Status: P1 and P2 resolved; Astra rereview approved.

## P1 — document-only candidate rebinding

`apply_delta` now compares each candidate's old and final matched-document
integer feature set.  A changed binding joins explicit candidate events in
the affected-candidate set, so the old prior is retracted and the new prior
added even when the delta contains only RemoveDocument/AddDocument.

The regression replaces the sole document of one candidate from `[x]` to
`[y]` without a candidate event.  Incremental and independent rebuild agree
on all counts, df/IDF, score parts, full/cutoff rankings; T remains 1000,
S(x) disappears, S(y)=1000, scoring/validation succeeds, and the retained
seed generation keeps its recorded S(x) and IDF(x).

## P2 — complete rebuild/ranking coverage

The shared comparison helper now checks N, every supplied df/IDF and T/S,
all score components, the full ranking, and a cutoff ranking.  Each named
phase compares against a separately constructed final `training_views`
rebuild: direct insertion/removal, first/last source eligibility, false
witness union, candidate insertion/removal, two-premise removal/reinsertion,
N-only anonymous D invalidation, audit-only replacement, pure-logic metadata
replacement, and source/direct overlap removal in both directions.

An equal-score zero-query fixture applies `SetAllowed [a,b]` to a C order of
`[b,a]`; incremental and rebuild agree, and the cutoff inside the tie returns
`[a]`, pinning V order rather than C order.

## Validation

Commands ran sequentially and reached terminal status before the next build.

- `Holmake selftest.exe`: exit 0,
  `/tmp/holyhammer-phase4-task07-fixes-final-focused-20260907.log`.
- Isolated `selftest.exe`: exit 0,
  `/tmp/holyhammer-phase4-task07-fixes-final-selftest-20260907.log`.
- `bin/build -t --seq=tools/sequences/upto-parallel`: exit 0 and final line
  `Hol built successfully.`,
  `/tmp/holyhammer-phase4-task07-fixes-upto-parallel-20260907.log`.
- `tools/h4pedant/h4pedant src/holyhammer`: exit 0,
  `/tmp/holyhammer-phase4-task07-fixes-h4pedant-20260907.log`.
- `git diff --check`: exit 0,
  `/tmp/holyhammer-phase4-task07-fixes-diff-check-20260907.log`.
