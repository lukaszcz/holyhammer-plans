# TASK_10 review fixes

Complete: Astra rereview approved R1–R3; main commit `7f5ee6b99`.

All three findings in `REVIEW_10.md` were accepted and fixed.

## R1: exact saved dependency identity

`hhLearnBase` now uses one exact saved-ID comparison requiring both
`fact_id_equal` and `fact_id_consistent`. The base artifact validator and saved
delta kernel-resolution validator both use it, so a same-name/revision premise
with a different statement cannot enter the merge or abort a valid base.

Regressions:

- `hhLearnBase rejects inconsistent resolved delta identities` verifies a bad
  delta witness is removed while the valid base remains a hit.
- `hhLearnBase inconsistent resolved base identity forces fallback` verifies a
  tampered, complete, manifest-bound artifact is rejected and re-extracted.

## R2: saved-premise admission

Saved supplied and direct premises now resolve through the captured exact-ID
row index and must pass `Theory.uptodate_thm_in` in the captured load context.
The change leaves local and anonymous documents, owners outside candidate C,
and individually valid alternative witnesses intact.

Regression `hhLearnBase rejects stale saved supplied and direct premises`
deletes a temporary type after capturing a theorem over it, then verifies that
the stale supplied witness and direct observation are rejected while the
identity-specific valid anonymous document and observation remain.

## R3: read-only installation tree

The relocated fixture test recursively marks files mode 0400 and directories
mode 0500, verifies every entry denies write access, and performs a valid hit,
a missing-artifact fallback, and the available stale-witness fallback within
that protected tree. It compares manifest and artifact bytes, confirms the
original path is absent, and restores permissions only for cleanup.

Regression: `hhLearnBase relocated read-only load and missing fallback work`.

## Validation

- `bin/build -t --seq=tools/sequences/upto-parallel`: status 0,
  `/tmp/task10-fixes-final-broad.log`.
- Actual isolated HolyHammer selftest: status 0, 419s,
  `/tmp/task10-fixes-final-holyhammer-selftest.log`.
- `tools/h4pedant/h4pedant`: status 0,
  `/tmp/task10-fixes-final-pedant.log`.
- `git diff --check`: status 0,
  `/tmp/task10-fixes-final-diff-check.log`.

The earlier broad diagnostic is preserved at
`/tmp/task10-fixes-r1-assertion-failure.log`; production rejected the bad
witness, but the original assertion also matched the valid base premise because
it checked canonical equality without distinguishing statement consistency.
