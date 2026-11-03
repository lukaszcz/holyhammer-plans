# TASK01 operations checkpoint plan

Read-only preparation; no staging. Recheck all identities under owner quiescence before mutation.

Worktree `/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task25-operations-worktree`; branch `refs/heads/task25-operations`; HEAD `003065a55e249324f1242a52619dfbb8cf31ee66`.
Git dir `/home/lukasz/work/HOL/repo/.git/worktrees/task25-operations-worktree`; common dir `/home/lukasz/work/HOL/repo/.git`; index same git dir + `/index`.
Index SHA-256 `0532bf32a78c811ab2f3ea2335a0f58a50c4688d666b615c20ea356a3512f997`, mode 0664, 961538 bytes, 8757 stage-zero entries, all flags zero; no staged changes. Checked filter/text/eol/ident/working-tree-encoding attributes: []; all other values unspecified. No effective configured filters.
Ignored files are excluded and left untouched; this checkpoint does not back up runtimes or ignored data.

| Status | Path | Filesystem mode | Git mode | SHA-256 | Git blob |
| --- | --- | --- | --- | --- | --- |
| `??` | `task25-operations/Clock.sml` | `0664` | `100644` | `1644540be8a0d856950c82b548482452251ed797d40a91e7f1bb73ef011e2fa5` | `39b74994dc830d5eb48af0bca414875ca400f209` |
| `??` | `task25-operations/Reference.sml` | `0664` | `100644` | `8cca7294f95dd3306779779a446d7863bc7ff455c1975ec4eb55ec763aab4a5a` | `bb6b9413735a85cd885d984a48f894677c684337` |
| `??` | `task25-operations/clock.c` | `0664` | `100644` | `a4f6058ded9489652bcee14e23ac4e6a4b4e5544e159c5922b1bbfaf8c6b0f97` | `3cb27c025b38b1b8078fda8f38b7fe31b9fb0a99` |
| `??` | `task25-operations/clock.so` | `0775` | `100755` | `e0d475548e3c3b5d39b52f36fd3837c3f9fad632f79d717fbf5f1e6268fe265c` | `4eeb973efa4256a149af5edebd3cf264ae5fdd9e` |
| `??` | `task25-operations/coordinator.py` | `0664` | `100644` | `2ab2aa1857a6168a1a7e1683c636ce36992b78c158cfa36afeda46b62e229515` | `a302c0bc2babdebcc6013145ee8617b370724390` |
| `??` | `task25-operations/os_audit.py` | `0664` | `100644` | `ea39b083410744e62454c399d285b77f46317ac4d35d10f81d25b5dfbd5bc72a` | `321e960689c7d406c5558a250ab5938914984731` |
| `??` | `task25-operations/reader.sml` | `0664` | `100644` | `5ce02c45bbf1d09e241029c4d195d0a9432331808dab4d2d198a4e3a5dbd50f8` | `2ffd853c8df65367d5b1a1294c76dfbdb77250e8` |
| `??` | `task25-operations/run.py` | `0664` | `100644` | `2e0694931ffd70b357b00cf5f6b7af20a0f3ee1a01881e1bee9de243a3027bfa` | `4e7b595b9048b01e8d6ee1205ff5eb79a9944235` |
| `??` | `task25-operations/test_coordinator.py` | `0664` | `100644` | `a545fc7631750544bf8f2f78eccd01dca2cd1d9221d9a3e97e459005e835d2c5` | `583c8384db13ba4da564c14624a0da1159b37179` |
| `??` | `task25-operations/test_lock_lifetime.py` | `0664` | `100644` | `bca4169d693be7bf17bb84f06181bfeb1d5839277e6d3fb97cd59a8e7213d463` | `a0e082e2136664f48f42a15834a22e3b5a74f0ab` |
| `??` | `task25-operations/trace_diagnostic.py` | `0664` | `100644` | `e7128aa3c14d151b680f72427107c704f2dba5cd2d951a9997c5ed438beebaae` | `6e0bdfe897cc91d8e47c7ac19803749e2d11ce47` |
| `??` | `task25-operations/writer.sml` | `0664` | `100644` | `24e4784b76f4118dc1e375b8af6ef1e724d4de7fec32a0b2e787d53057c04428` | `ddd12a15fe655e902bff71af6d6f704fe76de13c` |

Scoped ignored operations files, all excluded and retained:
- `task25-operations/__pycache__/coordinator.cpython-312.pyc`
- `task25-operations/__pycache__/generate.cpython-312.pyc`
- `task25-operations/__pycache__/run.cpython-312.pyc`

Use reviewed slice 004 safeguards: exact pinned paths/head/ref/index/status/modes/bytes and attribute values; sanitized allowlisted environment; hooks/fsmonitor/signing off; exclusive receipt with original index readback; literal explicit staging; staged paths/blobs/modes and immediate precommit guards; verify commit parent/ref and exact M/A path set/blobs/modes with clean postcommit status. Stop on any failure and retain partial state/receipts; never reset or clean. No source build or benchmark. Other worktrees are untouched.
