# Phase 2 schedule measurements

Status: TASK_11 preflight P, TASK_12 S30-v2-fresh, the TASK_13 gate, K, the
paired anchor derivation, legacy-source audit, and final checks are complete.
The gate passes the overall and HO numeric thresholds, and Phase 2 passes all
seven exit criteria.

## TASK_12 full-corpus S30-v2-fresh

### Run header and operating envelope

The accepted schema-3 experiment is `phase2-s30-v2-fresh`, created on
`ip-172-31-20-100` at Wed Aug 05 16:57:52 2026.  Its header pins HOL commit
`f25871c404016d4368a0927ba0a868860fc82c70`, `sample = 1`, and the frozen
253-theory, 24,721-goal corpus (frozen manifest SHA-256
`0b25b9e13eadd76c37958d348d19a10c55fdc89bbcf24efaec6f21ed4f80f9d7`).
The only condition is `s30-v2-fresh`: chainy, `knn1024`,
`Sched {slices = 8, cores = 8, max_proofs = 4}`, 30 seconds, E/Vampire/
Zipperposition, with reconstruction enabled.  The exact prover triples are:

| prover | path | version | SHA-256 |
|---|---|---|---|
| E | `/home/lukasz/.local/bin/eprover` | 3.2.5-ho | `3a471eff44535f9ac18f3f80e48fbce7589922d79e493c1baa8545ae449b3ebc` |
| Vampire | `/home/lukasz/.local/bin/vampire` | 5.0.1 | `765c5aa84bf7333e3ed6e7936a5f44eec832777c00ac0ab5ee3b0aadf65c44de` |
| Zipperposition | `/home/lukasz/.local/bin/zipperposition` | 2.1 | `a5962fd8f986ec73cdf2ff80ab5aab7758dd4059464a0d55d57fa2200bd7d7f8` |

The supervisor verified the commit, frozen corpus, Phase 1 source journal,
prover binaries, driver, and legacy-path source hashes before starting.  It
ran four 8-core cells in a 32-core cgroup with `MemoryHigh=124G`
(`133143986176` bytes), `MemoryMax=128G`, no swap, and ten-minute worker
recycling.  State, caches, and prover scratch were isolated on tmpfs; the
experiment cache was absent initially (`initial_cache_files = 0`).  The
largest peak seen by the hourly cgroup monitor was 71,756,419,072 bytes
(66.83 GiB), below the soft limit.  The completed cache contained 196,215
files.

The supervisor ran from 2026-08-05 16:57:33 UTC through
2026-08-07 22:24:09 UTC: 192,396 seconds (53 h 26 min 36 s) wall time and
4,481,350.124052 seconds (1,244 h 49 min 10.124 s) accounted CPU time, or
23.29 CPUs on average.  There are no CPU-accounting gaps.

### Accepted results

The HO scope below is the journal-v3 subset defined directly by Boolean
`ho = true`; it is not a theory-name approximation.

| scope | goals | attempted | proved | proved % | reconstructed | reconstructed % |
|---|---:|---:|---:|---:|---:|---:|
| all | 24,721 | 24,721 | 12,522 | 50.65 | 10,806 | 43.71 |
| journal-v3 HO | 9,696 | 9,696 | 4,163 | 42.94 | 3,320 | 34.24 |
| non-HO | 15,025 | 15,025 | 8,359 | 55.63 | 7,486 | 49.82 |

The overall prover-time distribution is p50 30.98 s, p90 32.24 s, and max
58.91 s.  Independently folding the raw journals reproduces every count in
`summary.json` and `report.md`.

The historical S30-v2 result remains a separate fixed comparison, not the
same-commit Phase 2 gate baseline:

| result | proved | reconstructed | delta vs historical |
|---|---:|---:|---:|
| historical S30-v2 | 12,531 | 10,797 | fixed reference |
| S30-v2-fresh | 12,522 | 10,806 | -9 proved, +9 reconstructed |

### Full Phase 1 anchor audit

The audit applied the TASK_11 method to every goal and all eight legacy
slices.  It normalized each full 30-second prover argv and keyed the premise
prefix and encoding by `(goal_id, prover, filter, nfacts, format, type_enc,
lam_trans, extra_opts)`.  The Phase 1 and fresh TSVs each contain 197,768
rows (24,721 goals times eight slices), cover 24,721 distinct goal IDs, and
contain each frozen slice profile exactly once per goal.  Both TSVs have
SHA-256
`6973a9241be97aee6c3aa6cc39b0ed17232d2ecd16efe1c56e8947ad343bea24`;
`cmp` succeeds and the diff is empty (SHA-256
`e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`).
Thus S30-v2-fresh is command- and premise-prefix-equivalent to Phase 1's
S30-v2 under the frozen anchor rule.

### Completion, durability, and incidents

Independent validation found 24,721 newline-complete JSON cells, 24,721
unique goal IDs, and 229 journal files, matching all non-empty theories in
the 253-theory manifest.  Every cell has the requested condition and engine
parameters, a Boolean `ho`, and exactly eight legacy FOF slices.  Final cell
statuses are 12,522 `Theorem`, 11,046 `Timeout`, 1,142 `ResourceOut`, and 11
`GaveUp`; no slice is `RunFailure`, `LoadFailure`, or `Error`.  Of the ATP
proofs, 1,716 failed reconstruction, accounting exactly for the difference
between the proved and reconstructed totals.

The source and durable-copy journals have the same aggregate digest
`19b95230d0a0cff88caf4a25c3a8f62a04465ebc64aa3ef5286d84893801b2c6`.
All 229 journal files compare byte-for-byte, as do `run.json`,
`summary.json`, `report.md`, and `task12-envelope.json`.  The completed
systemd service reports success with exit status 0 and no restarts, and the
hourly monitor timer was stopped after observing completion.

There were no run crashes, wedges, worker failures, service restarts, or
manual resumptions; `incidents` and `cpu_accounting_gaps` are empty.  The
planned ten-minute boundary fired 1,181 times, and every boundary resumed
from the durable journal normally; 1,435 worker starts produced 254 normal
theory-process completions and zero failures.  One monitoring-only setup
record at 2026-08-05 18:56:54 UTC is retained as invalid because `rg` was
missing from the timer's PATH.  The monitor was corrected before its first
scheduled hourly snapshot and then produced 53 valid records, with no
benchmark effect.

The raw accepted evidence is under `src/holyhammer/eval/`:
`phase2-s30-v2-fresh`, `phase2-task12-s30v2-durable-copy`, the two
`phase2-task12-s30v2-anchor-audit-*.tsv` files and empty diff,
`phase2-task12-s30v2-run.log`, and
`phase2-task12-hourly-monitor.jsonl`.

## Protocol

P used the frozen 253-theory, 24,721-goal corpus and deterministic
`sample = 500` selection (48 goals).  Both conditions used the chainy regime,
`knn1024`, a 30-second wall budget, reconstruction, and `max_proofs = 4`:

| condition | engine | slices | cores | waves |
|---|---|---:|---:|---:|
| S30-v2-fresh | `Sched` | 8 | 8 | 1 |
| S30-v3 | `Sched` | 16 | 16 | 1 |

Every table row has `slice_size = 1`.  `hhSlice.slice_budget` therefore gives
`1 * 30 / ceil(slices / cores) = 30` seconds to every slice in both
conditions.  The `hhSlice` golden selftest fixes the v3 order as the eight
Phase 1 rows followed by these eight Phase 2 rows:

1. Vampire TX0 / `mono_native_fool` / lifting / 96
2. E TX0- / `mono_native_fool` / lifting / 128
3. Zipperposition TH1 / `mono_native_higher_fool` / keep-lams / 128
4. E TH0 / `mono_native_higher` / keep-lams / 512
5. Vampire TH0 / `mono_native_higher` / keep-lams / 512
6. E TX0- / `mono_native_fool` / combs-and-lifting / 1024
7. Vampire TX0 / `mono_native_fool` / combs / 512
8. Zipperposition FOF / legacy / 32

The last row is an additional legacy-format row, so v3 has seven, not eight,
non-FOF slices per goal.

## Run envelope and headers

The host was `ip-172-31-20-100`, with 32 processors, 247 GiB RAM, and no
swap.  The runs were placed in user-systemd services with
`CPUQuota=3200%`, `MemoryHigh=124G` (`133143986176` bytes),
`MemoryMax=128G`, `MemorySwapMax=0`, and `TasksMax=1280`.  Baseline theory
workers used a ten-minute TERM/120-second-KILL recycle boundary.  The gate's
recovery history and its bounded worker-lifetime changes are recorded below.
State and caches were initially absent and isolated below `/run/user/1003`,
a tmpfs; experiment journals remained under `src/holyhammer/eval/`.

The supervisor checked the absolute path, version, and SHA-256 of every
binary before starting:

| prover | path | version | SHA-256 |
|---|---|---|---|
| E | `/home/lukasz/.local/bin/eprover` | 3.2.5-ho | `3a471eff44535f9ac18f3f80e48fbce7589922d79e493c1baa8545ae449b3ebc` |
| Vampire | `/home/lukasz/.local/bin/vampire` | 5.0.1 | `765c5aa84bf7333e3ed6e7936a5f44eec832777c00ac0ab5ee3b0aadf65c44de` |
| Zipperposition | `/home/lukasz/.local/bin/zipperposition` | 2.1 | `a5962fd8f986ec73cdf2ff80ab5aab7758dd4059464a0d55d57fa2200bd7d7f8` |

Both schema-3 manifests name HOL commit
`8f161f1ff8f7148b98a05f9d7182e6b3e4268bae`, `sample = 500`, the same
ordered corpus, and the triples above.  The accepted headers are:

| experiment | header date | condition |
|---|---|---|
| `phase2-preflight-p-v2-fixed` | Wed Aug 05 12:01:17 2026 | `p-s30-v2-fresh` |
| `phase2-preflight-p-v3-final` | Wed Aug 05 14:02:19 2026 | `p-s30-v3` |

The v2 service used four isolated 8-core state directories.  It started and
completed 254 theory processes (the seed plus the full 253-theory manifest)
without recycling.  The final v3 service used two isolated 16-core states
and started/completed 34 processes (a seed plus the 33 theories containing
the deterministic sample), also without recycling.  The v3 manifest was
consolidated against the same full frozen corpus.  A prior diagnostic run
exercised the recycle path at exactly ten minutes; the final performance fix
made that recovery unnecessary.

The accepted v3 runtime source was pinned by SHA-256, including:

- `hhLamTrans.sml`: `c702e0c868bab3566db274da8ae58565d80385910e1b9c0f972b6e9c49186eaf`
- `hhMonomorph.sml`: `39e9226fca7b822f0cd0bae10b5783c0680af0c60ab1af623e0b3cff177d4a6e`
- `hhTptpProblem.sml`: `cb51a1f7baa7c6034d48de12083390969c114ee85c0c36588b2d6f2c26174ab4`
- `hhProblemGen.sml`: `fdfaa0e0c9747586d92db62b47468a61805529d3992be1ebcb873b4c6d6e75bf`
- `hhSchedule.sml`: `81ec609807ebcf5dfd752b39a1165669a5f00a9ca1a6def773d5824225bd97af`

The v2 run preceded fixes confined to the new exporter and a semantically
transparent per-goal premise-object memo.  The legacy exporter, slice table,
selector, commands, and fact prefixes were unchanged; the artifact-level
anchor audit below also checks the resulting comparison keys.

## Accepted results

| condition | goals | proved | reconstructed | HO proved | HO reconstructed | p50 | p90 | max |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| S30-v2-fresh | 48 | 23 | 21 | 5/18 | 5/18 | 30.67 | 31.31 | 32.34 |
| S30-v3 | 48 | 24 | 21 | 6/18 | 5/18 | 31.81 | 33.00 | 34.05 |

All v3 cells contain a Boolean `ho` field: 18 are `true` and 30 are `false`.
`report.md` renders both HO and non-HO subset rows.  All 48 v3 cells ran all
16 slices; stop reasons were 43 `Timeout` and 5 `MaxProofs`.

The 336 non-FOF attempts were all fresh (`cached = false`) and had these
parsed outcomes: 30 `ContradictoryAxioms`, 9 `CounterSatisfiable`, 82
`GaveUp`, 42 `ResourceOut`, 26 `Theorem`, and 147 `Timeout`.  None was
`RunFailure`, `LoadFailure`, or `Error`.  Thus every new-format row exported,
spawned, and returned a recognized prover status at sample scale.  The
contradictory/counter-satisfiable results are prover SZS answers, not parser
failures; they should be monitored in the full gate but do not indicate a
harness anomaly.

The v2 and v3 journals contain exactly 48 unique cells with 8 and 16 slices
respectively.  Their aggregate journal digests (sorted per-file SHA-256 rows,
then SHA-256 again) are:

- v2: `e644629d680bb2449497d33c9a0e2f426d9ab01d86a3827a55c875c0a6cc8015`
- v3: `2250dd0c5fb7dc85fc58ecf550a36385be77af973297c4bbc6178ca5a3a9924b`

The isolated caches contain 384 v2 and 768 v3 result files.  A read-only host
check after completion found the final service inactive and no surviving E,
Vampire, Zipperposition, or evaluation-worker process.

## Mechanical anchor audit

For every sampled goal, the audit selected the eight v2 FOF rows and the
matching eight v3 anchor rows (all FOF rows except the appended
Zipperposition/32 row).  It normalized each effective command to the pinned
prover executable placeholder and full 30-second argv, and keyed the premise
prefix by `(goal_id, prover, filter, nfacts)`.  Both sorted TSVs contain 384
rows and have identical SHA-256:

`87ee61b068942f57a20abfa4b1be2f46de72b5fe17782b3ab9859b4e4cf7ecaf`

Their `diff -u` is empty (SHA-256 of the empty diff:
`e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`).
The source selftest independently fixes the unrotated first-eight order and
checks command equality for all eight anchors.  Journal slice arrays record
completion order, so the TSV comparison deliberately sorts by the stable
slice key rather than treating array position as schedule order.

## Defects found and corrected

Preflight P did its intended job.  Invalid attempts are retained only as
ignored diagnostic artifacts; none contributed cache entries to the final
run.

1. The first v3 attempt left a lambda in first-order output.  Lambda
   traversal was made context-sensitive, nested binders were handled, and
   residual-lambda diagnostics/tests were added.
2. Real new-format smoke then exposed incomplete symbol/type declarations,
   application arities, FOOL Boolean/equality handling, and THF type syntax.
   The exporter now emits typed applications/values, legal proxies, opaque
   monomorphic THF ground sorts, and THF `@` applications.
3. `bag.BAG_DIFF_UNION_eliminate` exposed an illegal `_24ite...` TH1 atom for
   partially applied conditionals.  Such terms now use declared
   `pxy.ite...` symbols; the exact bag cell parses normally.
4. `binary_ieee.float_to_real_eq` initially crossed the ten-minute recycle
   boundary without a checkpoint.  Bounded monomorphization now caps generic
   substitution search, helper instances are generated from helpers alone
   over the already-monomorphized main ground pool, and identical premise
   prefixes are materialized once per goal.  The exact binary cell then
   completed in 109.79 seconds with seven normal new-format outcomes.
5. The first completed-artifact verifier counted all eight appended rows as
   non-FOF.  Correcting the expected count from 384 to 336 made the complete
   schema/cache/anchor verification pass; this was a verifier-only error and
   did not invalidate the experiment data.

## Verification and artifacts

The final source passes:

- HolyHammer `selftest.exe`, including exporter goldens, all eight anchor
  command checks, scheduler/cache tests, and the new lambda/type/proxy tests;
- `bin/build -t --seq=tools/sequences/upto-parallel` with
  `HOL4_HAMMER_DIR` isolated under `/tmp`;
- completed-artifact validation for row counts, schema, `ho`, slice counts,
  new-format statuses, run-header pins, cache writes, and anchor equality.

Raw ignored evidence is under `src/holyhammer/eval/`, principally
`phase2-preflight-p-v2-fixed`, `phase2-preflight-p-v3-final`, the two anchor
TSVs/diff, and `phase2-preflight-p-run.log`.  This report is the durable
version-controlled evidence scaffold for later S30-v2-fresh, S30-v3, and K
gate runs.

## TASK_13 full-corpus S30-v3 gate

The resumable full-corpus run started at 06:50:01 UTC on 8 August 2026.
Its verified schema-3 header records commit
`f25871c404016d4368a0927ba0a868860fc82c70`, experiment
`phase2-s30-v3`, and frozen-manifest digest
`0b25b9e13eadd76c37958d348d19a10c55fdc89bbcf24efaec6f21ed4f80f9d7`.
The corpus is exactly 24,721 goals from 253 theories.

The fixed historical references remain separate from the same-commit gate.
S30-v2 is 12,531 proved / 10,797 reconstructed.
B30 is 9,507 proved / 8,050 reconstructed.  Neither historical number is a
substitute for the S30-v2-fresh comparison.

The completed journal fold gives the following same-commit result:

| subset | run | goals | proved | reconstructed | delta vs fresh |
|---|---|---:|---:|---:|---:|
| all | S30-v2-fresh | 24,721 | 12,522 | 10,806 | reference |
| all | S30-v3 | 24,721 | 13,198 | 11,155 | +676 / +349 |
| HO (`ho = true`) | S30-v2-fresh | 9,696 | 4,163 | 3,320 | reference |
| HO (`ho = true`) | S30-v3 | 9,696 | 4,538 | 3,485 | +375 / +165 |

Thus S30-v3 passes the overall non-regression thresholds and strictly
passes both HO thresholds.  Against the separate historical S30-v2 result,
it is +667 proved / +358 reconstructed; against historical B30 it is
+3,691 / +3,105.  The machine-readable report evidence is:

```text
TASK13_GATE_COUNTS=24721,13198,11155,9696,4538,3485
TASK13_BASELINE_COUNTS=24721,12522,10806,9696,4163,3320
TASK13_TIMING_SECONDS=528616,9123460.265773
```

The accepted envelope closes at 09:40:17 UTC on 14 August 2026.  It records
528,616 seconds (6 d 2 h 50 min 16 s) wall time and 9,123,460.265773
accounted CPU seconds (2,534 h 17 min 40.266 s), averaging 17.2591 CPUs.
All controlled-boundary CPU usage is recovered in the incident ledger,
including the exact 46.642925-second post-stop correction.

The condition is `s30-v3`: `chainy`, `knn1024`, reconstruction enabled,
and `Sched {slices = 16, cores = 16, max_proofs = 4}` with a 30-second
slice timeout.  Every gate cell is checked against the exact 16-profile
multiset accepted by preflight P.  The pinned prover executables and
reported versions are:

This is an equal-wall-time, deliberately unequal-CPU non-regression gate,
not an equal-CPU comparison.  It is valid because slices 1–8 are exact
copies of S30-v2-fresh attempts and each retains the full 30-second timeout;
slices 9--16 supply additional portfolio CPU but cannot shorten an anchor.

- E 3.2.5-ho, SHA-256
  `3a471eff44535f9ac18f3f80e48fbce7589922d79e493c1baa8545ae449b3ebc`;
- Vampire 5.0.1, SHA-256
  `765c5aa84bf7333e3ed6e7936a5f44eec832777c00ac0ab5ee3b0aadf65c44de`;
- Zipperposition 2.1, SHA-256
  `a5962fd8f986ec73cdf2ff80ab5aab7758dd4059464a0d55d57fa2200bd7d7f8`.

The run uses two independently supervised 16-core worker cells and a fresh
isolated cache under `/run/user/1003/holyhammer-task13-s30-v3`.  The initial
cache-file count is zero.  The gate began with ten-minute worker recycling.
After an OOM interruption, it resumed from the unchanged durable journal and
private cache with five-minute lifetimes.  An hourly stall alert later showed
that two partially completed theories could not traverse their durable rows
and reach their next cell within five minutes.  The controlled recovery kept
five minutes before a theory's first durable row and allowed twenty minutes
thereafter.  These changes affect only the outer HOL worker lifetime; the
verified 16-slice cells, 30-second timeout, inputs, and cache keys are
unchanged.  The service envelope is 32 CPUs,
`MemoryHigh=124G`, `MemoryMax=128G`, no swap, and a 1,280-task limit.  Raw
journals are appended directly under the durable workspace experiment;
only prover cache, problem, and heap scratch live on tmpfs.  Finalization also
creates and byte-checks a second durable evidence copy.

The gate recovery ledger preserves CPU accounting and benchmark validity:

1. At 2026-08-12 03:03 UTC, systemd OOM-killed the service while two long
   theory workers were concurrent.  Its completion record reports
   6,774,062.584937 CPU seconds and an 81,721,876,480-byte memory peak.  At
   04:07 UTC the service resumed the unchanged journal and private cache;
   the supervisor reconciled 13,885.557069 uncheckpointed CPU seconds before
   shortening the outer worker lifetime from ten to five minutes.
2. The 2026-08-13 02:01 UTC hourly observation found 21,221 durable rows but
   no write for 2,439 seconds.  Both workers were repeatedly restarting
   partial theories before reaching another journal row.  A controlled stop
   at 02:07 UTC recorded 965,620.071 CPU seconds for that invocation, of
   which 14,454.322854 had not yet been checkpointed.  The service resumed
   with the five/twenty-minute policy described above.  Every incident entry
   states that gate-cell semantics were unchanged.
3. The 2026-08-11 00:00 UTC observation exposed retry rows for three
   `cv_std` goals whose cached TH1 Zipperposition slice was `RunFailure`.
   An initially over-strict repair treated that constituent-slice result as
   invalid even though the completed schedule cells' top-level results were
   two `Theorem` values and one `Timeout`.  This caused needless reruns and
   produced a 16-entry incident ledger, including one synthetic top-level
   `LoadFailure` after OOM recovery.  The corrected rule is the evaluator's
   own completion rule: top-level `RunFailure`, `LoadFailure`, and `Error`
   rows remain retryable and excluded, while a unique terminal schedule row
   retains its constituent results verbatim.  The final journal therefore
   discloses the three inner TH1 failures; it relabels none of them.  Before
   reporting, the supervisor compacts every journal and reruns only missing
   top-level cells until all 24,721 unique terminal rows are present.
   The 03:01 alert supplied the evidence for that correction.  A controlled
   verifier-only reload at 03:08 UTC recorded 31,452.021 CPU seconds and an
   11,478,011,904-byte peak, then resumed the unchanged journal and cache.
4. After 06:09 UTC on 13 August, both gate branches and the persistent
   hourly timer stopped advancing until 11:05 UTC.  At recovery, the user
   manager logged an OOM kill in a separate tmux scope; the gate cgroup's
   memory-event counters remained zero for OOM and OOM kills.  The gate and
   timer resumed automatically after the observed 17,812-second external
   availability pause.  Five hourly observations were missed, but none ran
   more frequently than hourly.  The benchmark journal, cache, and cell
   semantics were unchanged; wall time includes the pause while cgroup CPU
   accounting records only consumed CPU.
5. The 22:01 UTC observation found that `satTheory` lacks `combinTheory` in
   its ancestry: 24 cells therefore ended in top-level `Error`, followed by
   one synthetic load-failure row.  The 01:00 UTC observation found the same
   condition for all eight `marker` cells, and the pool's 01:09 UTC boundary
   retained the same diagnostic for all three `num` cells.  Those rows and
   their synthetic load failures were compacted and retained in the incident
   ledger.  The worker setup was generalized to
   load `combinTheory` after the target theory without opening its syntax;
   this supplies constants required by the already accepted combinator
   slices while leaving the target theory and gate condition unchanged.
   Post-pool repair launches every incomplete theory in a separate worker,
   so the 24 `sat`, eight `marker`, and three `num` cells are accepted only
   if they produce unique terminal 16-profile rows under that corrected
   ancestry.  The K replay worker uses the same ancestry setup before its
   exact-cache check.
6. The pool itself ended at 01:09 UTC on 14 August with 24,682 terminal
   rows.  Final repair then exposed 39 goals in 36 auxiliary theories whose
   UI files live below source-local `.hol/objs` directories rather than the
   default heap path.  The direct repair worker's plain `load` therefore
   raised an interactive exception but returned process status zero, and a
   separate `wc -l` aggregation bug counted its own `total` row, reporting
   49,364 instead of 24,682.  After eight bounded repair passes the service
   exited at 02:03 UTC.  Per the hourly-only observation policy, the 03:01
   snapshot detected the failure.  Recovery reuses `hhEval.write_evalscript`
   solely as the evaluator's authoritative source-directory resolver, then
   removes the locator and runs the unchanged direct gate cell from that
   directory; journal rows are now counted from concatenated content once.
   The failed invocation recorded 1,169,261.97238 CPU seconds, including
   5,689.473565 seconds recovered after the last checkpoint, and a
   60,662,243,328-byte peak.  The unchanged journal and private cache resumed
   under the same service envelope.  The first new-cgroup checkpoint also
   identifies 46.642925 CPU seconds before its reset baseline; that exact
   amount is recorded separately and added after the live envelope closes.
   This corrects only post-pool harness loading and accounting; the condition,
   profiles, inputs, and timeouts are unchanged.
7. The 09:00 UTC observation found post-gate K finalization above
   `MemoryHigh`: a `topology` HOL worker had run 19,155 seconds, consumed
   29,391 CPU seconds, and held 134,488,748,032 bytes RSS.  The cgroup peak
   reached 135,862,202,368 bytes, below `MemoryMax`; structured memory events
   record 139,851 high-limit throttles but zero max hits or OOMs.  K had
   replayed 348 of 379 `topology` goals and was not all-cached, so it could
   not become acceptance evidence.  The root cause was a greedy log regexp
   that reduced completion timestamps ending in `20Z` to `20Z`, making the
   selection lexicographic on truncated times.  A controlled stop at
   09:02:40 UTC preserved the complete gate journal and exact private cache.
   Its structured systemd record reports 116,222.91001 CPU seconds; the
   110,181.566063 seconds after the last checkpoint are fully included in
   the envelope.  Recovery parses the timestamp field exactly, selects the
   newest completed theory with at most eight goals, and gives K a ten-minute
   outer bound.  This is post-gate witness control only; gate cells and counts
   are unchanged.

An hourly fail-closed monitor checks service liveness, journal freshness,
duplicate or invalid cells, cache growth, worker failures, restarts, and
memory pressure.  Each hourly locked snapshot also merges cache filenames
into the durable anchor-key union, preventing a later cache prune or tmpfs
interruption from erasing command/premise evidence.  An initially misnamed
second timer invoked this same snapshot every ten minutes through
2026-08-08 23:10 UTC; it was stopped once the duplication was identified.
Only the hourly timer ran thereafter.  The extra snapshots changed no gate
input or result and only added observations and cache-key names to the same
monotone evidence files.  The completed journal now supplies the accepted
S30-v2 comparison, HO comparison, corrected slice contribution table, and
full-corpus TSV anchor audit.  K and the exact derived-key layer remain
separate post-journal finalization evidence.

The full-corpus anchor audit has two independent layers.  First, the sorted
journal TSVs compare the eight legacy profiles and normalized full prover
argv for all 24,721 goals.  The baseline and gate files each contain 197,768
rows and are byte-identical at SHA-256
`6973a9241be97aee6c3aa6cc39b0ed17232d2ecd16efe1c56e8947ad343bea24`;
their diff is empty.  This proves the same per-goal profile and normalized
command/premise-prefix metadata.

```text
TASK13_ANCHOR_TSV=197768,6973a9241be97aee6c3aa6cc39b0ed17232d2ecd16efe1c56e8947ad343bea24
```

Second, the baseline cache supplied 196,149 historical exact request keys.
Each pinned `hhCache.key_of` key hashes the complete exported problem and
normalized argv, covering the conjecture, selected-premise prefix, prover,
and version.  The implementation SHA-256 is
`4248a4052b92567e0e6945e2c75d0a4ca6d23aeae49533ca4adcbed1f3544fda`;
the sorted baseline manifest SHA-256 is
`5c93519d32038ef9d4573320d8191b7658195020cf9da66f783fbaab4e32c516`.
Hourly collection of the live gate caches is retained as an observational
union, but entries pruned between hourly snapshots cannot be inferred to be
absent from the completed gate.  The acceptance witness is therefore a
controlled paired derivation rather than a set-inclusion inference.  For
every goal it independently constructs the 8-slice baseline and 16-slice
gate schedules, asserts that the first eight profiles and selector maxima
are equal, runs chainy kNN1024 twice and compares the selected-premise lists,
records each per-slice premise-prefix digest, exports both problems, and
compares their full normalized `hhCache.key_of` requests.  It runs no prover
and must produce 197,768 equal request pairs with zero mismatches and zero
spawns.  The pinned worker driver, exact-worker controller, and orchestrator
SHA-256 values are respectively
`2fd0a344574906d38a59774f5e293fc673cb1fca28bcab07664dcb52779bf430`,
`fb98abd78825ca7e4e15c64bfe6d7ffcc3cee34dca8c6e59fe78828552968141`,
and
`514ea44862009c755707a713f9908abd342617b38ede91deac34e5f03595137e`.
The completed derivation contains 197,768 equal pairs, zero mismatches, and
zero prover spawns.  Its 195,973 unique request keys have SHA-256
`f912edbe9b1c98e3b932ccfeeac7ed0434d924fe9bcdef2d29605a7cc8e18a0e`;
the complete sorted row file has SHA-256
`fa3cf7cb3efdd8da8c27145ab8112e3a702b11d6ed82f2af0dbc562e89b93000`.

```text
TASK13_ANCHOR_PAIRED=197768,195973,0,f912edbe9b1c98e3b932ccfeeac7ed0434d924fe9bcdef2d29605a7cc8e18a0e,fa3cf7cb3efdd8da8c27145ab8112e3a702b11d6ed82f2af0dbc562e89b93000
```

The final hourly observation retained 390,587 live-union keys, including
177,947 of the baseline anchors; its 18,202 unobserved anchors disclose the
hourly sampling/pruning limitation rather than being treated as negative
gate evidence.

```text
TASK13_ANCHOR_CACHE_OBSERVED=196149,390587,177947,18202,afd08c3739a80c86e28cae9f46426c3d03640fa138cc7f157ad82cc4457bf85f
```

The final slice-contribution table is generated directly from the complete
journal.  Its selected-winner columns follow the top-level journal result.
Where legacy and new slices share a prover and fact count, a reconstructed
winner is resolved by its exact recorded slice time; acceptance requires one
and only one match.  For an ATP-only row, the table follows
`hhEval.winning_slice_fields`: the first matching theorem in the journal's
reverse-completion order.  The final report separately discloses how many of
those rows share a prover/fact key across formats.  The table also reports
every per-slice ATP theorem, single-profile ATP solves, and gains over the
baseline goal sets.  Accounting must sum back to the raw proved and
reconstructed totals before publication.  The corrected fold satisfies
those checks: selected wins sum to 13,198, selected reconstructed wins sum
to 11,155, and the goal-set changes are +706/-30 proved and +411/-62
reconstructed.  Of 1,436 rows with a shared prover/fact key, 138 are
ATP-only rows resolved by the evaluator's documented reverse-completion
rule; no reconstructed row has a non-unique exact-time match and no ATP-only
row lacks a candidate.

| format | encoding | lambda | prover | facts | selected | recon | new P | new R | ATP theorems | unique ATP |
|---|---|---|---|---:|---:|---:|---:|---:|---:|---:|
| fof | legacy | legacy | e | 128 | 408 | 346 | 3 | 5 | 6574 | 68 |
| fof | legacy | legacy | e | 512 | 176 | 162 | 0 | 2 | 4125 | 18 |
| fof | legacy | legacy | vampire | 32 | 5065 | 4345 | 3 | 49 | 5929 | 140 |
| fof | legacy | legacy | vampire | 96 | 1603 | 1334 | 9 | 14 | 8409 | 233 |
| fof | legacy | legacy | vampire | 512 | 1795 | 1616 | 18 | 27 | 10693 | 232 |
| fof | legacy | legacy | vampire | 1024 | 1648 | 1455 | 15 | 18 | 10577 | 308 |
| fof | legacy | legacy | zipperposition | 32 | 123 | 115 | 0 | 0 | 3529 | 0 |
| fof | legacy | legacy | zipperposition | 128 | 17 | 17 | 0 | 1 | 3253 | 1 |
| fof | legacy | legacy | zipperposition | 512 | 3 | 3 | 0 | 0 | 1509 | 0 |
| th0 | mono_native_higher | keep_lams | e | 512 | 487 | 391 | 89 | 58 | 3386 | 58 |
| th0 | mono_native_higher | keep_lams | vampire | 512 | 548 | 314 | 261 | 65 | 4019 | 219 |
| th1 | mono_native_higher_fool | keep_lams | zipperposition | 128 | 87 | 76 | 25 | 19 | 2253 | 10 |
| tx0 | mono_native_fool | combs | vampire | 512 | 539 | 441 | 152 | 104 | 2921 | 98 |
| tx0 | mono_native_fool | lifting | vampire | 96 | 241 | 197 | 24 | 22 | 2490 | 4 |
| tx0- | mono_native_fool | combs_and_lifting | e | 1024 | 260 | 170 | 83 | 18 | 2646 | 63 |
| tx0- | mono_native_fool | lifting | e | 128 | 198 | 173 | 24 | 9 | 2371 | 3 |

```text
TASK13_GATE_JOURNAL=24721,d2b145c9a16710611dcb61acdfc8e0635fd8acc46259e9ac2bddda7ca50c3318
TASK13_CONTRIBUTION_RESOLUTION=0,0,138,1436
```

At 07:39 UTC the supervisor was deliberately reloaded once to pick up the
corrected contribution and K finish path.  This was a journal-safe protocol
reload, not a source or condition change: the schema-3 journal and private
cache were retained, and the run resumed under the same cgroup.  The envelope
records the before/after driver hashes and the reload's fully recovered
CPU-accounting boundary.  At 07:58 UTC a second recorded, no-reload driver
update moved only K's probe warmup and spawn-counter window into the actual
evaluation worker; the gate condition and theory path remained unchanged.
The immediate post-load monitor found 205 unique valid cells, zero duplicates
or invalid rows, no worker failures, and continued cache growth.  Neither
driver update enters the accepted counts, but both remain part of the
operating-envelope evidence alongside the later recovery incidents above.

## TASK_13 K exact-cache replay

K selects the newest completed theory with at most eight goals whose gate
cells contain all 16 exact profiles.  It replays that theory against the
exact cache produced by its worker cell and reads the instrumented
prover-spawn counter.  Bounded newest-first selection keeps the witness
inside each 100,000-entry worker cache after long-run pruning while avoiding
an unbounded post-gate heap.
A fresh HOL evaluation worker first performs and records the three mandatory
version probes, writes its verified run header, and then resets the counter
immediately before `hhEval.eval_thy`.  Acceptance requires every expected
cache entry to be present and that same worker to measure exactly zero replay
prover spawns.  Retained evidence includes the selected theory, producing
cell, cache digest, replay journal, setup count, and the worker-written spawn
witness.

An initial parent-process dry run exposed that `hhEval.run_eval` forks the
actual evaluation worker, so its zero count was diagnostic only and is not
accepted as spawn evidence.  The worker-scoped path was then dry-run against
the completed `addDB` cell in its exact slot-0 cache.  The evaluation worker
itself recorded `TASK13_K_SETUP_PROVER_SPAWNS=3` and
`TASK13_K_PROVER_SPAWNS=0`; all 16 replayed slices were cached, including
TH0, TH1, TX0, and TX0-minus.  The replay log has SHA-256
`550f6ae952b7562875c904153d0011fe5e508699570edcc3629a287cf1ce9aa3`;
the separate worker witness has SHA-256
`55a4a53fca45d47159884dc9f61d41690e9c5d67e8f6233d7e2e9f817d20fe4a`.
This is a method check only, not the required post-gate K witness.

The accepted post-gate witness selected the newest eligible completed
theory, `vartypeAbbrev2`, from producing slot 1.  Its one cell records the
exact 16-profile multiset and every slice has `cached = true`.  The same
evaluation worker recorded three mandatory setup version probes, reset the
spawn counter, and then recorded zero prover spawns around the replay.
The gate journal digest is unchanged before and after at
`d2b145c9a16710611dcb61acdfc8e0635fd8acc46259e9ac2bddda7ca50c3318`.
The accepted replay log SHA-256 is
`b70e3bd4bc861043c3482113a126a7b3a5dc69318af67dcd9188083c18c5cf61`;
the exact two-line worker witness remains
`55a4a53fca45d47159884dc9f61d41690e9c5d67e8f6233d7e2e9f817d20fe4a`.

```text
TASK13_K_WITNESS=vartypeAbbrev2,1,1,0
```

## TASK_13 final checks

The required final build was forced to refresh the HolyHammer selftest
target, passed all 15 named hermetic checks, and ended with
`Hol built successfully.`  The final-check record also verifies eight
soundness encodings, two adversarial soundness fixtures, eight versioned
parse-back recordings, and eight golden problem formats.

The preparatory live smoke encountered exactly the scheduler's permitted
early-stop cache-fill setup case: one sibling slice had not stored its cache
entry before the first verified proof stopped the schedule.  A separate
measured invocation against that isolated cache then passed 13/13 goals and
its own cache repeat with zero prover spawns.  The final h4pedant command
passed with an empty log.  The Phase 1 path-restricted legacy diff is empty,
and the exact deleted-module search finds no `hhTptp` references.
