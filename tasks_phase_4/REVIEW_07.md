# TASK_07 review

Verdict: approved after rereview. No outstanding findings.

Reviewed the final actual hhLearn/selftest diff, TASK_05/06/07 contracts,
the specified plan sections, both AGENTS.md files, the latest parent-note
override, and FIXES_07/HANDOFF_07. No code changes or builds during review.

1. **P1 resolved — document-only candidate rebinding.** The affected
   candidate set now includes differences between old and final matched
   document feature sets. Valid D-only replacement retracts the old prior
   and adds the new one. The regression independently rebuilds the final
   view, checks counts, score parts and ranks, requires the old feature to
   disappear and the new prior to equal 1000, invokes validation, and checks
   the retained seed's counts/IDF. No defensive rejection was introduced.
2. **P2 resolved — incremental ranking and tie coverage.** The new full
   comparison helper adds full and cutoff ranking comparisons to N/df/IDF,
   T/S, and all score components. The previously incomplete source witness
   and candidate phases now have independent rebuild comparisons. New
   regressions exercise pure_logic replacement, direct/source overlap
   removal in both directions, and SetAllowed reversing V relative to C
   with a cutoff inside the existing equal-score fixture.

Acceptance evidence:

- **1 met:** deterministic insertion, retraction, candidate/document update,
  source activation/retraction, audit replacement and allowed-order cases
  agree with independent final-view rebuilds. Document disappearance,
  full-premise eligibility changes, two changed premises sharing one O,
  document-only rebinding, rankings and actual ties are covered.
- **2 met:** validation enforces nonnegative T/S, S<=T, referenced-document
  presence and feature membership, with document-frequency/reference and
  reverse-membership checks. Audit-only updates retain equivalent counts.
- **3 met:** updates use fresh arrays and immutable published vectors/maps;
  retained generations are checked. Anonymous empty-feature D changes N
  and regenerates IDF; score negatives use the selected generation's IDF.

The retained integer counts, cached D features/df and full-premise reverse
O buckets perform incremental work. D remains explicitly declared,
independent of reference lifetimes. Complete membership precedes pure-logic
projection; source additions union witnesses and explicit replacement
permits retraction. Direct and source inputs remain separate. Generation
increments internally and caller source/schema/policy metadata is retained.
Legacy selector formulas and candidate-only kNN contracts are preserved.
No store/session/kernel expansion, branch/worktree operation, speculative
guard, or inference/serialization change was introduced.

Validation evidence: inspected the post-fix isolated harness log, including
all new regression OK entries, and the mandatory build log ending in
`Hol built successfully.`. FIXES_07 records sequential successful focused,
isolated, upto-parallel and h4pedant commands at:

- `/tmp/holyhammer-phase4-task07-fixes-final-focused-20260907.log`
- `/tmp/holyhammer-phase4-task07-fixes-final-selftest-20260907.log`
- `/tmp/holyhammer-phase4-task07-fixes-upto-parallel-20260907.log`
- `/tmp/holyhammer-phase4-task07-fixes-h4pedant-20260907.log`

Rereview also ran `git diff --check` successfully. No additional runtime
verification was needed. Landing/completion metadata remains parent-owned.
