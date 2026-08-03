# Phase 1 schedule measurements

Status: TASK_11 corrected gates complete.  TASK_12 still adds M/K and
performs the Phase 1 exit check.

## Preflight (TASK_10)

### Setup and protocol

The preflight ran on `ip-172-31-20-100` on 2026-07-19 at HOL commit
`2dc17f1dcca54b72dd8a84d08de88c7198049f46`.  The machine reports 32
processors.  Before measurement:

- `bin/build -t --seq=tools/sequences/upto-parallel` passed;
- the registry probes found tested E 3.2.5-ho, Vampire 5.0.1, and
  Zipperposition 2.1 binaries under `/home/lukasz/.local/bin`;
- the extended end-to-end smoke suite passed 13/13 goals, including its
  schedule and cache-repeat cell.

Both experiments used the full 253-theory corpus, deterministic
`sample = 500` selection (48 goals), the chainy regime, kNN, 30 seconds,
and reconstruction.  The schedule condition was
`Sched {provers = [e,vampire,zipperposition], slices = 192, cores = 8,
max_proofs = 4}`.  The requested 192 is the default `24 * cores`; the
current tables exhaust after 11 unique slices.  The one-shot comparison
used 11 `Prover` conditions, one for each prover/fact-count table row, at
32 workers.

`Prover` conditions do not carry `extra_opts`; their fact-count results
therefore compare the registry's normal one-shot command lines.  In
particular, the E/32 label records its intended table row but the
authoritative test of the row's added `--auto` is the schedule journal's
per-slice array.  The schedule array is likewise the authoritative table
sanity evidence for every effective command line.

### Driver isolation and load

The first schedule launch exposed an evaluation-worker collision before
it was accepted: `hhSchedule` writes problems to fixed state paths such as
`<state>/problems/32/atp_in`, so four buildheap workers sharing one
`HOL4_HAMMER_DIR` can overwrite one another's inputs.  That invalid attempt
was interrupted and retained only as
`phase1-preflight-invalid-shared-state-20260719`; the interrupt cleanup left
zero prover processes.

The valid schedule run used four disjoint theory shards, one buildheap
worker and one private `HOL4_HAMMER_DIR` per shard, while sharing the
journal directory.  This preserves the planned aggregate load of four
cells times eight cores without sharing problem files.  The final run
header was consolidated to the complete 253-theory corpus.  TASK_11 must
either use the same four-state layout or first isolate scheduler problem
paths in production code; a plain `run_eval` with `ncore = 4` and one state
directory is not a sound measurement.

Observed load matched the model:

- the schedule run reached 29 direct launch groups in a spot sample while
  the four shards were staggered (target peak 32); E autoscheduling creates
  helper PIDs inside a launch group, so launch groups/runnable processes,
  not raw PID count, were used;
- the one-shot run reached exactly 32 launch groups, with 30 runnable
  prover processes and about 28 cores of summed CPU in a steady-state
  snapshot; its one-minute load average reached 30.47 near that snapshot;
- later load-average overshoot was not accompanied by excess prover
  groups (one spot check showed 27 groups and 33 runnable host processes).

Read-only host checks after the initial interrupt, the unadjusted run, the
adjusted run, the one-shot run, and the cache witness found no surviving
E, Vampire, or Zipperposition processes.

### Table pathology and adjustment

The unadjusted schedule proved 15/48 goals and reconstructed 12/48, but
all 192 Vampire attempts (four rows times 48 goals) returned `RunFailure`
in 0.031--0.137 seconds (mean 0.059).  `vampire_command` already adds
`--mode portfolio --schedule casc`; the table added the same four tokens
again.  By contrast, the one-shot Vampire cells, which used the registry
command without duplicate extras, proved between 7 and 22 of 48 goals.

The minimal adjustment removes the duplicate Vampire `extra_opts` from
all four table rows.  The effective command still contains exactly one
`--mode portfolio --schedule casc`.  The table selftest was updated to
freeze that representation.  After the adjustment, all 192 scheduled
Vampire results were normal: 56 `Theorem` and 136 `Timeout`, with no
`RunFailure`; the schedule improved to 22 proved and 20 reconstructed.

No rotation change and no other table change was justified.  E rows
returned `Theorem`, `GaveUp`, or an occasional `Timeout`; Zipperposition
returned `Theorem`, `ResourceOut`, or an occasional `Timeout`.  Every row
terminated within its budget, and no row always failed instantly for a
structural reason after the Vampire fix.

The adjusted schedule's per-row status distribution was:

| slice | outcomes over 48 | elapsed range (s) |
|---|---|---:|
| E / 128 | 8 Theorem, 39 GaveUp, 1 Timeout | 0.056--15.192 |
| E / 512 | 8 Theorem, 39 GaveUp, 1 Timeout | 0.120--15.914 |
| E / 32 | 5 Theorem, 42 GaveUp, 1 Timeout | 0.041--15.152 |
| E / 1024 | 10 Theorem, 37 GaveUp, 1 Timeout | 0.137--16.041 |
| Vampire / 96 | 15 Theorem, 33 Timeout | 0.053--15.079 |
| Vampire / 512 | 17 Theorem, 31 Timeout | 0.117--15.064 |
| Vampire / 32 | 7 Theorem, 41 Timeout | 0.038--15.064 |
| Vampire / 1024 | 17 Theorem, 31 Timeout | 0.196--15.080 |
| Zipperposition / 128 | 5 Theorem, 42 ResourceOut, 1 Timeout | 0.606--15.167 |
| Zipperposition / 512 | 2 Theorem, 44 ResourceOut, 2 Timeout | 1.419--15.383 |
| Zipperposition / 32 | 5 Theorem, 42 ResourceOut, 1 Timeout | 0.137--19.689 |

### Sample results

| condition | goals | proved | reconstructed | p50 (s) | p90 (s) | max (s) |
|---|---:|---:|---:|---:|---:|---:|
| adjusted schedule | 48 | 22 (45.83%) | 20 (41.67%) | 16.31 | 30.83 | 35.12 |
| E / 128 | 48 | 9 | 8 | 0.42 | 28.68 | 28.68 |
| E / 512 | 48 | 10 | 8 | 5.98 | 16.97 | 29.81 |
| E / 32 | 48 | 5 | 4 | 0.06 | 0.08 | 0.08 |
| E / 1024 | 48 | 12 | 10 | 4.06 | 16.78 | 25.70 |
| Vampire / 96 | 48 | 15 | 13 | 0.18 | 4.95 | 11.92 |
| Vampire / 512 | 48 | 22 | 20 | 0.48 | 18.22 | 25.87 |
| Vampire / 32 | 48 | 7 | 6 | 0.10 | 0.51 | 0.51 |
| Vampire / 1024 | 48 | 21 | 18 | 0.56 | 19.21 | 27.95 |
| Zipperposition / 128 | 48 | 5 | 4 | 0.77 | 8.16 | 8.16 |
| Zipperposition / 512 | 48 | 3 | 2 | 5.27 | 10.55 | 10.55 |
| Zipperposition / 32 | 48 | 5 | 4 | 0.22 | 6.41 | 6.41 |
| one-shot union | 48 | 24 (50.00%) | 22 (45.83%) | 0.56 | 16.97 | 29.81 |

The adjusted schedule ran all 11 slices for all 48 goals.  Stop reasons
were 34 `Timeout`, 12 `Exhausted`, and 2 `MaxProofs`.  Cell outcomes were
22 `Theorem`, 20 `Timeout`, and 6 `ResourceOut`; two ATP proofs failed
Metis reconstruction.  The one-shot journals contain only expected prover
statuses and 17 ordinary reconstruction failures, not harness failures.

The schedule result is two goals below the 30-second one-shot union on
both counts.  This is not a gate result and is not a reason for systematic
tuning: with 11 slices on 8 cores, `ceil(11 / 8) = 2`, so each schedule
slice receives about 15 seconds, whereas every one-shot cell receives
30 seconds.  It does correct the phase plan's informal claim that all 11
slices fit concurrently for the specified eight-core S30 cell.  TASK_11
should retain this caveat when interpreting the full-corpus gate.

The Phase 1 gate comparison is intentionally not equal-CPU: S30 runs up to
8 concurrent slices per goal where the Phase 0 B union ran 3 concurrent
provers.  It measures whether the portfolio effect is realized in the same
30-second wall budget, not equal total CPU consumption.

### Cache and journal validation

A direct same-process witness ran three goals twice with the adjusted
schedule.  After the first run warmed the prover probes and cache, the
second run returned all 33 slice results from cache and the runner's fork
counter stayed exactly zero.  A separate harness witness over `bag`,
`divides`, and `path` also journaled 11/11 cached slices for each cell.

Both recorded headers are schema 2, `sample = 500`, and list all 253
theories.  The adjusted schedule has exactly 48 unique
`(goal_id, condition)` cells; every one-shot condition has exactly 48.
Both reports and summaries regenerate successfully.  Aggregate journal
digests (lexically sorted per-file SHA-256 rows, then SHA-256 again) are:

- adjusted schedule:
  `ee0fdda6e131491d105898517dc93b75b31a6b81cc426ebe1a1774f1ab74ab6d`;
- one-shot table cells:
  `86238d249e1c103ba24be3638c21383ed17676a023b51acbf58908b51052faed`;
- retained unadjusted evidence:
  `75dbe4679762d678664693e54127b0dd99a7e05c28067e67dbef1c62e7190a72`.

Raw experiment directories are ignored measurement artifacts under
`src/holyhammer/eval/`: `phase1-preflight-sched-fixed`,
`phase1-preflight-slices`, and `phase1-preflight-cache-three`.

### Verification after adjustment

The targeted `selftest.exe` suite passed after the table change, including
the registry/table golden tests, runner group-kill tests, scheduler early
stop, and cache-zero-spawn test.  The adjusted 13-goal smoke suite passed
13/13, and `tools/h4pedant/h4pedant -l src/holyhammer` completed cleanly.
The final `bin/build -t --seq=tools/sequences/upto-parallel` completed with
`Hol built successfully.`; `HOL4_HAMMER_DIR` was pointed at the writable
`/tmp/holyhammer-task10-build2` because the sandbox makes the default
`~/.hol4/hammer` state directory read-only.

## Corrected gates (TASK_11)

### Why the original gate was rejected

The original full S30 and unfinished S10 used 11 slices on eight cores.
The scheduler therefore divided each wall budget over two waves, giving
each slice about 15 seconds in S30 and 5 seconds in S10.  Each Phase 0
baseline prover had received the full 30 or 10 seconds.  Recovery also
mixed E executable provenance.  Those experiments are retained as
diagnostic evidence only, with `INVALID_FOR_GATE.md` markers; their
7,455 / 6,536 S30 result and partial S10 result are not gate inputs and
did not seed corrected caches.

The corrected schedule freezes the first eight deterministic rotation
entries on eight cores:

1. Vampire/96
2. E/128
3. Zipperposition/128
4. Vampire/512
5. E/512
6. Vampire/32
7. Zipperposition/512
8. Vampire/1024

Thus every schedule slice receives the full condition timeout in one
wave.  The first three entries exactly preserve the B anchor commands
and premise prefixes.  B and S use independent caches and run
sequentially.

### Source, corpus, and executables

All six corrected experiments use the same frozen ordered corpus:
253 theories and 24,721 goals, with canonical corpus digest
`c9a88ec8d4f6bd01f7ccf90ce2b114cd315687b2c2a74f7feda49bb1b915e8d2`.
The preflights and B30 manifest name
`65b773d397ec8b011a183a6ff0b821a17b89cdbb`; S30, B10, and S10 name
`976e2845cd637a9e24d3e08265f8587666d0c271`.  The latter is a
documentation-only descendant.  A path-restricted Git diff between
the commits is empty for `src/holyhammer/` after excluding its
`AGENTS.md` and `CLAUDE.md`, so the two hashes are the same runtime
source state.  The owner explicitly chose not to repeat completed
compute for that documentation edit.

Every manifest records and every worker was launched with these pinned
binaries:

| prover | path | version | SHA-256 |
|---|---|---|---|
| E | `/home/lukasz/.local/bin/eprover` | 3.2.5-ho | `3a471eff44535f9ac18f3f80e48fbce7589922d79e493c1baa8545ae449b3ebc` |
| Vampire | `/home/lukasz/.local/bin/vampire` | 5.0.1 | `765c5aa84bf7333e3ed6e7936a5f44eec832777c00ac0ab5ee3b0aadf65c44de` |
| Zipperposition | `/home/lukasz/.local/bin/zipperposition` | 2.1 | `a5962fd8f986ec73cdf2ff80ab5aab7758dd4059464a0d55d57fa2200bd7d7f8` |

### Corrected preflight

The deterministic sample selected 48 goals.  B30 completed 144 cells
and its union proved 16 and reconstructed 14.  S30 completed 48 cells,
ran all eight full-time slices for every cell, proved 24, and
reconstructed 22.  Both journals parse, contain no harness failure
statuses, and regenerate their reports.

### Full-corpus results

| condition | goals | proved | reconstructed | p50 (s) | p90 (s) | max (s) |
|---|---:|---:|---:|---:|---:|---:|
| B30 E/128 | 24,721 | 7,268 | 6,199 | 0.595 | 11.292 | 30.451 |
| B30 Vampire/96 | 24,721 | 8,856 | 7,395 | 0.313 | 3.751 | 30.309 |
| B30 Zipperposition/128 | 24,721 | 4,235 | 3,726 | 3.291 | 16.585 | 29.959 |
| **fresh B30 union** | **24,721** | **9,554 (38.65%)** | **8,085 (32.70%)** | **0.532** | **10.457** | **30.451** |
| **S30-v2** | **24,721** | **12,531 (50.69%)** | **10,797 (43.68%)** | **30.960** | **32.357** | **3,112.521** |
| B10 E/128 | 24,721 | 6,487 | 5,572 | 0.364 | 4.101 | 10.350 |
| B10 Vampire/96 | 24,721 | 8,331 | 7,021 | 0.167 | 2.048 | 10.285 |
| B10 Zipperposition/128 | 24,721 | 3,447 | 3,044 | 1.568 | 7.058 | 9.896 |
| **fresh B10 union** | **24,721** | **8,945 (36.18%)** | **7,628 (30.86%)** | **0.304** | **4.588** | **10.350** |
| **S10-v2** | **24,721** | **11,512 (46.57%)** | **9,649 (39.03%)** | **12.157** | **13.195** | **59.383** |

The schedule timing is end-to-end cell time, including reconstruction
and recovery overhead, rather than an individual prover timeout.  The
S30 maximum is a recovered cell spanning worker recycling and is not a
slice budget.  Each slice journal entry records `slice_size = 1`; with
eight requested slices on eight cores, the manifest timeout arithmetic
therefore gives every launch the full 30 or 10 seconds.

Both gates pass with substantial margins:

| comparison | proved delta | reconstructed delta |
|---|---:|---:|
| S30-v2 minus fresh B30 | +2,977 | +2,712 |
| S30-v2 minus historical B30 (9,507 / 8,050) | +3,024 | +2,747 |
| S10-v2 minus fresh B10 | +2,567 | +2,021 |
| S10-v2 minus historical B10 (8,886 / 7,575) | +2,626 | +2,074 |

### Schedule distributions and cache provenance

| run | cell statuses | reconstruction shortfall | stop reasons |
|---|---|---:|---|
| S30-v2 | 12,531 Theorem; 11,156 Timeout; 987 ResourceOut; 47 GaveUp | 1,734 | 20,865 Timeout; 2,226 MaxProofs; 1,630 Exhausted |
| S10-v2 | 11,512 Theorem; 12,050 Timeout; 1,124 ResourceOut; 35 GaveUp | 1,863 | 22,427 Timeout; 1,418 MaxProofs; 876 Exhausted |

Every one of the 24,721 cells in each schedule journal records all eight
slices.  Each of the eight identities therefore has exactly 24,721
attempt records in S30 and again in S10.  MaxProofs cells still contain
eight launched slices because the single wave was launched
concurrently.

Each experiment began with a fresh private cache.  Resume and worker
recycling reused only the same experiment's cache: S30 records 6,814
cached and 190,954 uncached slice results (1,082 cells with at least one
hit, 654 wholly cached); S10 records 1,183 cached and 196,585 uncached
slice results (278 cells with a hit, 82 wholly cached).  These hits are
recovery reuse, not cross-condition warming.

### Bounded execution and recovery

The accepted supervisor used 16 concurrent one-shot cells for B and two
schedule cells for S.  Two schedule cells can launch 16 prover slices;
the service allowed `CPUQuota=3200%` for prover helpers, HOL work, and
reconstruction, with `MemoryHigh=124G`, `MemoryMax=128G`,
`MemorySwapMax=0`, `TasksMax=1280`, and control-group kill semantics.
Per-theory HOL workers were recycled every ten minutes and resumed from
validated journals.  Higher schedule-cell parallelism repeatedly
approached the memory cap or OOM-killed workers, so the final CPU
under-utilization relative to 32 logical cores was a deliberate
memory/heap bound rather than a missing CPU allowance.

An S30 root-filesystem `ENOSPC` incident invalidated four theory
journals.  Their complete files were quarantined under
`invalid-enospc-20260731T0456Z/` and those theories were rerun; 22,120
individually validated rows outside the boundary were retained.  Bulk
problem/output data moved to bounded tmpfs where necessary.  The final
S10 manifest, journal, summary, and report were copied back to a real
durable workspace directory and verified byte-for-byte against the
tmpfs source.

### Reproducibility and digests

The journal digest below is SHA-256 over the lexically ordered
`sha256sum` rows for all theory JSONL files, evaluated from within the
journal directory.

| experiment | manifest | journal | summary | report |
|---|---|---|---|---|
| preflight B30 | `6faa46aca46a5245cb6d0e86f2d44cbee6a2933d83af59e3684032af147fd0fe` | `19546e22c6c280f83ff65ef6a1724f92d4baa8a02b89c165cb84b5fa5e493772` | `e09a318f6f018030b54d16061e93ac483209d777ae50fe89389178edc5f17139` | `7b930df965a40d0406e4ff0d56aab077a0f1f3afdbb007f79282f82aad3d67f7` |
| preflight S30 | `b8cc41f483b2c37583caaedb129fadd7633399ce3aa650b747e1154f015bd6f7` | `5fe7a8e38771b4dd38d24a408bc671b0b06056434436bf75ea30c0f867b10228` | `d7bcc1039719bc5358fa62ef18243c820c4a4671fdfc6e98ce037171f15984ef` | `fe310c28b419b1c22bbad509975a22d896e08ef01deb4cd65a9185181f6d2ccc` |
| B30-current | `4434318771db7f84c64c7ec33e6aadd17265734e268ecec4a89f659f8bdd81cc` | `f69d6869dde3ec86be7c8a07b94c3c846925f890d27c5b0fa170e531f6e06734` | `42e883ec79171e700388fce9531d625d335a3ce36041bce2ed72fe3d814e85f6` | `a3f7149d8f2282338b63acb16a4d68d22c58957e285312938afb9c9e58fe90c7` |
| S30-v2 | `d3938136fd69466ff228297e0d13be468a41fec021f049e519ee8b00fc6eb9ca` | `f9e2bc6e65b5f5db524386d71eed1ac39e233e680b7cb27b570a27258cb64d20` | `b161cf67dadaa7d41cc3642357b2b689f42539e2706c8c8c480e46549edd7080` | `6fded6a37f74a4ce03e8f54b1b9745899470fd0e2eead5410aa6039b727f93a5` |
| B10-current | `da6bc496c3a992ee72da0acd0b35d4e94e7e00712d1a051df707beaa0d6679ad` | `2af9862668e58263943bcaa8d2f7bd30747a5cf6375f2c72be395ff657805f95` | `390ae2685845fb5e41361d8de28c34d679138f75c357efd37cc2e5f2a5b1f4c4` | `b62b861ca80f4a75fd7b41391f3d8846f8d84cd0d48c922e5db9f5e2d2eb4f65` |
| S10-v2 | `210324ee803c68148cd175ff74a69f014c6998090e4effa12cf3584c48921714` | `6dcc4ef7b12fc27894ef4d4741c1152a7096836edda9a6dacba983f2ff4e8283` | `f405d2f99e82fad2670e28fea2436ce4d8c44fedbabaeafba27067ee105498a3` | `c9c43279034c4161b5ee513151ed85c4241559af068eea2c3c863867e9e02481` |

All corrected journals parse and contain zero `RunFailure`,
`LoadFailure`, or `Error` records.  Regenerating each full report from
its journals produced the same summary and report hashes shown above.
The final supervisor replay reused the accepted artifacts and repeated
the two gate comparisons without launching provers.  Final process
checks found no E, Vampire, Zipperposition, or gate HOL workers.
