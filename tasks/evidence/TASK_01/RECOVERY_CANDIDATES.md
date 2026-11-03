# TASK01 recovery candidates, 2026-11-03

This read-only follow-up supplements, and does not replace, the historical
inventory or `CURRENT_REAUDIT.md`. It found partial recoveries; it does not
establish that the eight historical roots are complete or that TASK01 is done.
No historical artifact was copied, restored or altered; no build, benchmark or
TASK32 restart was performed.

## Exact prover bytes

The four current files below were individually SHA-256 hashed and match the
original TASK30 `task30-certificates/final-serial/seal.json` entries. The
historical `/tmp/task30-pinned-provers` directory itself remains absent.

| Current resolved path | Original sealed SHA-256 |
| --- | --- |
| `/home/lukasz/.hol4/hammer/provers/e-3.2/arm64-linux/eprover` | `3a471eff44535f9ac18f3f80e48fbce7589922d79e493c1baa8545ae449b3ebc` |
| `/home/lukasz/.hol4/hammer/provers/vampire-5.0.1/vampire` | `765c5aa84bf7333e3ed6e7936a5f44eec832777c00ac0ab5ee3b0aadf65c44de` |
| `/home/lukasz/.hol4/hammer/provers/zipperposition-2.1-2/arm64-linux/zipperposition` | `a5962fd8f986ec73cdf2ff80ab5aab7758dd4059464a0d55d57fa2200bd7d7f8` |
| `/home/lukasz/.hol4/hammer/provers/zipperposition-2.1-2/arm64-linux/libgmp.so.10` | `4309753762c9eaa9688059ca9c82e832ae4ef5c710c97ec17fcc2c89062883e6` |

The first three are also accessible via `/home/lukasz/.local/bin/{eprover,
vampire,zipperposition}`. A second E copy at
`artifacts/task31/reference-refresh/predecessor-001/files/home/lukasz/.local/bin/eprover`
also hashes to the sealed E digest. That archive copy currently has mode 0664;
the live executables have mode 0755. Matching these four files is not proof of
recovery of every other file, directory or mode in the missing prover root.

## Basedata and fixed inputs

Current `src/holyhammer/basedata/manifest` hashes to the original TASK30
sealed digest `da746fd2f05eab6d8e508b2459a3dab68baa6eef330c0d2895bbc5f1564f8d92`.
All 279 `.base` paths named by that manifest exist; only presence was checked,
not the individual `.base` file bytes. The current `inventory.json` hashes to
`11d03a35adcd2a67e341df56a9323f9a80fc09f29f53d94a50b4a44f9e1de0e6`, not the
original sealed `78a537c2fbce5b05b17c530d0acd03472057b8ab7e66e770d5c63b144ad0a46c`.
The original inventory and complete base-tree integrity therefore remain open.

Under `artifacts/task31/reference-refresh/reference-audit-003/inputs/`, fresh
hashes confirm `theories.txt` matches the original 279-theory list
`0638d201d63c0918f282ab02a0928f79f97ccd5442e8140d96a27973ac5c6f0d`, and
`readiness-goals.tsv` matches the original 32 rows
`b4320edf78c6a72d1328556b8e9522d5af537afe9444a9e2fbac50b743535dcd`.
The eight-goal `goals.tsv` matches the recorded projection
`c50180dd6b54efc52aa343a137ae945db0e68344551c84227dde6feb254fe4ec`.
The later recovered `inputs.json` and `suite.json` in
`artifacts/task31/reference-refresh/predecessor-001/files/tmp/holyhammer-task18-repair-evidence/recovered/files/holyhammer-task13-evidence/fixed-inputs-recovered/`
hash to `7018755697284e5bfb4ecc8c198917172d6165fb7b424e3e9b0f89e44bbb1513`
and `e5eb85215c7c30d2143674b90e14c68db3779a1b778b91ecd38e50805b6a408e`;
these reconstructed metadata files are not the original sealed bytes
`985671bf3e60d3e2ebce61bbd1d25e92d022e9d992c8077e3077a6e857da9280` and
`0cae14d56200038b282f4cf7ec79944818cbc9ed7ca9e694c21afd4d82b1c7a4`.

## R31, E32, R32, T7 and W4

The local `.phase4-checkpoints/phase4-reassessment-20261021T085910Z/REPORTS.json`
hashes to its recorded
`f8530fe209cc1117871ca864cedfce94df92203df7e6113f8d7608a2fa500a02`.
All 2,653 manifest-listed copies were checked for presence and declared size:
2,287 R31/evidence reports, 355 E32 reports, six R32 files, and five W4
reports. Their current content hashes were not individually rechecked; the
historical byte-equality receipt predates the loss of the source roots. This
is a report archive, not the complete R31 evidence/product/raw-runtime roots,
E32 or R32 state. The two R31 product roots have no identified complete copy.

The archived E32 `encoding-rollback-epoch-20261018.json` was individually
hashed and matches the recorded
`3f4bb926d7f49eeb493a4bd906c5380042cbebbee5f6c23e639b2d035b3ec7b1`.
The C7 checkpoint and original journals remain unlocated. The historical
receipt records the 13,585,367-byte checkpoint's SHA-256 as
`f7ee20af5a8ba93bbe5c1c6782679ee25fc21feef904e6be3debdb08fba0bfb7`;
the integral journal's recorded size is 427,543,027 bytes, with no SHA-256 in
that receipt.

The archived E32 `encoding-rollback-cohort.json` itself hashes to its recorded
`c17544d37c51d9e1390b2831d84808db07ade28937d4ff7eda5f4c5c5f89474e`.
The old T7 runtime remains unlocated. A comparison of the cohort's 4,952 file
hash records with `reference-refresh/predecessor-001/manifest-v2.json` found
2,109 cohort entries whose recorded digest appears somewhere in that later
manifest. This includes duplicates and empty files; no candidate bytes were
hashed during that comparison, and it does not establish a usable 2,109-file
runtime. The original T7 `bin/hol`, `hol.state`, `hol.state0`, and
phase4/readiness executables have no digest match in that manifest. Source
checkpoint refs and the partial digest intersection are not runtime
substitutes. TASK32 remains paused and this evidence is not permission to
reconstruct or resume its state.

The archived W4 `task30-certificates/final-serial/seal.json` hashes to its
recorded `7a41513fcd6bfed81e74e5cb2322f3aa31c013febdac871944f99e7cf0802f22`;
four other certificate files are present but were not freshly hashed. W4's
original heap/runtime remains unlocated. The seal records `hol.state` as
`b702f91f5c4fe1d3fdd13ad200c967278fccdb7b4f5728c77013ace00617afaa`,
`hol.state0` as
`4b99df5c1af62c90fa2b1465688923ab4344ac926921948c43edca9b1f257d62`, and
`phase4-process.exe` as
`c2327e5cf6a5abdadd24299c93555c3c674a16b1e0821acae1fa80dd9ea9c8da`.
Later runtimes cannot be substituted without a separate qualification.

## Checks and limits

Checks were limited to reading existing compact inventories and seals; listing
the identified archive, known prover paths, and bounded artifact roots; looking
up checkpoint refs and retained manifest entries; and the following direct
read-only SHA-256 operations:

```
TASK01_ARCHIVE=.phase4-checkpoints/phase4-reassessment-20261021T085910Z
TASK01_REF=.agent-files/artifacts/task31/reference-refresh/reference-audit-003/inputs
TASK01_REC=.agent-files/artifacts/task31/reference-refresh/predecessor-001/files/tmp/holyhammer-task18-repair-evidence/recovered/files/holyhammer-task13-evidence/fixed-inputs-recovered
sha256sum .agent-files/artifacts/task31/reference-refresh/predecessor-001/files/home/lukasz/.local/bin/eprover \
  /home/lukasz/.local/bin/eprover /home/lukasz/.local/bin/vampire \
  /home/lukasz/.local/bin/zipperposition \
  /home/lukasz/.hol4/hammer/provers/zipperposition-2.1-2/arm64-linux/libgmp.so.10
sha256sum src/holyhammer/basedata/{inventory.json,manifest}
sha256sum "$TASK01_ARCHIVE/REPORTS.json" \
  "$TASK01_ARCHIVE/reports/holyhammer-task32-evidence-20261016/encoding-rollback-epoch-20261018.json" \
  "$TASK01_ARCHIVE/reports/holyhammer-task32-evidence-20261016/encoding-rollback-cohort.json" \
  "$TASK01_ARCHIVE/task30-certificates/final-serial/seal.json"
sha256sum "$TASK01_REF"/{theories.txt,readiness-goals.tsv,goals.tsv} \
  "$TASK01_REC"/{inputs.json,suite.json}
```

A bounded Python pass over `REPORTS.json`
checked the presence and recorded size of each listed copy; a pass over the
basedata manifest checked the 279 named files for existence. No full-root
traversal, archive extraction, broad data rehash, host worker inspection or
test execution was performed. Current filesystem locations remain subject to
change; recheck exact bytes and ownership before any future recovery action.

Follow-up bounded searches checked exact checkpoint, `paired.jsonl`, and
`basedata/inventory.json` names in the indexed `artifacts/task31` and compact
phase-four archive trees; checked basedata-inventory paths in five known HOL
checkouts; and searched the predecessor manifest's recorded hashes for the
original inventory and checkpoint SHA-256. No exact copy was found in those
scopes. This does not establish that no copy exists elsewhere.
