# Phase 1 schedule measurements

Status: draft after TASK_10 preflight.  TASK_11 adds S30/S10 and TASK_12
adds M/K and finalizes this report.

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
