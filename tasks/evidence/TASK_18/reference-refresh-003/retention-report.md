# Predecessor retention — predecessor-001

**Available evidence retained and read back; not engineering acceptance.**
No native HOL process, build, prover or matrix was launched. No predecessor source,
manifest, checker, raw receipt, missing-file list or paused experiment was edited.
Task progress/handoffs were not edited. All destinations are local
`.agent-files/`; **no off-host backup** was made or claimed.

Read before work: `REFERENCE_REFRESH.md`, `candidate-audit.md`,
`runtime-report.md`, `reference-audit.md`, and the TASK22 R1–R6 notes.

## Authority, restart and inventory

Paths below are relative to `.agent-files/`. Let:

- **P** = `artifacts/task31/reference-refresh/predecessor-001/`
- **A** = `P/files/tmp/holyhammer-task18-allocation-evidence/`
- **D** = `P/files/tmp/holyhammer-task18-repair/.agent-files/tasks/evidence/`
- **C** = `P/files/tmp/holyhammer-task22-evidence/current/`

Authoritative location map: **`P/manifest-v2.json`**. It has 23,039 original
path entries; each maps SHA256 versions to a retained `file`, or an
`archive` + `member`. Historical absolute paths are identity keys only, never
restart inputs. `files` records sizes/hashes; `archives` records compressed
sizes/hashes and every member's type/size/hash; `requirements` records every
required identity or explicit gap. `source_coverage_map` maps TASK11 and R1–R6
source versions and locations individually. Do not choose a version merely by
pathname: ordinary and clock snapshots deliberately differ.

`P/legacy-supplement.json` adds 83 exact old TASK18 dependency files;
`P/legacy-dependency-audit-v2.json` maps the additional legacy declarations.
The first manifests, readbacks and legacy audit remain intact. v2 adds 13
hash-matched git source recoveries and the explicit failed-screen inventory;
it does not rewrite history. `P/git-bytes/` records those exact source bytes,
with git commit/path provenance in the manifest.

Final manifest SHA256:

`f09ea208a66ef5b399b657c3271992e0da7deddf913c603befbf71cb43bd3f99`

Final primary readback SHA256:

`4b82eb6c2ae1b2430284c85da4f75cd38cdd91df0bc06e01ea3f051f45a35670`

Read-only restart, from the receiving checkout:

```sh
python3 -B .agent-files/tasks/evidence/TASK_18/reference-refresh/retain.py \
  verify --epoch predecessor-001
```

This reads retained paths only, rehashes all copied files, streams/extracts
and hashes every archive file member, checks exact inventories/location maps,
checks the legacy supplement and semantic receipt arithmetic, preserves first
readback bytes, and launches nothing. It also checks `P/final-seal.json` when
present. Do **not** rerun `prepare`, `supplement`, `audit` or `audit-supplement`
over this completed root. Those commands created successive immutable records;
the archived initial tool versions explain the earlier records. The final tool
and report identities are in the final seal.

Results:

- 8,904 primary files / 744,643,361 bytes, plus 83 legacy files / 58,081 bytes.
- Eight unchanged compressed archives; **21,085 file members** and
  **1,317,729,972 uncompressed member bytes** read back. This is streamed
  extraction/readback, not a second on-disk extraction of every member.
- 7,080 primary required identity pairs, plus 1,293 legacy declaration pairs.
- Every allocation requirement is located: **596 coverage**, **3,487 public**,
  **476 workflow**; all 342 TASK22 failed-screen raw-inventory pairs are located.
- Payload is about 710 MiB; disk usage including metadata is about 778 MiB.
  Initial free space was about 50 GiB; preparation required 3 GiB headroom.
  Existing archives were copied, not recompressed; no compression workers ran.

Syntax, whitespace, streaming hash, unsafe-relative-path rejection and identity
walker checks passed. Readback commands/results are retained beside this report
as `retention-{prepare,supplement,legacy-audit,legacy-supplement,readback}.log`.

## Complete receiving location map by purpose

| Evidence / identity | Receiving location |
| --- | --- |
| Entire allocation raw root | **A**, 116 regular files / 67,348,213 bytes; all attempts, plans, logs/times, checkpoints, receipts, patch, recipes and consumed archives |
| Unread FIFO fixture | `manifest-v2.json.nonregular`: original path/type/mode; deliberately not opened or copied as a blocking stream |
| Allocation/repair/top-level TASK18 tools and reports | **D**`TASK_18/`, including both coverage manifests and unchanged recovery/missing manifest |
| Donor TASK17 specifications/checkers | **D**`TASK_17/` |
| Earlier public ranking receipts, clock recipe and recovered inputs | `P/files/tmp/holyhammer-task18-repair-evidence/{public-feasibility-v1,recovered,workflow}/` plus that root's original regular files |
| Original TASK18 public-v1/v2/v3, public-faults, failures and accepted raw evidence | `P/files/tmp/holyhammer-task18-accepted-evidence/{evidence.tar.gz,members.json}`; member keys retain original `tmp/holyhammer-task18-evidence/...` paths |
| TASK18 public-fault consumed identities | All seven declared identities located by `legacy-dependency-audit-v2.json`; original patched fault sources, plan/result and selftest log remain in the accepted archive |
| TASK17 accepted evidence and manifest | `P/files/tmp/holyhammer-task17-accepted-evidence/{evidence.tar.gz,members.json}` |
| TASK17 correction evidence, manifest and workflow audit | `P/files/tmp/holyhammer-task17-correction-evidence/`; all 26 workflow-audit identity pairs located |
| Original fixed E/R/G/M checkpoint bytes | `P/files/tmp/holyhammer-task18-repair-evidence/public-consumed.tar.gz`, members `tmp/holyhammer-task17-evidence/acceptance-v2/{E,R,G,M}.delta` |
| TASK22 current R1–R6 closure, all raw tests and failed screen | **C**, including `closure.json`, `source-fixtures.tar.gz`, `accepted/`, `public/`, `engineering/screen-v1/` |
| TASK22 implementation notes, checker and inherited manifests | `P/files/tmp/holyhammer-task22/.agent-files/tasks/evidence/TASK_{19,20,22}/`; root R1/R2–R4/R3–R5/R6 notes under `P/files/tmp/holyhammer-task22-evidence/` |
| Earlier TASK22 accepted/public/narrow receipts | `P/files/tmp/holyhammer-task22-evidence/{accepted,public,narrow-fixture}/` and original root logs/identity lists |
| TASK22 historical tracked source versions | `P/git-bytes/097a3642e/`; 13 exact SHA256 matches, not inferred code |
| Legacy TASK18 original object/source closure supplement | `legacy-supplement.json.files`, each with a materialized path under `P/files/tmp/holyhammer-task18/` |
| Adopted policy and prerequisite audit snapshots | `P/files/home/.../holyhammer/.agent-files/`; exact paths in `manifest-v2.json.files` |
| New clock/ordinary runtime closures | Already retained `artifacts/task31/reference-refresh/engineering-001/` and `engineering-002/`, **not copied**; 001's three seal/closure identities are referenced in the map. 002 existed but had no completed seal at the inventory snapshot; its runtime agent owns qualification/verification. |
| Pinned reference/oracle preparation | Already retained `reference-audit-003/` and semantics epochs; this retention does not replace their qualification reports |

The old path lists and checker bytes were retained unchanged. They are not new
relocated launch scripts. E/R/G/M above are original inputs, not public-v2's
subsequent update/save outputs. Their exact hashes remain those in the candidate
and reference audits. No acceptance input is intentionally left solely in
`/tmp`: available reused bytes are retained; unavailable identities are gaps
below, not hidden runtime dependencies.

## TASK11 shared allocation and R1–R6 coverage map

All cited logs below are retained, not newly executed tests. The allocation main
log has **13,661 OK**, exit 0; ordinary runtime logs have 12 OK each; public
workflow has **11 fresh processes / 117 OK** with completion/time receipts.
Four public MeSh E/R/G/M rows each have six OK. Readback independently rechecked
raw/event equality, log hashes, bootstrap/hook charged arithmetic, prior ranking
parity, save bounds and completed zero-native-launch restart.

| Requirement | Source/test map and retained coverage |
| --- | --- |
| TASK11 shared allocation | `hhMePo.sml`, `hhMePoData.sml`, `hhMePoSelftest.sml`, new `hhMePoComparisonSelftest.sml`; **A**`candidate.patch`, `selftest-corrected.log`, `build-corrected.time`, `build-tests.time`. Literal symbol/delimiter collisions, frequency ordering, representative retention, unequal-prefix/shared-tail comparisons and retained-context typed rankings are explicitly present. Old versus allocation source hashes differ as expected; do not reuse the old implementation's timings. |
| R1 slice-local scheduled replay | `hhScheduleCore`, `hhSupportSelftest`, `hhScheduleAdmissionSelftest` are byte-identical between old TASK22 and allocation sources. **A**`selftest-corrected.log` includes ordinary/resolved cached/uncached admission, rejected other-filter/other-prefix names, admitted shared subset, resolver/export order and journal diagnostics; **C**`selftest-final.log` preserves the earlier receipt. |
| R2 mixed ordinary/learned dispatch | `hhSelectionSelftest` is identical. The retained main logs cover cache-primed representative distinctions, literal ordinary versus learned ranking/work oracles, repeated/reordered mixed requests and raw-kNN accounting. `holyHammer.sml` is not whole-file identical: the later source adds an all-kNN ordinary shortcut and typed-prepare/model changes. The integrated allocation main receipt covers the later source; the earlier receipt alone is not its runtime certificate. |
| R3 dependencies before cap | `hhSelection.{sml,sig}`, `hhEval`, `hhEvalSelftest` are identical. Main logs cover pool-local independent oracle, actual exports and unrestricted public control. **C**`accepted/ordinary.log` retains the fresh worker's one-shot/shared-schedule/PerSlice coverage. |
| R4 volatile Duplicate provenance | `lifecycle/selftest.sml` is identical; full `holyHammer.sml` differs as above, but the retained transition diff does not change the delivery branch. **C**`public/volatile-provenance-{absent,existing}.log`, `save-existing.log`, `volatile-existing.log` retain **50 OK** in total: provenance/bytes/counts/DF/model/rank stability, rejected/stale controls and save refusal. These modes are **not** included merely by citing the allocation workflow's 117 assertions. Exact old runtime-object closure has gaps; full-byte runtime replay or refreshed R4 qualification must not be claimed without resolving that limitation. |
| R5 aggregate failure/resume | `hhEval`, `hhEvalSelftest`, `evaluation/selftest.sml` are identical. Main logs retain serial/parallel failure orders, missing-slice, verified-proof and legacy-journal controls. **C**`accepted/{independent,independent-resume,independent-complete}.log` plus real journals/checkpoints preserve fresh-process failure/retry/zero-work-complete and paired-error-finality evidence. |
| R6 bounded batch admission | `hhLearnDelta` and `hhDeltaBoundsSelftest` are identical. `hhLearnDeltaIdentitySelftest` differs only by a comment wrap in the retained git diff. Main logs explicitly exercise 8192/8193, empty/nonempty, compatible/incompatible/mixed batches, stale precedence, zero-work rejection and separate retained-state quota. **C**`bounds.log` retains **102 OK**; allocation main preserves the later integrated tests. |

`P/source-transition-097a-to-fc999.diff` retains the inspected source transition;
`manifest-v2.json.source_coverage_map` supplies exact hashes and archive/member
locations, rather than relying on this prose. TASK22's earlier main receipt has
13,580 OK. Its original source-only R1–R6 handoff notes still say unexecuted;
the later raw logs, not those notes alone, establish historical execution.

Reuse is identity- and boundary-limited. **A**`broad-build.{log,time}` supplies
the allocation candidate's passing upto-parallel result. Receiving `src/` and
new clock/namespace-adjusted copies are not silently equated with that source;
the runtime/semantics owners must account for their actual changed boundaries.
No broad native rerun was made merely to archive unchanged components.

## Archive integrity table

All compressed SHA256s and every file member were verified. Counts include
non-file entries where present; the manifest distinguishes their types.

| Archive (under `P/files/tmp/`) | Bytes | Members | SHA256 |
| --- | ---: | ---: | --- |
| `holyhammer-task17-accepted-evidence/evidence.tar.gz` | 77,042,150 | 9,721 | `731d7d6959632a6c8b9939cf51214fb7d0acc77fb6813e364975dc400c189e6a` |
| `holyhammer-task17-correction-evidence/evidence.tar.gz` | 403,441 | 39 | `3bcb0fc68bbe68da8eff1632a7e9e0c78680c06a1b8faecf3aa09983d1cfc360` |
| `holyhammer-task18-accepted-evidence/evidence.tar.gz` | 108,315,130 | 827 | `29ab0e44ffc1f356a50d70ba7488d62ef7adcb37518d7a9787d382fda9271145` |
| `holyhammer-task18-allocation-evidence/public-consumed.tar.gz` | 27,851,650 | 3,487 | `1fd21b01c661fef30feb8f32305bd5f9b0239e6ab3750bd7cba894a8ee098b1a` |
| `holyhammer-task18-allocation-evidence/workflow-consumed.tar.gz` | 19,285,855 | 476 | `3d14fbcba58f3265aa46793d450bbb31d559599405e4d5dfc2cbcac2664e93c8` |
| `holyhammer-task18-repair-evidence/public-consumed.tar.gz` | 28,122,584 | 3,482 | `7c750d8d2368dcf37b84c68e829651125dbb9197757e33a08a28e60e5d7c3d54` |
| `holyhammer-task22-evidence/current/source-fixtures.tar.gz` | 4,934,980 | 3,061 | `6534c8e51f5ce8a2c5da36ef99006cace3fd29d3990241b5ffdc6a3350013bd1` |
| `holyhammer-task22-evidence/current/engineering/screen-v1/untracked-sources.tar.gz` | 67 | 0 | `e5c4fc458edaa716e265c9c9349850a9e51c03bc8fc691b5809a3e3f2f9bb538` |

The TASK17/TASK18 accepted archives also matched their original full member
manifests, not just their whole-archive checksums. Old failed, aborted and
superseded attempts inside them remain intact.

## Loss, drift and mandatory limits

1. **Historical raw reference epoch remains lost.** The original 26-path/hash
   missing manifest in **D**`TASK_18/repair/reference-recovery.json` is preserved
   byte-for-byte. New maps do not mark missing files recovered, fabricate clocks
   or remove the historical failure. Candidate raw rows/summaries retained here
   cannot recreate missing original natural3 denominator receipts. Per the adopted
   amendment, regenerate the new independently pinned refreshed-reference cohort;
   do not make recovery of those 26 a launch prerequisite.
2. **Historical TASK22 remains 503/560 pass, 57/560 fail.** Retained analysis was
   checked to contain exactly 560 decisions, 57 failures and `pass=false`.
   Narrow retention excludes the 3.4 GiB TASK22 repair scratch/cache tree and
   superseded state caches, not the complete current failed screen. No
   success-filtering or relabelling as a refreshed-reference pass occurred.
3. **Old TASK22 closure is incomplete:** `readback-v2.json` lists **124 unavailable
   generated `.ui/.uo` identities**, plus the old TASK07 foundation log hash
   `be32b369...` (125 primary gaps). All declared TASK22 source identities were
   retained, including the 13 exact git recoveries, but generated old objects
   were not reconstructed by editing strings. No full old-runtime replay pass is
   claimed. Requalify affected consumed boundaries on a frozen retained runtime
   when their acceptance depends on those missing identities. The available
   allocation broad-build receipt supports its unchanged foundations; it does
   not recover that old TASK07 log.
4. **One additional older repair runtime gap:** legacy audit located 1,292/1,293
   pairs after copying 83 available exact original TASK18 files. The missing
   child image is `.../holyhammer-task18-repair/src/holyhammer/runtime/holyHammer.state`,
   SHA256 `71ef089ca34b5657f7957df0bb3a0382c042b2b28e3b3703b7903a85f6f7f179`.
   Do not claim that old repair runtime's executable closure is complete.
   Regenerate/qualify affected runtime coverage if needed; the later allocation
   and refreshed engineering images are different, separately identified epochs.
5. **Current donor drift is not archival loss:** three live donor files now
   differ from allocation coverage: `hhDeltaCodecSelftest.sml`,
   `hhDeltaContext.sml`, `hhDeltaStoreSelftest.sml`. All three expected versions
   are retained in the predecessor public archive. `donor-availability-audit.json`
   records current/expected hashes and exact retained locations. The old live-path
   verifier consequently exits 1 (receipt retained as
   `retention-predecessor-live-verifier.log`); this report does not falsely repeat
   the earlier audit's live-tree passing claim. New retained-only verification
   passes for the original expected allocation identities. Donor files were not
   repaired or overwritten.
6. **No new acceptance:** four MeSh feasibility rows, retained public operations,
   unchanged-source main tests and archive integrity are not the new 57-process
   screen, 512 decisions, independent semantic oracle or reference validity.
   Refreshed qualification must explicitly close remaining applicable gaps,
   especially current-runtime R4 coverage, before reuse is credited. No timing
   pass, final certification, task completion or TASK32 authorization is claimed.
