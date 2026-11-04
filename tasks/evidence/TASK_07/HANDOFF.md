# TASK07 evidence handoff (2026-11-04)

TASK07 landed as `96c5db29c6d287f873a4136ed034d4eb013904f2`. Its `src`
tree is identical to the tested candidate
`75fb0df9c0ae4e1d3131d61b1e0ceaf43ef2a1b9`, a whitespace-only follow-up to
`8b230cee037c36086d9a377fdf60aff015df72bc` which corrects feature and ancestor
cache validation. It supersedes the earlier d68 source for final qualification.

The independently audited [75fb integration run](cache-exact-integration-run-002/COMPLETED.json)
executed `bin/build -t --seq=tools/sequences/upto-parallel` under the frozen
[authority](cache-exact-integration-freeze-003/AUTHORITY.json), completed with
exit zero and a clean owner, and checked post-build overlay source bytes/modes
and the static loader graph. Its machine-learning selftest SHA256 is
`d2316dcfdeb03fa683137ce90a6553d4b5149ba5cef4825d14dc5653b29d419f`;
its HolyHammer selftest SHA256 is
`1f80c5a6ebf000dc0262085bc4a1a9a23b6f97644bc6ea3e81fb6e714f02168b`.
Both affected ML cache tests and the HolyHammer poisoned-cache parity test
ran. Vampire and Zipperposition were absent, hhEval integration was not
enabled, the expensive integration set was disabled, and help docs were
skipped. These are not passing coverage for those optional paths. Static
graphs do not establish every dynamic read, and the 8 GiB limit was per
process rather than aggregate. The earlier d68 selftest/integration results
remain evidence only for their recorded sources; the earlier 8b integration
attempt failed h4pedant and is retained in `cache-exact-integration-run-001/`.

The pre-cache-fix [current population handoff](current-population-qualification-001/HANDOFF.md)
records frozen 279-theory/eight-goal inputs, actual natural populations,
source/loader limitations, retained failures and the clean full current-context
reference/direct comparison. A separately retained
[reference compatibility assessment](reference-compatibility-assessment-001.md)
explains source differences, the 264 fixed-witness comparison, changed live
dependency sequences, source-derived identical-input synthetic model, and
open scope. Do not assert old-develop/current dependency equality: matching
sequents can carry different runtime-local dependency tags and resolve through
different DB inventories. The [independent representativeness review](current-representativeness-review-001/REVIEW.md)
accepts this dataset for the declared serialized kNN workload, with its 74
test-path scripts and six non-equivalent replacements disclosed. It does not
establish a universal distribution, historical parity or performance pass.
The corrected-source [full current-profile comparison](cache-fix-full-profile-comparison-001.json)
now passes for the serialized current context. The separately built reference
arm uses the pinned original TASK03 `mlThmData`, `mlNearestNeighbor` and
`Reference` sources with the corrected current `mlFeature`; the candidate arm
uses 75fb. Both clean owned runs used the frozen 279-theory/eight-goal profile.
All 64 goal/count observations, full ordered audits and goal identities match;
reference, candidate natural and direct audits share SHA256
`3aa15732a211f4a0882c4012209de2d930aa9caab662ac90ffa3d8650223a92c`.
The exact test-only weight/score sidecars also match: 114,710 weights and
221,376 scores, SHA256
`c13a31115f33709369f8d78b43fef6544c859712325f6e20fb7fb23ef7bd1a12`.
The [reference owner](cache-fix-profile-owner-reference-002/COMPLETED.json),
[candidate owner](cache-fix-profile-owner-candidate-002/COMPLETED.json),
and [comparator receipt](cache-fix-full-profile-comparison-launch-001/RESULT.json)
bind the actual results. These are untimed current-context observations, not
cross-version dependency equality or performance evidence. The first full
reference attempt failed at the bool preload boundary; its retained failure
and the corrected one-bool [preflight](cache-fix-loader-diag-provider-002/COMPLETED.json)
explain the accounted-for preload. The [real guard diagnostic](cache-fix-loader-diag-guard-001/COMPLETED.json)
checks the full protected set and each single missing module.

The documented standalone `task07_direct_test` nonancestor workflow also
[passed on 75fb](nonancestor-75fb-run-001/COMPLETED.json), with a clean owner,
all three capture/ranking/mutation markers, before/after loader checks and
post-run candidate-source verification; independent receipt review accepted its
standalone/static-graph scope.
The 75fb integration selftest exercises public exact-premise export and a
kernel-checked public proof. A separate [instrumented public boundary run](public-final-run-001/COMPLETED.json)
then exercised the real public route with all 18 selected process-local boundary
counters at zero, followed by a positive delta at each site in the same task21 process. Its owner
finished cleanly, the source/loader receipts are retained, and the test-only
recovery/session derivative is not production behavior. Independent receipt review accepted this scoped result. The derived and
instrumented source bytes are [retained](public-final-retained-sources-001/MANIFEST.json).
TASK08/TASK09 freshness and performance remain separate. Both current-profile arm logs retain `ThmSetData.onload.grammar`
failures for `lim` and `sigma_algebra` and compiler warnings, also described
in the population handoff.

The develop/current natural populations, differing bindings, failed cross
replay, qualified loader and observed 27-name tag/DB traces must remain
available for review. Thread-pinned develop proof contexts are not equivalent
to current global contexts in general. The DB/context comparison assumes a
stable, serialized, unpinned context; stale fixture results showed an alias can
remain fetchable and dependency-resolvable after its original theorem becomes
stale. Neither this result nor the resolver's selected-dependency freshness
check proves blanket stale-predictor rejection. No cross-version, historical
recovery, timing or performance pass is claimed.

## Retention and cleanup

Retain task evidence, reviewed source/commit identities, original failure and
owner receipts, logs, frozen inputs and the live overlay/runtime trees while
any remaining review, qualification or downstream work may consume them.
Before deleting any task-owned worktree or `/tmp` overlay, perform a fresh
consumer/process check, inspect untracked and ignored files for unique data,
record precise paths, sizes, hashes and retained branches/commits, and obtain
independent retention review. Generated runtime bytes may be reproducible only
by rebuilding and cannot be directly rehashed after deletion; record that loss
explicitly. Do not assume the TASK05 lower is disposable while later tasks may
need it. A read-only `du -sh` snapshot on 2026-11-04 showed approximately
3.4 MiB develop profile overlay, 105 MiB candidate profile overlay, 663 MiB
d68 integration overlay, 213 MiB comparison worktree and 1.2 GiB TASK05 lower;
these are disk usage observations, not authorization to remove any path.

A later read-only `du -sh` on 2026-11-04 measured approximately 212 MiB each
for `task07-cache-exact-worktree`, `task07-current-direct-worktree` and
`task07-feature-witness`, 213 MiB for `task07-population-comparison`, and
803 MiB, 2.2 MiB and 641 MiB respectively for `/tmp/task07-cache-exact-integration-run-002`,
`/tmp/task07-nonancestor-75fb-run-001` and `/tmp/task07-public-final-run-001`.
The `/tmp` figures are partial because overlay `work/work` directories denied
read access. These were historical estimates, not a statement that every path still exists.
The unmounted `/tmp/task07-public-final-run-001` scratch tree has since been
removed after retaining its [instrumented and derived source bytes](public-final-retained-sources-001/MANIFEST.json)
and run receipts. The [cleanup record](public-final-cleanup-001/RECEIPT.json)
was created after removal. Its raw generated executables and other discarded scratch
bytes are no longer available for direct rehash or replay; rebuilding would be
required and would not recreate the original bytes by assertion. Other cleanup
remains proposed. After final review and downstream consumer checks, prioritize
disposable upper/work trees
only after retaining unique logs, manifests, loader identities and source
reconstruction constraints; preserve branches and any untracked unique data.
