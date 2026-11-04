# TASK05 worktree and evidence cleanup audit

Read-only audit after main `061f005172081b0e3c0c500d9cb7752902e5d449` landed.
No worktree has been removed. The main tree and the detached integration tree
are both `a381c468c82482ac1f3dbd0eaae1d0325f7fe356` (zero tracked diff).
Retain branches and commits: a cherry-pick landing does not make the original
branches ancestors of main. Before any cleanup recheck status, active users and
references; do not remove uncommitted or unique data.

These worktrees had clean tracked and untracked status and no ignored files:

| Worktree suffix | Branch | HEAD |
| --- | --- | --- |
| admission-fix | task05-owner-admission | e0247bbf054c7d1eb009c444c5e57b24cc9a8157 |
| current-worktree | task05-current-foundation | 05985555ee35c78579c942dd5bc48cec52f4e715 |
| debug-fixture-fix | task05-debug-fixture-fix | 153afc9ca02e5521d7cfff3ccf8ad8404d8a0ed6 |
| fault-home-fix | task05-fault-home-fix | 329e6dedf138e8c89e68d4e1b17dab9cfbe174e9 |
| holdir-worktree | task05-holdir-fix | d4b026d521eab6ac69807648852011fc3448916b |
| overflow-worktree | task05-main-overflow | bd32cc282d18562cbe80b33a541288185c6e96fb |
| path-fix | task05-path-fix | 139b65a8f9c47ff23d5ddff86979e61da728b3e1 |
| probe-worktree | task05-probe-cache | e63b5dffd0d6af80728f8f310657baa4a3981833 |
| schedule-fix | task05-schedule-type-fix | c750f1498607e3b3159ec64af6b76dc7f88c8e1f |
| solaris-errno | task05-solaris-errno | ca878c0785492392e5f284caaff1f3a0cfe60930 |
| unset-fixture-fix | task05-unset-fixture-fix | 6208f3546c302ad65d2db2da748bf4cfeb4fa5ba |
| z3-worktree | task05-z3-fix | 7d65a8171d7711250cca6f302c696beb91465ef2 |
| zombie-fix | task05-zombie-test-fix | ae16148c0f7585df63b3580c311a9ac08b907bda |

All paths above are `.agent-files/task05-` plus suffix. They are candidates
for normal `git worktree remove` after a fresh status check, retaining the
named branch refs. The historical source can be recreated using
`git worktree add <absent-path> <branch>` (check both `test ! -e` and
`test ! -L` first); verify `git rev-parse HEAD` against the table. This restores
tracked source only, not ignored artifacts, caches, runtime or test receipts.

`task05-debug-worktree` is clean except ignored
`tools/task05-debug-fault/__pycache__/`; branch `task05-debug-exclusive`,
HEAD `c69d01de2672c5658a690399d378a702e72fa9bf`. The cache is disposable
Python bytecode; verify it has not acquired other data before removal.

Do not remove either runtime worktree yet:

- `task05-runner-worktree`, branch `task05-runner-current` HEAD
  `bef72de517d6f498d91e5380fcb3add1bcb94fc5`, has clean ordinary status but
  substantial ignored configured runtime, generated libraries and test logs.
  It was the first failed broad build. Retained `current-build-run-001`
  records that failure; audit the ignored artifacts for any unique evidence
  before discarding them. Its working-tree disk use is approximately 266 MiB.
- `task05-integration-002`, detached HEAD
  `dcd9219fb78fb02882c2d50a537c7e041f7b75e7`, holds the tested runtime and
  stage directories `src/holyhammer/task05_debug_fault_001`, `_002`, `_003`,
  untracked `hhMonotonic.so`, three Python bytecode files, and many ignored
  generated objects/heaps/logs. This approximately 1.2 GiB runtime contains
  identities and stage artifacts cited by retained authorities. Preserve or
  explicitly classify these before any cleanup. The selftest log was copied
  to `z3style-run-001/holyhammer-selftest.log`. Its detached commit must first
  be anchored by a retained ref; main has the identical tracked tree, but a
  tree match alone does not preserve this commit. Restoring tracked source at
  the exact path and commit does not recreate these generated runtime bytes,
  historical stage outputs, executable paths or frozen authorities.

`evidence/TASK_05/` is approximately 134 MiB. No `__pycache__` directories or
individual files above 10 MiB were found in this audit. Preserve the entire
TASK05 evidence directory for the nested evidence commit: it contains the
handoff-referenced authorities, source/test identities, raw success/failure
logs, process-owner receipts and staged diagnostic preservation, including
`HANDOFF.md`, `z3style-run-001/`, `targeted-run-{003,004,005,006,007}/`,
`targeted-runner-{006,007}/`, `targeted-runner-tests-{018,019,020}/`,
`solaris-errno-tests-001/`, `solaris-style-001/`, and all referenced
`*-authority-*.json`. Retaining all avoids guessing which predecessor or
failure receipt is disposable. This audit identifies no unrelated user data
inside the evidence directory and does not authorize removing unexamined data.

## Cleanup performed

The 13 clean worktrees listed above and the debug worktree were removed after
a fresh contents check. Their branch refs remain. The debug worktree contained
only the three listed disposable Python bytecode files, which were removed.
The tested detached commit is anchored as `task05-qualified-runtime`; the
integration and runner runtime worktrees remain pending artifact audit.
