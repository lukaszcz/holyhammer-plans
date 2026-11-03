# Preservation inventory — TASK_01, 2026-10-21

**Accepted under revised sandbox-scoped TASK_01.** The task explicitly removes
host worker ownership/stop checks from acceptance, superseding the earlier
visibility blocker. No required retained root or source ref is missing.
Historical joins are evidence only, not a current host all-clear. See the
[acceptance review](../../handoffs/TASK_01.md#acceptance-review-against-revised-task_01).

## Audit boundary and source ownership

[verification.json](verification.json) is the timestamped raw audit receipt;
[CHECKS.md](CHECKS.md) contains the exact read-only commands. The supplemental
[source/resource receipt](source-and-resource-checks.json) records blob IDs,
18 present external/runtime resources and unchanged old store-cursor sizes.
Checked identities are not substituted with newer HEADs. All retained source
directories and the eight recorded roots belong to `lukasz` (uid 1003).

The original checkpoint is
[REASSESSMENT_CHECKPOINT.json](../../../tasks_phase_4/REASSESSMENT_CHECKPOINT.json).
It matches `A/CHECKPOINT.json` byte-for-byte. Its SHA256 is
`5a5543721eef07d475a6794751bf4d318e069cc913fb6b5221a708f56bcc5dd5`.
All **20** refs under
`refs/heads/checkpoint/phase4-reassessment-20261021T085910Z/`
resolve to their recorded commits. All **13** existing source worktrees have
exactly their recorded HEAD and empty `git status --porcelain=v1`, including
untracked-file checks. No relevant uncommitted source needed a rescue commit.
The seven absent Task28/29 temporary shells are intentionally retired, not
missing source checkpoints: all seven refs still resolve to `28cd8767adfb`.
Their retirement is recorded in the existing Task32 cleanup receipts.
No worktree registration was pruned.

Important retained epochs (full hashes are in the checkpoint/receipt):

| Source | HEAD | Role |
| --- | --- | --- |
| `holyhammer` | `5652a314a9aa` | Main source, unchanged by this audit |
| `origin/develop` | `cccaa27d7099` | Observed local ref; no fetch/movement |
| Task30 implementation, 20261009 | `2021407fd91a` | Original canonical base |
| Task30 streaming, 20261014 | `986b4a701741` | W4 frozen preparation runtime |
| Task31 row-selection, 20261019 | `1757e2270387` | Stopped image implementation |
| Task32 assembly-reuse, 20261018 | `b2ef1fd13e4c` | C5 frozen control tools |
| Task32 encoding-rollback, 20261018 | `01a60ce51c69` | C7 old experiment source |

### Source identity discrepancy for TASK_02/03

The revised plan §2 overstates source identity. Read-only `git rev-parse
REV:path` at develop, main and stopped Task31 gives:

| File | develop / main blob | stopped Task31 blob |
| --- | --- | --- |
| `mlNearestNeighbor.sml` | `73b024fe5257b625a564c188326151e89a66197b` | same |
| `mlThmData.sml` | `82486ef313089b68aae4604082b02a195ebeeef1` | `7bcaf46e1f9a076411e288b80bbc14156ee286bc` |

Both files are under `src/AI/machine_learning/`. The latter diff adds namespace
first-binding indexing, capture plans/snapshots and delta/currentness helpers;
it is not source-identical. Relevant stopped-branch history includes
`d8834723f92d`, `1491dbe50d9b`, `23dda14f3939`, `8a4acca26dbe` and excluded
restoration baseline `55fbc53ef28d`. This is a specification/reference-harness
input discrepancy, not missing preservation. Do not silently use the stopped
version as the develop reference. No plan or historical outcome was rewritten.

## Retained locations and reusable evidence

Path abbreviations below are exact, not relocation instructions:

- H: `/home/lukasz/dev/HOL/worktrees/holyhammer`
- W4: `/tmp/holyhammer-task30-streaming-preparation-20261014`
- R30: `W4/.phase4-preflight/final-serial`
- R31: `/tmp/holyhammer-task31-readiness-20261015`
- E32: `/tmp/holyhammer-task32-evidence-20261016`
- R32: `/tmp/holyhammer-task32-consumer-run-20261017`
- T7: `/tmp/holyhammer-task32-encoding-rollback-runtime-20261018`
- A: `H/.phase4-checkpoints/phase4-reassessment-20261021T085910Z`

| Material | Checked retained location / identity |
| --- | --- |
| Fixed corpus and goals | `R30/{suite.json,theories,readiness-goals.tsv,inputs.json}`; inventory/base at `/tmp/holyhammer-task30-implementation-20261009/src/holyhammer/basedata` |
| Original setup and seal | `R30/{seal.json,preparation-complete.json,setup.json,readiness/seal.json}`; preparation identity `2c7385258bab2ca3e5cc70820d19372cd901702583f756a69e83f822e5d27d6c` |
| Prover pins / W4 dependencies | `/tmp/task30-pinned-provers`; W4 and the cohort's original runtime manifest remain in place |
| Useful Task31 diagnostics | `R31/evidence`; notably the prepared-public production-integration `full279-prepared/query-index/prediction-supplement/` reports |
| Old Task31 products | `R31/prepared-full279-derived-thin-996086c93-20261020/{selectors,selector-metadata,prediction,prediction-images,HHPreparedRegistry.sml}` |
| Task31 raw outputs/runtime | `R31/prepared-public-full279-20261020`; `image-engineering.json`, `image-engineering/worker.log` and current image consumer exist |
| Task32 controls and results | `E32`; original and successor epochs, failed/interrupted attempt receipts, reviews and qualification results retained |
| Task32 mutable experiment state | `R32/{evaluation,logs,execution-epochs}`; original envelope and inputs retained, not reset/copied |
| Task32 old runtime | T7; all 4,952 listed cohort files exist, all 110 source hashes match; all 169 sigobj aliases are regular byte-equal copies, not symlinks |
| Compact archival copy | `A/REPORTS.json` maps 2,653 originals to copies, 76,842,809 declared bytes; every copy's size and bytes match its existing original |
| Task30 certificate archive | `A/task30-certificates`; all five copied files match their original W4 bytes |

`REPORTS.json` SHA256:
`f8530fe209cc1117871ca864cedfce94df92203df7e6113f8d7608a2fa500a02`.
The fixed historical scope is 279 requested theories, 280 actual prepared
owners, eight episodes, 638 measured goals, 1,412 transitions, seven profiles
and 44 restart boundaries. These are retained input descriptions, not new
benchmark observations. No corpus recapture, full data rehash or store replay
was performed; the old scope/semantic proofs retain their original coverage.

### Exact old Task31 experiment identities

From retained `prediction-supplement/IMAGE-GATE-RESULT.json`:

- Source: `1757e2270387de6bc6d81767a4797b055bddb155`.
- Prediction root: `4ac3a952a9df33bc22a2fe83e1caf08c21d939d9` (exists).
- Image root: `b72961b57e3be4d8883bbbf5ed7e388d8ef7e558` (exists).
- Registry SHA256 (rechecked):
  `9dcad1f1344906db5e816c043f0e3db3835af9d78db7ff4f3ccf6c258d6331d9`.
- Image consumer SHA256 (rechecked):
  `aae52bde497101342394f243d913e88df80b213b45512ff0f29f758ff1eb06e8`.

Historical production/export succeeded. Diagnostic exit 1 followed three of
32 rankings, then `integral/gauge'/mesh` failed with `prediction query
workspace bound`. Native joined; no kill was reported. Capture was about
6.286 seconds. **Old final cold 0/80; warm/reference unrun.** No query-reuse
proposal was implemented. None of this certifies the replacement.

### Exact stopped Task32 epoch

- C7 epoch:
  `03eac92d59284b8712759fc1b48029c3ff1d62fc19004dd5f1c0d22cf80107ad`.
- Descriptor: `E32/encoding-rollback-epoch-20261018.json`, SHA256
  `3f4bb926d7f49eeb493a4bd906c5380042cbebbee5f6c23e639b2d035b3ec7b1`.
- C7 consumer SHA256, rechecked at T7:
  `0802972788c486437548e98c798e1c3ff64e5a7d2ba922676e50179b4a1a25e4`.
- Cohort SHA256, rechecked:
  `c17544d37c51d9e1390b2831d84808db07ade28937d4ff7eda5f4c5c5f89474e`.
- C5 control tools remain at
  `/tmp/holyhammer-task32-assembly-reuse-20261018/tools/`; epoch driver,
  consumer driver, reporter, owner helper and linked epoch/envelope hashes
  match. Original OpenSSL provider hash also matches.
- Attempt 1 stopped at integral ordinal 89, committed/model generation 90;
  checkpoint `820878a2c7e84f454a0de9e7163006636e84e69a` hash matches.
  Integral journal is still exactly 427,543,027 bytes. Other seven journals
  remain absent/zero-length as allowed by the existing stop protocol.
- Actual HEAD **and PENDING** both name that same completed checkpoint.
  Historical prose saying “no PENDING” means no distinct pending checkpoint,
  not absence of the file: C5 `hhEvalCheckpoint.sml:416–500` leaves the marker
  and treats equal pointers as Complete after journal validation. No marker
  was removed; this audit did not rerun semantic recovery.
- `E32/rollback-checkpoint-stop-joined.json` binds the checked actual native,
  resolver, runner and root completion receipts. Native exit -15, CLI/runner
  exit 1 were intentional; old waits are closed. Historical native PID/start
  391564/482185900, CLI 391265/482163873, runner 391264/482163870 are identifiers
  ONLY, never permission to signal a reused PID.

Ordinal 90 is the historical next boundary, **not a resume instruction**.
No Task32 create/run/report/reset/qualification command was invoked.

## Preservation limits and untouched unrelated work

This is source/ref and compact-report preservation, **not a complete,
relocatable backup**. The earlier 41,331,334,570-byte / 921,307-file count is
historical, not freshly traversed. Large data, raw logs, runtime dependencies,
absolute paths and authentication resources still depend on the originals;
`/tmp` eviction would lose required state. A report archive cannot restore it.

The home authentication anchor is absent, but the supported runtime anchor
`/tmp/.hol4-selector-auth-v1-1003` exists (uid 1003, mode 0700), with a 32-byte
`key` (0600). Only metadata was read; no secret was read, hashed or committed.
Do not delete or relocate it. This is not an authentication/restart test.

Unrelated dirt was observed and left untouched:

- `inddef-coinduction`: `tools-poly/lsp/tests/lsp_tests.py` modified.
- `simplifier`: `.agent-files/tasks/PROGRESS.md` modified.
- `smt`: two untracked `src/HolSmt/smtreplayheap.*-original` files.
- `/tmp/hol-simplifier-develop`: untracked uncapped wrappers and native-tool
  copies; exact paths are in `verification.json`.
- Two unrelated stale worktree registrations remain; no pruning/cleanup.

No owned historical source, runtime, input, result, store, or auth path was
changed. Host ownership remains unverified and is outside revised TASK_01
scope; filesystem ownership does not identify a live worker's controller.
