# Certificate-fix preservation checkpoint plan

No mutation performed. Recheck all pinned identities immediately before staging under owner quiescence.

Worktree: `/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task25-certificate-fix-worktree`; branch `refs/heads/task25-certificate-witness-fix`; HEAD `003065a55e249324f1242a52619dfbb8cf31ee66`.
Git dir `/home/lukasz/work/HOL/repo/.git/worktrees/task25-certificate-fix-worktree`; common dir `/home/lukasz/work/HOL/repo/.git`; index `/home/lukasz/work/HOL/repo/.git/worktrees/task25-certificate-fix-worktree/index`.
Index mode 0664, 961538 bytes, SHA-256 `7caa34b86ee7ad130024d7851165f5fb18760a2b155afbd314ba40faaaf4c0b3`; 8757 entries, all stage zero and flags zero; no staged changes.

Seven unstaged modified regular files and no nonignored untracked files. Every listed file has filesystem mode 0664 and Git mode 100644. Checked filter, text, eol, ident and working-tree-encoding attributes are unspecified, and sanitized effective Git configuration has no filters. All ignored files are excluded and remain untouched; no runtime backup is claimed.

| Status | Path | Working SHA-256 | Expected Git blob SHA-1 |
| --- | --- | --- | --- |
| ` M` | `src/holyhammer/hhDeltaCodec.sig` | `e9a0f7b4f5adae2f8acfd2248b698d41e7a42b002aa6f8965ecf6e739d390ec8` | `7e5cf046e5df840f5949393000a61945e7808c22` |
| ` M` | `src/holyhammer/hhDeltaCodec.sml` | `6864fa5cbb0fb41530eab7d7eff6817af3a019b5f5a49dddd14ac39db5d75a35` | `2d070b55de0934f3a64c469356137283ad2d9562` |
| ` M` | `src/holyhammer/hhDeltaCodecSelftest.sml` | `3f8fa423e15a27154fce9c1e7a128f192e1b1e5a823f9721938b9977e6cb01d2` | `c39bf556bac95c1b32ae1ebbe19ce85a614841e2` |
| ` M` | `src/holyhammer/hhDeltaContext.sig` | `6ed956443064841bff905f24a10d4ed861419c61ca38707e9081d2ef4f589038` | `75fc9eee7104855dd1fbaa873af4df9e4d44d0b9` |
| ` M` | `src/holyhammer/hhDeltaContext.sml` | `675e73fd8ef7c2c17305a55c294d7d23c5e93f6c38a895ad41cee32d709312c2` | `8153523b42444568b8a00d0b6e776fbd414150f6` |
| ` M` | `src/holyhammer/holyHammer.sml` | `c53071a3773ca2d4db68874b353c63a05a011a71ac82fc01c303efec630f85c8` | `9fa4042e949e74dbb27dc8ab92288afb2352c8c7` |
| ` M` | `src/holyhammer/lifecycle/selftest.sml` | `ab74d3eaa0ac2a846114b593d470bb0a25cb208f7d8e328e624d391f8e02c97f` | `7a487c6b499ba09c9551251a4e86ab89eda4b51b` |

Apply the independently reviewed slice 004 safeguards with a fresh exclusive certificate receipt: sanitized allowlisted environment; source HEAD/ref/index/status and byte/mode rechecks; no hooks/filters/fsmonitor/signing; original-index byte/mode readback; literal path-limited staging; exact staged blob/mode/set checks; immediate precommit ref/HEAD/index-set/untracked/unstaged recheck; commit `WIP preservation: checkpoint certificate source`; then verify HEAD^..HEAD exactly seven M, Git modes/blob IDs, original source bytes and clean ordinary status. Preserve partial receipts and do not reset, retry, clean or touch other worktrees.

Exact paths:

```text
src/holyhammer/hhDeltaCodec.sig
src/holyhammer/hhDeltaCodec.sml
src/holyhammer/hhDeltaCodecSelftest.sml
src/holyhammer/hhDeltaContext.sig
src/holyhammer/hhDeltaContext.sml
src/holyhammer/holyHammer.sml
src/holyhammer/lifecycle/selftest.sml
```
