# Phase 3 preflight and anchor derivation

Status date: 2026-09-01. Run P-v12 and Run A-v12 are the only accepted
TASK_10 evidence. Every predecessor is superseded and contributes no row,
result, model, cache, premise list, or mutable support file to these
fresh-empty runs.

## Final source, runtime, and provenance

Both accepted runs bind main commit
`aa669532a0ff8ccb32a3748a73ff8cda38ef2fcc` plus tracked source diff
SHA-256
`2c829ebde7d49e6cf9bd7a5d9961f80fc9aae18080272eea8f749054702dcd26`.
`src/AI/machine_learning` is unchanged. The maintained implementation is
under `src/holyhammer` and `src/holyhammer/tools`; accepted runtime inputs
are immutable copies of tracked files, never implementations under an
ignored work directory.

P-v12's sealed 10,887-file input inventory is
`e8bf287fce2fbd110e04fcb84f3a99608a9ac91cb881bc704858d7fc96701427`.
It contains all 27/27 tracked runtime files, the immutable corpus and
templates, and a complete internal focused-gate support snapshot. Its
runtime-origin inventory is
`481153cfb2f14b547e7d632049bfe5ce1f5402c63d4badfb38b0ec6c3ad058db`.
The final P certificate is
`5785bdac3d5623f68ae980e3a9d089698b9c11b7e5babc90cab9d4e37512c346`.
The production existing-output guard certificate is exactly
`9f761d9f06deb6e3f00f53df095be02d33389e54e11d92b7085225c91cb93575`;
a complete distinct sealed challenger is retained at inventory
`1569e96941ea2ef8bdbd430e36caeb068a9fbf7f258fe5a569d33b6618eae4fc`.

A-v12's sealed 22,098-file input inventory is
`336147f15b76e7f920c287ec0b2721d529498df8a57c78e16e2007966891fe96`.
Its runtime-origin inventory binds all 65/65 tracked runtime files at
`7336eae1ff29d163bf1d0e9ff894955172ebb31f53bc77bda62ace1e71dfabee`;
the theory inventory is
`6f6cdde44670933cc2b0abcaa0a6a8257d3a16c17ea51e4084beeef681cf2506`.
Its internal support inventory is
`2f54d2265f7c828b17e12ab8ef8eb396df86df93342b5690474a0779ea9fed71`;
it snapshots P-v12, mapped smoke-v28, storage-v34, and the exact 27-record
predecessor inventory `b747df6623129d74eaae06c251f8afb592b4b98552f336d8602525574ac5addd`.
External support/history changes after sealing cannot affect verification;
missing or modified internal support fails before mutation.
The canonical Phase 2 gate header and 229-member certificate remain
`d50c414547280480105ea6286e395cc4b4e428885748d866008887c746466b87`
and
`d2b145c9a16710611dcb61acdfc8e0635fd8acc46259e9ac2bddda7ca50c3318`.
The exact mapped historical state is 181 f751 members / 24,353 goals and
48 f258 members / 368 goals, map
`056e9cb65c6792f9d4871ede21dcf182b40bd172c5d2d1ea3dc6d8ddf7ff3f9d`.
Its two closed loaded-state inventories are
`927578faeca4e68c6b4e588d29cef0cbf4b5df6ad4693401555918abc5e0295f`
(f751) and
`65064ffbae3698ccd6f431af2ac817d3b7e4eb8479ab5da49706297c252c3a0c`
(f258). Unknown states and field-wise cross-state mixtures fail closed.

The source makes every stature input explicitly target-scoped over
`Theory.ancestry target @ [target]`: theorem DB rows, user definitions,
type-base updates, and simp deltas are independent of unrelated ambient
theories. Target theorem data uses a bounded one-entry replacement cache
keyed by target and structural inventory, so alternating targets invalidate
the retained model and no obsolete whole inventory remains. Structural goal
hashes use constructor framing, qualified constants and types, de Bruijn
bound variables, explicit free/type variables, and canonical assumptions.
MeSh uses proposition equality, and bounded-best monomorphisation has a
hermetic equivalence/pathological regression.

## Operating envelope and pinned provers

P and A used bounded user-systemd scopes with a 32-core quota,
`MemoryHigh=133143986176` bytes (124 GiB),
`MemoryMax=137438953472` bytes (128 GiB), swap maximum zero, tmpfs scratch,
hard 600-second workers/atoms, atomic durable copy-back, and append-only
resume lineage. P used initially empty private caches. A retained the
required 16 prover-free HOL scheduler workers and limited memory-heavy HOL
atoms to eight kernel advisory-flock slots (64 GiB conservative reservation).
The external-pressure admission formula was
`MemAvailable + scope MemoryCurrent >= 80 GiB`, with a separate 32 GiB
scope-headroom requirement and bounded waits.

| prover | absolute path | version | SHA-256 |
|---|---|---|---|
| E | `/home/lukasz/.local/bin/eprover` | 3.2.5-ho | `3a471eff44535f9ac18f3f80e48fbce7589922d79e493c1baa8545ae449b3ebc` |
| Vampire | `/home/lukasz/.local/bin/vampire` | 5.0.1 | `765c5aa84bf7333e3ed6e7936a5f44eec832777c00ac0ab5ee3b0aadf65c44de` |
| Zipperposition | `/home/lukasz/.local/bin/zipperposition` | 2.1 | `a5962fd8f986ec73cdf2ff80ab5aab7758dd4059464a0d55d57fa2200bd7d7f8` |

Actual successful teardown is: durable copy-back and rehash, durable run
result validation, then accepted tmpfs removal. Independent durable folds
and final certificates run after removal. This order is exercised by fresh,
resume, corrupt-stage, kill-before-commit, and cleanup regressions.

## Run P-v12 schedule and budget

The exact `--sample 500` selection is 48 goals in 33 theories. Schedule TSV
SHA-256 is
`c6a797f0a951f09050f11bbef18f5a74e8b787c41fe0b5a238fd2eb66a20e299`.
All 24 slices are in batch 1 at 30 seconds; one goal is one 24-core wave.

| # | prover | filter | format / type encoding / lambda | facts |
|---:|---|---|---|---:|
| 1 | vampire | knn | fof / legacy | 96 |
| 2 | e | knn | fof / legacy | 128 |
| 3 | zipperposition | knn | fof / legacy | 128 |
| 4 | vampire | knn | fof / legacy | 512 |
| 5 | e | knn | fof / legacy | 512 |
| 6 | vampire | knn | fof / legacy | 32 |
| 7 | zipperposition | knn | fof / legacy | 512 |
| 8 | vampire | knn | fof / legacy | 1024 |
| 9 | vampire | knn | tx0 / mono_native_fool / lifting | 96 |
| 10 | e | knn | tx0- / mono_native_fool / lifting | 128 |
| 11 | zipperposition | knn | th1 / mono_native_higher_fool / keep_lams | 128 |
| 12 | e | knn | th0 / mono_native_higher / keep_lams | 512 |
| 13 | vampire | knn | th0 / mono_native_higher / keep_lams | 512 |
| 14 | e | knn | tx0- / mono_native_fool / combs_and_lifting | 1024 |
| 15 | vampire | knn | tx0 / mono_native_fool / combs | 512 |
| 16 | zipperposition | knn | fof / legacy | 32 |
| 17 | vampire | mesh | fof / legacy | 96 |
| 18 | e | mesh | fof / legacy | 128 |
| 19 | zipperposition | mesh | th1 / mono_native_higher_fool / keep_lams | 128 |
| 20 | vampire | mesh | tx0 / mono_native_fool / lifting | 512 |
| 21 | e | mepo | fof / legacy | 512 |
| 22 | vampire | mepo | fof / legacy | 1024 |
| 23 | e | mash | tx0- / mono_native_fool / lifting | 128 |
| 24 | vampire | mash | fof / legacy | 256 |

## Run P-v12 results

F30 ran from initially empty private state and completed 384/384 cells in
1,090 seconds with zero harness errors. Its run-header, journal, summary,
result, copy-back, volume-result, and cleanup hashes are:

- `8b9b6093e4f083ead809f3b45219474bae4fa911d05a689274c8d74614a15cd5`
- `7131ad85d4a2c75c464b58f05f37a3f7ef361a30cbd7389af47679c742595d0b`
- `1d7ffd9b77870b1b9d0b225982128a184545db7248e7f36be762b43af55ecf18`
- `adeebe7d620b9f7a3b46d999f77d74dd55f6382e75c16a1934d526656564c436`
- `4162f97172c65f47d0e0c5ac7ac2e0be70494a868007d49c4bf1ca8357e805cc`
- `8f2811b0e44cdc22ba2e9d3665ca2636f96184aa2845496d9ce71b2b1f0ea513`
- `98c4108be71404423545fe9e6880d46bbb75c61765818c8fff4601436a1ac68e`

| condition | proved | reconstructed | prover p50 / p90 / max (s) |
|---|---:|---:|---:|
| E knn128 | 9 | 8 | 0.413 / 28.193 / 28.193 |
| E mepo128 | 13 | 11 | 0.127 / 14.410 / 18.353 |
| E mash128 | 13 | 11 | 0.138 / 15.520 / 24.211 |
| E mesh128 | 13 | 11 | 0.156 / 28.216 / 28.239 |
| Vampire knn96 | 15 | 13 | 0.139 / 4.809 / 11.535 |
| Vampire mepo96 | 16 | 14 | 0.177 / 6.343 / 6.902 |
| Vampire mash96 | 16 | 14 | 0.096 / 0.493 / 3.043 |
| Vampire mesh96 | 18 | 15 | 0.178 / 3.113 / 17.184 |

MeSh meets or exceeds every single filter on proved and reconstructed counts
for E/128 and Vampire/96. This is the preflight gate, not the later full
Phase 3 performance gate.

S30-v5 completed all 48 sampled goals and all 24 requested slices per goal
in 2,601 seconds. It proved 26 and reconstructed 22; bounded no-proof and
reconstruction failures are evaluation outcomes, not harness errors. Its
run-header, journal, summary, result, copy-back, volume-result, and cleanup
hashes are:

- `a1b8dbb49d0f9b1ce87b0f9f397f5e41ff21d552334193ce0bb1c64957904855`
- `f0ce257340e4fe5c4f5313e488ce309c1980b63549cd8e8f60a7be127de0aef1`
- `d3203c097206287c0013efb11048e00d313981244cdf2fe50bf3449926d2585a`
- `8c9c1f4ab1e58be73eb6e3040f6dc3372c4266faa7d97a9287a9e5ba05559173`
- `10fc905e9e89816c113ebcfcaa1fc5e70664b3f50bf610d75e330d4745954b6d`
- `6f00c297f2ad7c24723ef4b22382e112c03d64976247fe6ebaaaf06eb3a0af3e`
- `552f10245e37819c46d3887f0f0b83b3af65e0d7ba8b825a60a08b4670103ed7`

The deterministic durable volume fold discovers exports through validated
experiment metadata and rejects duplicate files, unknown filters, and gaps.
The F30 inventory is
`c7b1e45d746fdf3728d24bb670f73fa6af4ca53c3aef57baddf95de6ce0498ba`
(384 files); S30-v5 is
`647dadc879c5537797360a5abe475211c93ca2e3947485de4b12abf4a2b9f5c2`
(792 files).

| source | filter | exports | bytes |
|---|---|---:|---:|
| F30 | knn | 96 | 11,638,468 |
| F30 | mepo | 96 | 11,922,038 |
| F30 | mash | 96 | 11,163,887 |
| F30 | mesh | 96 | 11,388,266 |
| S30-v5 | knn | 528 | 229,964,568 |
| S30-v5 | mepo | 66 | 52,481,763 |
| S30-v5 | mash | 66 | 17,823,852 |
| S30-v5 | mesh | 132 | 31,212,269 |

Source and durable trees were byte-identical. Durable results were validated
before tmpfs removal;
volume folds and final certificates then consumed durable files only.

### Timing and context probes

The probe covers 24 schedule rows, 192 ranking rows, 33 target contexts, and
33 cleanup rows. Envelope, timing, result, and cleanup hashes are
`1a4d70ff5359db84b67c0e3010243784b563103ec0141f239b9e839a78baa809`,
`a12b45366243bd1ef54e3794a9a06d08f43927b15b12b10ce582f58f79d7dbf2`,
`6a8dbbd15938a92a6d2380f0a70c4e4b74c1919765ae9558945810615c0c6112`,
and
`ea3d5d1efe218d6ea4abea53ecbbed691a8e46195fb670d04c8f4fb310389952`.
Observed P peak memory was 39,459,356,672 bytes, with zero swap.

| filter | rows | mean | p50 | p90 | max | total (s) |
|---|---:|---:|---:|---:|---:|---:|
| knn | 48 | 0.389 | 0.365 | 0.568 | 0.918 | 18.692 |
| mepo | 48 | 0.324 | 0.234 | 0.548 | 2.492 | 15.575 |
| mash | 48 | 0.301 | 0.297 | 0.433 | 0.573 | 14.441 |
| mesh | 48 | 1.127 | 1.070 | 1.553 | 1.827 | 54.119 |

| context stage | rows | mean | p50 | p90 | max | total (s) |
|---|---:|---:|---:|---:|---:|---:|
| theory load | 33 | 1.850 | 0.780 | 4.045 | 7.943 | 61.046 |
| target thmdata | 33 | 3.884 | 4.172 | 5.435 | 7.346 | 128.158 |
| NB + MePo context | 33 | 1.445 | 1.293 | 2.246 | 4.119 | 47.696 |
| cleanup | 33 | 0.000000364 | 0 | 0.000001 | 0.000001 | 0.000012 |

## Run A-v12 derivation and result

Baseline profiles 1--8 run in the exact mapped gate state. Profiles 9--16
use genuine f751 Phase 2 scheduler/exporter behavior with provenance-bound
ranking journals. Current builds its own target-specific model and rankings;
it rejects every baseline model/ranking/premise environment. The independently
derived sides compare premises, profile descriptors, normalized argv,
request keys, and canonical rows.

Current first-eight traversal uses per-theory checkpoint chains in exact
`DB.theorems` creation order. A target model is built once before traversal.
Each atom keeps all eight profiles for a goal together, targets 420 seconds,
and retains the hard 600-second bound. Receipts bind prior/next heap, range,
DB order, model, goal, pool, ranking, row, source, object, runtime, and run
digests. Fold rejects gaps, overlap, branching, duplicates, wrong order,
mixed models, stale/corrupt receipts, and baseline/current cross-feed.
Obsolete heaps and atom payloads are pruned after rehashed durable commit.

The retained final-source storage gate is v34. Its evidence, equivalence,
profile-equivalence, checkpoint, reservation, and cleanup certificates are
respectively
`1ad32d58e21b6b8977db99b9d7194da6d276d67de6776d65e3d805c18cb22a9c`,
`295aacedb619f7f7cb4ba7ae473bc01d2186f19ecfd5ba2df5ca736d33135e97`,
`9cafdd0b7632a7ae5a50ed6d96b9a6bff5f33f50a122d6a9aa20b221852282a2`,
`e37c8fd30bb231d3cc33274f5416066b3655d27d5eff30668bc35ac5796f0574`,
`9ed983087cf232a82d7889ed5feec0b00c6c7df647c7d006ad564ab743a91970`,
and
`b40fe722bd8da13fdbe89c6ed532b6d8f8eed70d08d2ab1f35d09440c66e04bd`.

The retained mapped integration smoke is v28, input seal
`09db202d112ad8b2df8914987c4713562ef5c041a6b1e98e51999188cae186a4`.
It covers complete f751/f258 production paths, including gh224a (54 goals),
gh225a (2), and a 368-goal unequal tail: five members, 426 goals, 6,816 rows,
426 rankings, five chains, and seven atoms. Run, result, baseline, integration,
first8, resume, stale, corrupt, and cleanup hashes are:

- `87996adb1219ae51bfe9a232d63e8f7214e1774322de9777c2578d378492fb65`
- `a934f00aed0e9f30147d08c1a00d54f498444fc50f795baff0b78bf954068bc9`
- `9a6f7ccc070ace0268cdd38cc152b437e910ae3be3e9d4f9ae9d78c7a5bc3562`
- `2cea8d160a6b3197362206a8f35cf3e97621ae4aee762837350664fd451827a7`
- `59e563af0213e126e1c6e00554859e5a3be9c2d6c66d1488661fe379a9c5a121`
- `ca21937cb8c5ab9fd558058e9f165b2e5706f5e44b1532a614fb9259d544aca9`
- `0825acfba446d206bebc7f1e6a4c3ac524f26c7f7f7d03e37823e06a46bf7508`
- `b029007ea963f020c8aa570ed2b1ea560451f55682c28b334b4696bf139a1394`
- `618a946c5cb3f8d6c76deeb4ebe23fb54a821d6faa8af927301ef3b87ae7e9a4`

A-v12 ran from 2026-09-01T14:58:30Z to 2026-09-01T19:08:37Z
(15,007 wall seconds). Run header is
`c51fae74ad1ad831b1c6012c6135cba0044307d6f123174518119a77a485f016`;
baseline validation is
`249d94daedbb1148c2a5fae793ea9645bf28a426b298c6aefebbafd307d25ba1`;
result is
`934b69a7004d91ea639e4ccd25ca5ea7e3b52fb397a963c31676f032cf9086eb`.

Independent fold
`8b2504def61b2395c59870fa600e2d5ea2986e3824fee0263194ba3aa554757a`
validated:

- exactly 229 canonical members, 24,721 goals, 16 slices, and 395,536 rows
  on each side;
- 197,768 historical first-eight rows, with premise, request-key,
  internal-key, and historical prover-spawn counters all zero;
- zero current row mismatches, binding mismatches, and prover spawns;
- 229 gap-free checkpoint chains, 348 receipts/parts, and 24,721 independent
  ranking journals;
- zero partials, failure archives, nonempty mismatch journals, infrastructure
  retries, and computation retries;
- canonical inventory/body digest
  `1a519b8753270358747e9a75075f8d763d942f01d33f199e682a2022b59fe196`,
  canonical sorted body
  `424c40478df3fe96dfca9afc0d5db016a9c0c5126b37e2ecf98f93af0213982d`,
  and selected-premise binding
  `39f0e65f2d726690c709ab36a4d71b571692c08c120ff25f63e6046a52698173`.

Baseline and current model-binding inventories both happened to be
`dd43c86ad38813340ce39262df5c4e953c15c62d40e189e0200e6b3985bff9a5`.
This observed equality is not an input requirement; current derivation never
consumes the baseline model or ranking.

Exact durable-only resume is
`122de9a4ad3ad50d3df2ad3af4eeeccd476ff6fe98027f46da6c90e73ca9c9f9`.
Cleanup
`41db5c3623b13dd0e6059d3ed8b16f6cda51a73831c81bd19834ed0c7245f018`
proves the accepted state root absent before resume. The final-run certificate
is
`4a9f965a6571843a1b36abda51aa973e531ae20ecc42e68eaa9b0e10cf653660`.

A complete distinct challenger is retained at input inventory
`c801c9b0df8def17ef479ac3b496b8cc262e2857befcdacd0d61877ad392f97b`
and tuple header
`b526c74e159345cd5d2ee863475a4c5d031c2f02450f615512fa89ff37319043`.
Both seals were rehashed. Production verification emitted exactly
`task10 tuple mismatch: sealed input does not match accepted run header`
and exited 78. Cross-tuple certificate
`68bda5b156a33ddac3e23643b80cac16394a317195e2679fc374c8d230789c15`
proves the accepted 82,823-file / 18,955,837,315-byte tree, invocation log,
and absent state tree unchanged; its tree digest is
`68a510d49b68836da7de5f0ae993666d0423146bee9b6660bc10d8a2c8b35f6d`.
Final acceptance
`3ddeed2ae8219688e5a59ef66e23c24b5b78aae07beecaf9356fae2e9e3e8313`
rehashes and binds the supplied final-run and cross-tuple certificates and
proves its accepted final-certificate field equals the supplied certificate.

A-v12 peak memory was 106,187,804,672 bytes, with zero swap, high/max events,
OOMs, or OOM kills. All 577 flock acquisitions had matching releases;
maximum concurrency was eight. There were 18 recovered admission waits,
maximum 10 seconds; minimum external availability was 92,578,144 KiB and
minimum scope headroom 34,422,173,696 bytes. There were zero infrastructure
or computation retries; one expected bounded baseline worker recycle was
accepted only after its complete replacement attempt.

## Superseded evidence and final validation

The retained history inventory is
`d8e0e6e1481ed103ee28c7cd708a2fcc22191969005ce18093b9b17553d22aaa`.
It completely inventories 30 retained compact files. The immutable A-v12
predecessor snapshot contains the 27 records that existed when its tuple was
sealed, at
`b747df6623129d74eaae06c251f8afb592b4b98552f336d8602525574ac5addd`.
The external history additionally records A-v11's offline-verifier rejection
and the proactive A-v12-era cleanup manifest/completion. Nested bundles cover
P-v1's volume-fold rejection, P-v2's post-run-stage rejection, and the
A21--A24 compact rejection records. The P-v7/A-v9 cleanup manifest is
`0c147aa0b0263aaea07c65686250a95289b633c542d3677d65d0fca6af831792`;
it removed exactly ten certified paths, 87,651 files, and 20,188,148,367
bytes. The earlier P-v4/A-v6 cleanup record is
`4c6ab6a6138b354721b7e45c1f41e7b2a39b1da9d5919ffdad54048e9889188c`.
This is not a claim that every old A8--A26 or P iteration has its own retained
certificate. Other raw diagnostics were intentionally discarded and cannot
feed fresh-empty output. The proactive cleanup manifest
`af9d166677c7e099b6f24815abff7a917adadf7764c31942e15849b51a9e4420`
removed 104 superseded roots (129,582,469,120 allocated bytes) without
changing any accepted seal; its completion certificate is
`58b640d55586c8be7d40f2cabd8e9c23c249fd60a9fb54d4fb6b82eba1ad3c78`.

The production existing-output guards run before host-memory checks, input
boundary/admission logs, initialization, directory creation, or any mutation.
A distinct tuple returns the stable exit-78 diagnostic while same-tuple
resume proceeds to full fail-closed verification. Missing, corrupt, same,
wrong-diagnostic, unrelated-nonzero, trace-order, and before/after tree/state
cases are covered. P has the analogous ordering and gate.

On the final accepted source:

- target-scope, bounded-cache, goal-structure, MeSh proposition-equality,
  and monomorph equivalence/pathological HolyHammer regressions pass;
- runtime inventory, nonempty provenance, self-contained focused/integration
  support, mapped-state,
  scheduler-digest, large streamed inventory, checkpoint/storage, unequal
  tail, exact resume, stale/corrupt/cross-feed, flock/memory/OOM, teardown,
  tuple-guard, fold-schema, cross-certificate, and final-acceptance tests pass;
- all new shell scripts pass `bash -n`, and long new script lines were wrapped;
- `tools/h4pedant/h4pedant`, `git diff --check`, runtime byte-identity, the
  hermetic HolyHammer selftest, and
  `bin/build -t --seq=tools/sequences/upto-parallel` pass;
- `git diff -- src/AI/machine_learning` is empty;
- all accepted P-v12, A-v12, smoke-v28, and storage-v34 tmpfs roots are absent.

TASK_10's P and A acceptance criteria are therefore evidenced. The sampled
preflight deliberately makes no claim about the later full Phase 3
performance gate.
