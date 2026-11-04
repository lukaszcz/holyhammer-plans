# TASK07 worktree cleanup audit, 2026-11-04

Read-only audit after landed main `96c5db29c6d287f873a4136ed034d4eb013904f2`.
The feature-witness worktree was subsequently removed; its branch remains.
At audit time all four worktrees below returned empty output from
`git status --porcelain=v1 --untracked-files=all --ignored=matching`. Branches
are not ancestors of the landed commit; they preserve original test/tool
provenance and must remain even if their worktrees are eventually removed.
Disk figures are approximate `du -sh` observations, not unique-block savings.

| Worktree under `.agent-files/` | Branch and exact HEAD | Approx. disk | Retention assessment |
| --- | --- | --- | --- |
| `task07-cache-exact-worktree` | `task07-cache-exact-fix` at `75fb0df9c0ae4e1d3131d61b1e0ceaf43ef2a1b9` | 212 MiB | Clean; landed `src` is byte-identical. Final run authorities and scripts retain this absolute candidate path, so removing it prevents immediate path-based reverification until the branch is checked out again there. Preserve branch and source/test receipts. |
| `task07-current-direct-worktree` | `task07-current-direct` at `d68dd44f11e321e424774759e428af0f1c49e3f2` | 212 MiB | Clean; older candidate remains needed to interpret historical evidence. Many historical receipts name this absolute path. Preserve branch and recorded source identities; removal breaks direct path-based replay until reconstructed. |
| `task07-feature-witness` | `task07-feature-witness` at `ea3de7cc97c06af9722cbab240137ca372a2e642` | 212 MiB | Clean; no evidence source/tool reference found beyond disk-usage prose. Removed after the clean audit; branch and commit remain. |
| `task07-population-comparison` | `task07-population-comparison` at `bfb01dbbcc911e2db6601f33a3d1d6d43176b92b` | 213 MiB | Clean but many frozen receipts and active evidence tools refer to its absolute `tools/` paths. Keep until all needed tool bytes are retained and any future re-verification/path reconstruction consequences are explicitly reviewed. Preserve branch. |

A scoped search of `.json`, `.py`, `.md`, and `.sh` under TASK07 evidence found
31 files mentioning the cache-exact worktree, 164 mentioning current-direct,
522 mentioning population-comparison, and two mentioning feature-witness (the
latter are disk-usage handoffs). These counts are indicators, not a complete
consumer census. TASK08's worker reported it currently uses its own fresh
worktree and read-only TASK07 evidence, not these four worktrees; it may need
the separate TASK05 runtime and retained 75fb integration upper, which are not
part of this cleanup proposal.

Before any further removal, repeat worktree status and consumer/process checks and
confirm preserved branch refs. Removal does not delete branch commits, but can
invalidate existing absolute-path commands and metadata-sensitive authority
snapshots; a future checkout may require recapturing authority. Preserve unique
raw evidence, and do not infer byte-identical runtime reconstruction from a
source checkout. No deletion is authorized by this audit alone.

Afterward, `git worktree list --porcelain` no longer listed
`.agent-files/task07-feature-witness`, while `refs/heads/task07-feature-witness`
still resolved to `ea3de7cc97c06af9722cbab240137ca372a2e642`. This is an
after-the-fact verification of the completed removal; no other worktree was
removed as part of this audit.
