# TASK15 — M3 engineering screen

Landed in main commit `03ff7e6fd1` after independent review. No product code
changed; the task adds a scoped engineering-test description to
`src/holyhammer/README`. This is not final certification or a persistence
design.

## Coverage and decisions

| Method | Empty and R/G/M states | Evidence and decision |
|---|---|---|
| kNN | Same ordinary work in all states | PASS engineering, cold reuse qualified below: TASK09 20/20; TASK13/14 isolation. |
| MePo | Same ordinary work in all states | PASS engineering: new `focused-mepo-001`, 20/20; zero learning capture and predecessor actual-owner checks. |
| MaSh | E, R=1,024, G=4,096, M=8,192 | PASS engineering: new `focused-mash-001`, 80/80, three fresh processes per state. |
| MeSh | E, R, G, M | PASS engineering, cold reuse qualified below: TASK13 `projected-screen-009`, 80/80. |

The M3 engineering screen passes after independent review. No result claims final
balanced 24-process certification, population p95, durable save/load, restart
or effectiveness. TASK16 may use the size and memory evidence below only
after this review. Future lifecycle acceptance still requires the three timed
reset/save/load/restart observations per R/G/M in TASK04; this task has one
public M reset timing, disclosed below.

Each new arm has one first goal and 20 actual warm calls per goal per fresh
process. Exact raw rankings and timings are in the `screen-009/candidate-*`
outputs; `screen-report.json` retains all per-goal median and empirical p95
comparisons and both cold boundaries, using the unrounded 1.10 ceiling.
Three retained natural-reference processes have matching goals and current
natural theorem-data workload; their limitations are below. All candidate
rankings were stable within each state and across processes, with each
selection checked and resolved. MaSh restoration verified state dimensions,
compatibility and expected active records; post-timing public singletons,
shared request and independent MeSh blend checks passed. R MaSh changed the E
ranking on three of eight goals. TASK14's public verified-proof benchmark
independently observed changed NB and MeSh rankings, unchanged kNN, and
reset/stale/limit behavior. TASK13 selector/NB tests cover exact blend/scoring,
aliases, theorem freshness, failures and request reuse; TASK14 adds checked and
human observation paths and ordinary dependency resolver before/after learning.
TASK09's natural and direct audit agrees exactly on candidate sequence,
features, weights, dependencies and kNN output. TASK11's independent typed
MePo oracle and public alias tests remain relevant.

The current fixed profile has 279 theories, eight goals, limit 128 and 27,672
ordinary kNN candidates. MePo and full MaSh preserve their natural ordered
public bindings, including equal-statement aliases; they are not coerced to the
kNN population. This current-context profile is separately qualified under the
population amendment, not the unavailable historical cross-revision population
of 27,587. The natural reference and matched kNN views agree on current context;
method outputs retain their intended ordering rather than being required to
equal kNN. Exact inputs and qualification evidence are in TASK07/09 and the
retained screen archives.

## Timing and invalidation accounting

TASK13 changed standalone MaSh setup/projection and MePo public dispatch and
capture; TASK12 MaSh and TASK11 MePo timing runs do not cover those executed
paths. Those are the only newly measured arms. TASK14's observation hooks and
`captured_theorem` helper do not change the executed MeSh ranking algorithm,
so its warm ranking evidence remains applicable. TASK14 did add
`hhObservation` to `holyHammer`'s transitive load closure. TASK13's MeSh
fixture loads `holyHammer` after the theory-load marker, so both retained MeSh
cold measurements omit that new module's load cost; the entire cold path is
therefore not identical. Reuse of its cold engineering screen is qualified:
its worst process/charged-postload ratios were 0.602971/0.387950, leaving at
least 42.106/41.125 seconds respectively below the 1.10 ceilings across its
state/boundary statistics. Current TASK15 MaSh loads the TASK14 public module
closure within both cold boundaries and passes all states: its largest process
and postload ratios were 0.562374 and 0.346536. This is relevant evidence that
the current closure can load within the budget, but MaSh is not a direct
measurement of MeSh or an isolated cost for `hhObservation`. We do not claim
the retained MeSh cold numbers exactly measure the current closure. Retain the
small-sample and noncontemporaneous-reference limitations below; final balanced
current-runtime certification still must measure MeSh's actual cold path.

Reuse TASK13's semantic/integration and TASK14 growth results. TASK09 standalone
`select_knn`, ranking and scorer remain unchanged.
Its capture now executes a readiness counter, retains its existing resolver
index, and factors admission into a helper which performs the same seen-set
insertion before feature extraction. It adds no new setup pass and does not
execute TASK13 `select_current`; TASK09 timings are reused with this explicit
qualification. Its three-process 20-round screen passes all 20 comparisons.
TASK09 also predates TASK14's added `hhObservation` in the `holyHammer` load
closure. Its retained cold process/charged-postload ratios were at most
0.790293/0.690150, with at least 26.072/23.211 seconds respectively of headroom
below the 1.10 ceiling across the median and p95 statistics. The new current
MaSh and MePo trials load the shared current public module closure before their
first results, but do not directly time current standalone kNN or isolate the
added module's cost. The kNN cold reuse is an engineering inference using that
shared-load evidence and headroom, not an exact current-path measurement.
Final certification must time current standalone kNN.

Standalone `select_knn` does not consult learning state. For standalone MePo,
`need_mash` is false and `mash_view` is not called: state is neither read nor
initialized, and the same measured work covers E/R/G/M. TASK13 actual-owner
isolation and TASK14 public controls complement the new MePo capture-count
assertions. No cross-method warmed cache counts as a cold observation.

New worst ratios: MePo 0.799406; MaSh E/R/G/M 0.783980 / 0.783980 /
0.832939 / 0.818348, all warm transfer-goal p95. Per-goal values and raw
samples are in each `screen-report.json`, with unrounded Decimal comparisons;
`SUMMARY.json` records each process, charged boundaries, sums of each ordered
eight warm calls, and resource snapshots. Median process-to-result, charged
post-load, and eight-call-sum times for MaSh E/R/G/M were respectively
46.468/18.771/0.275, 46.400/18.923/0.276, 46.559/19.079/0.277, and
47.029/19.570/0.279 seconds. MePo was 39.098/11.622/0.207 seconds. These
sums are diagnostic, not independently timed batch calls. Snapshot VmHWM was
3,212,728–3,826,788 KiB for MaSh and 2,630,264–2,633,912 KiB for MePo;
per-process `/proc` byte counters are in summaries and logs. Snapshots precede
post-timing audits; they do not attribute component memory or total I/O.
TASK13's reference/process/resource limitations apply to reused MeSh results.

Runs use 4096 MiB heap and one GC thread, serially, fresh process per arm;
filesystem caches and external interference are unknown. The three reused
natural references precede candidates, and their aiLib module bytes differ
because of an unused helper; the predictor and its consumed functions,
corrected heap and workload are unchanged. They are not contemporaneous or
identical-module reference controls. No final reference-block controls or
24 balanced rotations are claimed, and three observations cannot certify a
population p95. The sandbox did not expose cgroup limits/current or CPU quota;
`environment-observed-after-start.txt` records affinity and memory observed
after launch, not per-attempt preflight. Prior TASK13/14 full-size runs provide
bounded-workload evidence but no proof of a permanent effective memory limit.

The new MaSh screen was launched with `python3 -B .../screen-009/run.py`;
MePo used `bash .../run.sh`; both exited 0. Schedules, retained natural rows,
drivers, state heap hashes, output logs and per-attempt clocks are alongside
the reports. Input hash checks pass after both runs. The TASK14 final-source
receipt matches the consumed observation/delta/API sources; its Holmakefile
was subsequently corrected in predecessor review. The new consumed source
hash receipt was captured after the first MaSh process started and verified
after the run, so it is not represented as a prospective timing receipt. MePo
started later on the same unchanged source. TASK14's affected
`bin/build -t --seq=tools/sequences/upto-parallel` and focused tests are reused;
this task's only repo edit is documentation, and `git diff --check` passed.

## State size, update and reset for TASK16

The TASK14 public verified-proof run used the fixed 8,192-row input and
recorded R/G/M respectively: 1,179,744 / 4,406,764 / 9,842,098 incidences;
9,821,496 / 42,817,469 / 91,610,420 semantic payload bytes; 9,527 / 37,274 /
77,762 premise updates; 108,128 / 407,447 / 883,430 document-feature updates.
Its cumulative observation-update median/p95/max were 7.783/13.584/23.688 ms,
7.758/10.161/105.141 ms, and 7.947/10.931/105.141 ms. The next NB ranking was
0.120492 / 0.149400 / 0.393109 s. Public M reset took 6.125 ms once and next
ranking 28.355 ms; this is not a reset distribution. Its peak process VmHWM
was 3,435,900 KiB. Input/source hashes were recorded after its first checkpoint;
the exact retained source and that provenance limitation are documented in
TASK14. These measurements include verification/publication, not save costs.

The TASK10 pure-delta run independently measured R/G/M semantic bytes
9,897,334 / 43,120,961 / 92,220,658 and additional reachable words
2,967,764 / 11,940,183 / 25,620,726 over E, with VmRSS 516,236 / 592,452 /
706,068 KiB and process peak 2,806,864 KiB at M. Payload differs from the
public run's provenance; these are not serialized sizes or isolated transient
update peaks. Pure M add median/p95/max was 0.289/0.829/422.603 ms; one M
reset measured 0.003 ms at timer resolution. Source hashes were not captured
before and after that benchmark; see TASK10 handoff. Neither run measures
save/load or a persistence format. Full inactive evidence counts toward the
8,192 observation/document, 512 feature, 128 premise, 4,096 per-observation
incidence, 16,777,216 total incidence and 128 MiB semantic payload limits.
An over-limit transaction is rejected without discarding accepted data. TASK10
exercises exact and just-over incidence/count/payload limits; TASK14 confirms
M+1 rejection and reset. No claim of unbounded growth or unmeasured durability.

All task-launched processes have ended. The small task-owned overlay uppers and
raw logs are retained for review and reproducibility; no other task's worktree,
heap or historical evidence was removed.
