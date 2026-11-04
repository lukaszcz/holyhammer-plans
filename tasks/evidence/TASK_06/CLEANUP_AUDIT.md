# TASK06 scratch and worktree audit — no removal performed

Audit after the final 5e1 compiled-source validation. The current candidate
branch `task06-current-adapt` is at documentation-only checkpoint `3990166a6`;
its validated compiled source is its parent `5e1ddb7c46e4dc330a23c144c69faeb1cb0cc510`.
All retained run receipts and failure logs must remain available through final
review. Paths and apparent sizes below are observations, not guaranteed
reclaimed block counts.

Six task-owned worktrees remain registered:

| Worktree | Branch | HEAD | Ordinary status at audit |
| --- | --- | --- | --- |
| `task06-cleanup-interrupt` | `task06-cleanup-interrupt` | `fe989b815a75c8208c4055612ceb0343641a9057` | clean |
| `task06-current-worktree` | `task06-current-adapt` | `3990166a6` | clean after doc checkpoint |
| `task06-overlay-runner-worktree` | `task06-overlay-runner` | `7ea685188534e44446d1b84ea89d2b707e4f4a0b` | clean |
| `task06-replay-backend` | `task06-replay-backend` | `d151b0c9088b5224deba89bc6299ac39b02a81de` | five untracked Python bytecode files |
| `task06-selftest-scope` | `task06-selftest-scope` | `b1902ec3e6945c11b1b94fff911421be6ed5e0e5` | clean |
| `task06-symlink-cleanup` | `task06-symlink-cleanup` | `5945235eef0cea7caa0af2b0e9ca84f5c3ba0539` | clean |

All are below `.agent-files/`. Each had zero Git-ignored files in the audit;
the replay worktree's untracked files are generated `tools/task06-replay-backend/__pycache__/*.pyc`.
No worktree should be removed until independent review, a fresh status/active
consumer check, and confirmation that its branch ref remains anchored. Retain
all named branches and their commits: the landed/cherry-picked equivalent need
not have the same ancestry. A tracked-only checkout can be recreated with
`git worktree add` at an absent, non-symlink path and `git rev-parse HEAD`
verified against the recorded full commit. This does not recreate generated
outputs, runtime or untracked files.

`evidence/TASK_06/` occupies about 4.7 GiB, mostly six roughly 793–796 MiB
`full-validation-001` through `006` stage trees. Each includes 100–150 MiB
private compiled helper executables; authorities, descriptors, logs and
source manifests identify their hashes. Removing these executables would save
space but discard exact raw artifacts and prevent direct byte reinspection;
rebuilding is not byte-for-byte replay. Keep them until reviewers explicitly
approve a retention policy, and never remove the accompanying source,
authorities, loader graphs, raw logs, failures or owner receipts. In
particular, 001–005 retain distinct failed outcomes and 006 is the independent
scoped full suite; `overlay-integration-001/` is the separate strict-owner
integration pass.

`/tmp/task06-overlay-integration-001` was approximately 661 MiB, predominantly
its private overlay upper and generated helper executables. The accepted
integration's full owner/command/output/selftest log, before/after inputs and
`UPPER.json` identities are durably copied under
`evidence/TASK_06/overlay-integration-001/`, but that does not preserve every
raw upper file. Its `work/work` directory was unreadable in this audit. Do not
remove the scratch until that limitation and any need for raw overlay objects
are reviewed; the runtime lower `task05-integration-002` is separate and must
not be removed as a side effect.

`/tmp/task06-narrow-N2KcScAk` was approximately 2.8 MiB and contains historical
narrow/failed/service-free scratch fixtures, some referenced by earlier
`REPORT.md` files. Selected logs, inputs and descriptor metadata have durable
copies under `narrow-startup-001`, `resolver-closure-001`, and
`service-free-closure-002`; these are not a verified full copy of the entire
temporary directory. Audit its remaining files against durable evidence before
removing it. No claim is made that any other unexamined scratch is disposable.
