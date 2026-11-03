# TASK01 nb checkpoint plan

Read-only preparation; no staging. Recheck all identities under owner quiescence before mutation.

Worktree `/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task25-nb-worktree`; branch `refs/heads/task25-nb-repair`; HEAD `003065a55e249324f1242a52619dfbb8cf31ee66`.
Git dir `/home/lukasz/work/HOL/repo/.git/worktrees/task25-nb-worktree`; common dir `/home/lukasz/work/HOL/repo/.git`; index same git dir + `/index`.
Index SHA-256 `34399386c784a0c593a920fafc66013d4127e73ffc43d549a177d600147520cc`, mode 0664, 961538 bytes, 8757 stage-zero entries, all flags zero; no staged changes. Checked filter/text/eol/ident/working-tree-encoding attributes: []; all other values unspecified. No effective configured filters.
Ignored files are excluded and left untouched; this checkpoint does not back up runtimes or ignored data.

| Status | Path | Filesystem mode | Git mode | SHA-256 | Git blob |
| --- | --- | --- | --- | --- | --- |
| ` M` | `src/holyhammer/hhDeltaCodecSelftest.sml` | `0664` | `100644` | `7374f810741e69148801bb26b209c7f828b0eb5dd8b7f93942add3358e7d29d3` | `a5850b56c0a9b81bb369123072314f36fc978cdf` |
| ` M` | `src/holyhammer/hhDeltaContext.sig` | `0664` | `100644` | `5fca6a932106d1c81b9b5fc7129eaffecbcb90e3e380efb9708db82a7c79f12e` | `e9bbffb5de2cd814486da696eb150582514fd161` |
| ` M` | `src/holyhammer/hhDeltaContext.sml` | `0664` | `100644` | `ab120f0a76763d110562a0e5357d60beff420de069c2b7c02156a3c159295e9f` | `0e5a6fb3e771d2bac2f13f1df13d4e8c7414e5bb` |
| ` M` | `src/holyhammer/hhLearnDelta.sig` | `0664` | `100644` | `bace179016a439af42ece7a735aaf5e4ebbc91804b3b7d3e5d83214e9e8954f0` | `f334b26f906b1b2033a2d0871e7305e4bfa59418` |
| ` M` | `src/holyhammer/hhLearnDelta.sml` | `0664` | `100644` | `c94f342482eec0692a6a0348c3ecc81d0cb34a2ebb27694624e54cecfdb38967` | `744ab2cf3179c484406cc30f8cdad344321ae827` |
| ` M` | `src/holyhammer/hhLearnDeltaIdentitySelftest.sml` | `0664` | `100644` | `68f19b001454e02fcfe6e2c2a1e379d5500b054e52ebc8c9e30ab1066af5aa64` | `be24e3316275f370bd61c8bf7add3194f6a5ec59` |
| ` M` | `src/holyhammer/hhNBData.sml` | `0664` | `100644` | `0ac91afa00e7a71df086a9fef6e9b85bd7d865d74fb47df21fbbf1c12cb46b63` | `92b3fe2a2d269a3d3ae613ccc635a2b14f970cb6` |
| ` M` | `src/holyhammer/hhNBPublicSelftest.sml` | `0664` | `100644` | `a0d14b439db6b2ee38ecaf92f2338f47c40de23e1c6b97d2ee303a325ea7dac8` | `3d84738b71b59ff416d75c27e8f2e9d6a5adf7ed` |
| ` M` | `src/holyhammer/holyHammer.sml` | `0664` | `100644` | `d87998e116f4fc05655260c8167fe654adfbc05195970596b6f6c5c340f4f4cc` | `697cd2c440b1f96741c642d8f196c48404cdc117` |

Use reviewed slice 004 safeguards: exact pinned paths/head/ref/index/status/modes/bytes and attribute values; sanitized allowlisted environment; hooks/fsmonitor/signing off; exclusive receipt with original index readback; literal explicit staging; staged paths/blobs/modes and immediate precommit guards; verify commit parent/ref and exact M/A path set/blobs/modes with clean postcommit status. Stop on any failure and retain partial state/receipts; never reset or clean. No source build or benchmark. Other worktrees are untouched.
