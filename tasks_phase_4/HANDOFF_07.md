# TASK_07 handoff

Status: complete; Astra approved all acceptance criteria with no outstanding
findings. Main commit: `b8121f96d`. See `REVIEW_07.md` and `FIXES_07.md`
for the resolved P1/P2 findings and verification evidence.

## API and architecture

- `hhLearn.model_change` and atomic `model_delta` cover exact candidate,
  declared-document, direct-observation, source-proof, and allowed-view
  insertion/retraction.  Source remove-plus-add is the explicit replacement
  path; addition alone retains TASK_05's unioned witnesses.
- `train_nb_from_identified_views` seeds generation zero with caller-owned
  source/schema/policy identity.  `apply_delta` publishes a fresh immutable
  generation and `nb_model_identity` returns no identity for compatibility
  rebuilds.  Legacy `train_nb` APIs and score constants are unchanged.
- The retained incremental state holds cached integer D features and df,
  document reference counts, exact O activation/effective contributions, and
  full-premise fact-to-O reverse membership.  Candidate changes touch only O
  in their reverse buckets; source/direct changes touch only changed O.
  D events update integer df from cached added/removed documents.  Derived IDF
  is regenerated only when D changes and otherwise reused.
- Delta canonical metadata is checked against the old retained occurrences
  before replacement can erase a conflicting saved-fact statement.  Final
  view construction makes reference removal plus D removal atomic.  Direct O
  and source-derived O remain distinct retained inputs.
- `validate_model` checks N/df, nonnegative T/S, S <= T, feature membership,
  declared referenced D, reference counts, O membership, and both directions
  of the reverse index.

## Acceptance coverage

The HolyHammer harness compares incremental generations to independent full
rebuilds for integer counts, df/IDF, every score part, full rankings and
cutoff rankings at every named incremental phase.  It covers
anonymous empty-feature D insertion/removal (N-only IDF invalidation), final D
disappearance, candidate prior insertion/removal, direct O insertion/removal,
audit-only witness replacement, incomplete/complete source replacement,
false-witness addition retaining a true witness, first/last activation,
full-premise invalidation on pure-candidate removal, a two-premise batch with
one retained contribution and reinsertion, and retained old generations.
Existing TASK_06 tests continue to pin legacy C/kNN order and NB V tie order.
Review fixes add document-only candidate rebinding, source/direct overlap
removal in both directions, pure-logic candidate metadata replacement, and a
true equal-score `SetAllowed` reorder with its cutoff inside the tie.

## Evidence

All commands ran sequentially; every build session reached its terminal exit
before another build started.

- Final focused `Holmake selftest.exe`: exit 0,
  `/tmp/holyhammer-phase4-task07-final4-focused-20260907.log`.
- Final isolated `selftest.exe`: exit 0,
  `/tmp/holyhammer-phase4-task07-final4-selftest-20260907.log`.
- Final production `bin/build -t --seq=tools/sequences/upto-parallel`: exit 0;
  log ends in `Hol built successfully.`,
  `/tmp/holyhammer-phase4-task07-final-upto-parallel-20260907.log`.
  The only later edit was test strengthening, covered by the final focused and
  isolated runs.
- `tools/h4pedant/h4pedant src/holyhammer`: exit 0,
  `/tmp/holyhammer-phase4-task07-final-h4pedant-20260907.log`.
- `git diff --check`: exit 0,
  `/tmp/holyhammer-phase4-task07-final-diff-check-20260907.log`.

No kernel, inference, serialization, store, session, or disk behavior changed.

Final post-review evidence supersedes the earlier command list:

- Focused build and isolated harness: exits 0; logs
  `/tmp/holyhammer-phase4-task07-fixes-final-focused-20260907.log` and
  `/tmp/holyhammer-phase4-task07-fixes-final-selftest-20260907.log`.
- Mandatory upto-parallel build: exit 0 and ends `Hol built successfully.`;
  `/tmp/holyhammer-phase4-task07-fixes-upto-parallel-20260907.log`.
- h4pedant and diff check: exits 0; logs
  `/tmp/holyhammer-phase4-task07-fixes-h4pedant-20260907.log` and
  `/tmp/holyhammer-phase4-task07-fixes-diff-check-20260907.log`.
