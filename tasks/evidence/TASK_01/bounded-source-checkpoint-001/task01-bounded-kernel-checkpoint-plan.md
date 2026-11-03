# Bounded-kernel detached worktree checkpoint: pre-mutation plan

No target mutation performed. Recheck all identities and secure owner quiescence before branch creation. This checkpoint preserves draft source only; no product acceptance or runtime backup.

Worktree: `/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task25-bounded-kernel-worktree`; detached HEAD `003065a55e249324f1242a52619dfbb8cf31ee66`. Proposed uniquely named branch `refs/heads/task01-bounded-kernel-preservation` was absent by `git show-ref --verify --quiet` exit 1 at inspection; recheck immediately before switch.
Git dir `/home/lukasz/work/HOL/repo/.git/worktrees/task25-bounded-kernel-worktree`; common dir `/home/lukasz/work/HOL/repo/.git`; index `/home/lukasz/work/HOL/repo/.git/worktrees/task25-bounded-kernel-worktree/index`.
Index mode 0664, 961538 bytes, SHA-256 `9baa105a7779970a50cf25e6ce05695547547a4658118ab646b2b3695af01c80`; 8757 stage-zero entries, flags all zero; no staged changes. All checked filter/text/eol/ident/working-tree-encoding attributes are unspecified; no effective filters under sanitized configuration.

The status contains seven modified tracked and three untracked files, all regular mode 0664/Git 100644. All ignored files are excluded and left in place.

| Status | Path | Working SHA-256 | Expected Git blob SHA-1 |
| --- | --- | --- | --- |
| ` M` | `src/0/Term.sml` | `7eba5fe49a7213b34139ce89bfe8be25949569edb04493b7244101cdaa65a2ff` | `e87acca1b294b199a19f9c203ef06b69bb83c348` |
| ` M` | `src/experimental-kernel/Term.sml` | `95b329230f27069aced162eaecfc0723ad6f74bc49f4d3bb3a1cf5fc5e9b36fe` | `8e4e797b961f871a89cb21b50710d445eeda042a` |
| ` M` | `src/holyhammer/selftest.sml` | `126a0dbad0a85e6918b35c9952d879245378e477befed883a79e426328896795` | `f551b9250cb68b34392af02da973220aa0c4c19c` |
| ` M` | `src/portableML/Redblackset.sig` | `c506cc04f29cbd8fd564d128a3e5792afd88f7e22a3690ff73337b13f7520444` | `9a3334ed7f2321c0226476a8da1920cdfeecaaec` |
| ` M` | `src/portableML/Redblackset.sml` | `8a8e83f0e66dfb10b7deafd6a6f1af829f424d66363621fa29a167fc2221d498` | `90ea0ba9681cce5d2ad13328f2ba92bcab99aea0` |
| ` M` | `src/portableML/selftest.sml` | `9ec5ac25e81cdc1a8fe538a7b07ac568c24e22fe2a608f8115b09b0c46369c24` | `643cb16c28ea74c70fb5468ba1ff4daa73577416` |
| ` M` | `src/prekernel/FinalTerm-sig.sml` | `faf70b03e95bb50d1d78f6e16f66304fa1002ae180f181c98d4417f46dda0fc2` | `95f3b46412fe8dcf31f2c2061a6e681219a4587d` |
| `??` | `src/holyhammer/hhFootprintDiagnostic.sml` | `8bd544639e8f53cc37cd380a89f2729f4bcb51b801519ebd6974cc058dedc4f3` | `79996c5e425c8c2c83628d9397e1fda0e97ba8f9` |
| `??` | `src/holyhammer/hhFootprintDiagnosticSelftest.sml` | `c051586544d56da86ce62eeb54ae87d69a964e0094d3cb3c587b6b870fdd2181` | `fe057ac263d4e2a3b4cde576b68732b151b9e09b` |
| `??` | `src/holyhammer/hhFootprintGuardDiagnostic.sml` | `a973e3900c770daef718a2101fcb401a54e427feef3d3519cfd5c27ce1df3af7` | `7ac1d53e2841de8081af54fee2f77fd3a1dd44a5` |

## Attachment and checkpoint

Use a sanitized allowlisted environment (`env -i PATH=/usr/bin:/bin HOME=/tmp LC_ALL=C GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_OPTIONAL_LOCKS=0`); disable Git hooks, fsmonitor and signing. Record the full current status/index entries/source hashes and copy the original index with mode and byte hash to a new exclusive TASK01 receipt before any mutation. Recheck exact canonical paths, detached HEAD, all source bytes/modes, index hash/mode, absence of index lock and staged changes, and verify the proposed branch does not exist.

Only then attach, without checkout of a different commit:

```sh
git -C "$W" -c core.hooksPath=/dev/null -c core.fsmonitor=false \
  -c core.autocrlf=false switch -c task01-bounded-kernel-preservation
```

Immediately verify symbolic HEAD equals the new branch, commit HEAD remains the pinned base, index bytes/mode and full NUL status match the pre-attachment receipt, and all ten working-file bytes/modes still match the table. If anything differs or the command is interrupted, stop, inspect actual branch/HEAD/index/status, retain receipts, and do not reset, detach, delete refs or clean. An interrupted switch may have created the branch or attached HEAD; never assume failure implies no change.

After a reviewed attachment check, perform the reviewed literal path-limited staging protocol for exactly the ten paths in the table: verify all staged blob bytes/modes, complete staged path set, immediate precommit HEAD/ref/status checks, then one `WIP preservation: checkpoint bounded kernel draft` commit. Verify exact seven M / three A path/mode set, parent, branch, blob hashes, unchanged working bytes and clean ordinary status. Do not touch ignored files or other worktrees. This branch and its raw receipts remain in the shared object store, not an off-host backup.

Synthetic detached test: `python3 -B /tmp/task01-detached-branch-selftest.py > /tmp/task01-detached-branch-selftest.log` exited 0 against an isolated temporary repository with one modified and one untracked file. Test source SHA-256 `a4c03e2675c93b1c68aaa7096a38c292861343bb809e622848ad6b7d3e64f60c` matched before/after; log SHA-256 `83c4cdfaf7774a773362185fed3b6ccec31a046c7ddde0c24c1737e58b6eaa1d`. This is not an interruption or real-worktree test.
