# TASK01 freshness checkpoint plan

Read-only preparation; no staging. Recheck all identities under owner quiescence before mutation.

Worktree `/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task25-freshness-worktree`; branch `refs/heads/task25-freshness-repair`; HEAD `003065a55e249324f1242a52619dfbb8cf31ee66`.
Git dir `/home/lukasz/work/HOL/repo/.git/worktrees/task25-freshness-worktree`; common dir `/home/lukasz/work/HOL/repo/.git`; index same git dir + `/index`.
Index SHA-256 `b8a8ea7e994510f3afc8794f40e7a7bee2cc3eb1c332d1cb8d36134fd5982525`, mode 0664, 961538 bytes, 8757 stage-zero entries, all flags zero; no staged changes. Checked filter/text/eol/ident/working-tree-encoding attributes: [('REPAIR_DESIGN.md', 'text', 'set')]; all other values unspecified. No effective configured filters.
Ignored files are excluded and left untouched; this checkpoint does not back up runtimes or ignored data.

| Status | Path | Filesystem mode | Git mode | SHA-256 | Git blob |
| --- | --- | --- | --- | --- | --- |
| ` M` | `src/holyhammer/hhMePo.sig` | `0664` | `100644` | `15876ece8ef474cfa030884aa45b82ade4276a064e8e9d5e1ff2d7ac1bb536c1` | `7769617898cd8b085daaf24f754d4e8460797921` |
| ` M` | `src/holyhammer/hhMePo.sml` | `0664` | `100644` | `a368cb806189fe79ba7da5b5f6b77ed306c4c8f7626c731828e2f6f8dac5f389` | `064b9b76784341ff59ef5c1ce07a38d60095e568` |
| ` M` | `src/holyhammer/hhMePoData.sig` | `0664` | `100644` | `f68b959cbe2369df94cfd685cda4fc3ef62a27ac7f009b2c043072817d156711` | `17c491626a79b34cbc871c9f200b7943ebf55480` |
| ` M` | `src/holyhammer/hhMePoData.sml` | `0664` | `100644` | `eddf798e8a4e95cafa859ed9c02be7e6fa18638ec702aaf2c64924faf3b86f93` | `9b5ba59f19b4a09b03b8ba0f65bbd119ee733384` |
| ` M` | `src/holyhammer/hhMePoSelftest.sml` | `0664` | `100644` | `f24efa78a5d316357af37589732ed222d79c57dd0b7f5b8fed510025731f0d0a` | `269dc6713176658fd02f01b04c1a4ca682f3d395` |
| ` M` | `src/holyhammer/hhMeshData.sig` | `0664` | `100644` | `b0cd00510ca27743664c0edc81d8234bd4566205d179fd6f8293ac4e4a4adda2` | `0c5d0cf1e1ee1c3d50d42ea4e879f02d49cd7b88` |
| ` M` | `src/holyhammer/hhMeshData.sml` | `0664` | `100644` | `3522999f20495abd7dd127b4c96384580b6b0a27fe028f2a2657c2fcb38ae0c9` | `814e52172b5a3f6a5488d3bfc4a9151d0ad6a1d3` |
| ` M` | `src/holyhammer/hhSelection.sig` | `0664` | `100644` | `b181a5184838133de5471708d8786fe7093722453d4e9555bebe893c2919b554` | `95b7a4cb86b0a83ee3af6c9fa9b58920e32c128b` |
| ` M` | `src/holyhammer/hhSelection.sml` | `0664` | `100644` | `f495a182fa581cbc7aeb00e5baf98144a3dc58162547dfa339519398e6dfe61d` | `390084db0954b4ef346559acda93d931f3a61837` |
| ` M` | `src/holyhammer/hhSelectionSelftest.sml` | `0664` | `100644` | `cd46d6cdea5b8a8eb542a9be21684161a3ff5b6f6d8cd6a906062b6beda8521a` | `17080eab81783964d18df8e14dca2cf5cb157fd3` |
| ` M` | `src/holyhammer/holyHammer.sml` | `0664` | `100644` | `d0a3b746a55e640f3ca6a3a708080e726a12aecb9db23d10ececbc4ffabb620c` | `40cdeeab86dad56ef6ceac0a88e0c6037224c072` |
| `??` | `REPAIR_DESIGN.md` | `0664` | `100644` | `c8e5aed68cb3c66c6202667f160bc889670448438c1e5d6d153f7175e8a46421` | `e2a01cc32ec3ad1953f6035dc50acc0c42df0ae5` |

Use reviewed slice 004 safeguards: exact pinned paths/head/ref/index/status/modes/bytes and attribute values; sanitized allowlisted environment; hooks/fsmonitor/signing off; exclusive receipt with original index readback; literal explicit staging; staged paths/blobs/modes and immediate precommit guards; verify commit parent/ref and exact M/A path set/blobs/modes with clean postcommit status. Stop on any failure and retain partial state/receipts; never reset or clean. No source build or benchmark. Other worktrees are untouched. For REPAIR_DESIGN.md, Git text normalization is enabled; exact staged and postcommit bytes must still equal the pinned raw bytes, or stop.
