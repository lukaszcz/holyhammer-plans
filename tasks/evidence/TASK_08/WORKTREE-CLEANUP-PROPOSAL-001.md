# TASK08 worktree and runtime cleanup proposal

This began as a read-only proposal; the three worktrees were later removed as
recorded in the retrospective follow-up below. On 2026-11-05
the three worktrees below had zero entries in `git status --porcelain=v1
--untracked-files=all --ignored=matching`. Approximate disk observations were
212 MiB each; actual unique space released may be smaller.

| Worktree | HEAD | Preserving ref | TASK08 evidence files mentioning absolute path |
| --- | --- | --- | ---: |
| `task08-explicit-fix` | `2ba1cc9e685c7b467df62d8f7d7a3e69565b0850` | `task08-final-reviewed` | 15 |
| `task08-readiness-race-fix` | `86fb74c11c5c82e4e0ed7da168c812708e365985` | `task08-readiness-reviewed` | 3 |
| `task08-local-freshness` | `1c0bbc411616c756b0f624fe8506243cb6545e53` | `task08-local-freshness` | 5 |

The scoped mention counts came from `rg -l` over TASK08 evidence, and do not
prove absence of other consumers. All refs were verified at those commits.
The final `2ba` tree equals landed main `8617a50f02`, but `2ba` is not its
ancestor; retain its ref even if the worktree is later removed. Likewise the
`86fb` test-fix checkpoint is not an ancestor of `2ba`. Branches preserve Git
objects, not compiled runtime, arbitrary metadata, or immediate access through
the old absolute worktree paths in frozen authority and command receipts.
Those checks need reconstruction and renewed validation after removal.

Before removing any worktree, independently audit source/authority retention,
confirm no task consumes its exact path, recheck clean state and ref identity,
and assess generated/untracked/ignored material. The candidate `2ba` worktree
is a live final evidence authority input; do not remove during TASK09 without
coordinating its owner. No deletion follows automatically from clean status.

The accepted final `/tmp/task08-freshness-integration-run-004` scratch was
observed at about 803 MiB and is a potential TASK09 runtime input; retain it.
Failed run003 scratch was about 802 MiB and interrupted run001 scratch about
7 MiB. Run001 lacks an owner-cleanup receipt: no identified survivor was found
by the recorded scoped host checks, but unobserved/namespace-hidden processes
remain unexcluded. Do not remove that scratch or claim global cleanup based on
those checks. Preserve run003 failure, final evidence, any dynamically generated
`hh08FreshLoadTheory` files and task-owned mounts until a separate, reviewed
retention and mount/process audit permits removal.

## Source retention capture and independent audit

The [source manifest](worktree-retention-manifest-001/MANIFEST.json) records
417 final, 417 initial and 3 readiness-fixture source entries from two pinned
authorities and the pinned successful source-test receipt. It records SHA-256,
actual mode, realpath, symlink and Git blob/mode, and verifies the preserved
refs, clean state and index flags. The readiness receipt binds source bytes but
does not itself bind modes. Source-bound capture tests and the hash-checked
launch are retained in `worktree-retention-tests-001/` and
`worktree-retention-capture-launch-001/`; the manifest SHA-256 is
`e9404a22f48aa79230b0eb8d7811536e45dada7ee6f5842c99ef381f91337f6b`.
An independent reviewer verified all 837 entries, authority/receipt hashes,
refs and clean state with no mismatches. Before any removal, recheck no active
consumer and all source/ref/worktree identities; TASK09 has reported no current
consumer of these three source worktrees, but does need the final integration
upper. The manifest does not preserve runtime, arbitrary filesystem metadata,
or direct replay at the original paths. The source worktrees were removed afterward, as recorded below.


## Completed worktree removal

After independent retention review and a fresh no-consumer/clean-state check,
the three source worktrees were removed while their refs were preserved. The
[retrospective receipt](worktree-removal-followup-001/RECEIPT.json) verifies
those paths are absent and unlisted, their refs retain the commits in the table,
and the final integration upper remains present. This verification does not
preserve or validate runtime bytes, filesystem metadata or the former absolute
paths; any path-based replay needs reconstruction and renewed validation.
The receipt was recorded after removal. No scratch/runtime deletion is claimed.
