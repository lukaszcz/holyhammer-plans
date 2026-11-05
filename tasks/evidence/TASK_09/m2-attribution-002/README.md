# TASK09 second M2 screen and attribution

The fixed epoch completed all 12 serial slots with clean owners, supervisor
and clock checks. Its independently audited [completion](../warm-timing-epoch-launch-001/COMPLETED.json),
[manifest](../warm-timing-epoch-manifest-001/MANIFEST.json), and
[report invocation](../warm-timing-report-invocation-001/RESULT.json) bind the
[report](../warm-timing-report-result-001.json), SHA-256
`515095066275687615a162c4dba071dfe6dbdd84524a982bb7e686b8c4e90dac`.
The [previous screen](../m2-attribution-001/README.md) and its failed attempts
are retained separately.

The M2 numerical gate fails: pooled candidate warm median ratios fail on all
8 goals, ranging from 1.244 to 1.495 against natural reference; pooled warm
p95 fails on 4 of 8 goals. Pooled charged-first and process-to-first median
and p95 comparisons pass: the median ratios are 0.671 and 0.776 respectively.
One reference-block warm p95 drift diagnostic, for `divides/ALL_DIVIDES_0`,
exceeds the final protocol threshold. Those final-only thresholds are
reported as diagnostics at M2, not added as an M2 gate. A separate noise
assessment remains limited by three candidate processes and sequential correlation;
this screen is not final performance qualification or task completion.

For each goal, every candidate process median exceeds every one of the six
natural process medians. Natural before/after block medians differ by at most
0.97% across the eight goals; the single p95 drift diagnostic above is 26.8%.
This supports the observed median failure despite measured block drift, without
a causal or statistical significance claim.

The tested candidate source checkpoint is `fb9f07b1e003568a4d97251b1ee2c8bc2752633a`.
The [same-current semantic comparison](../warm-profile-compare-result-001/REPORT.json)
reported no differences; it is untimed and makes no performance claim. The
[epoch authority](../warm-timing-epoch-authority-freeze-001/AUTHORITY.json)
binds the current composed runtime, descriptor sources, native dependencies,
phase inventory, semantic inputs, and plans. Full-entry preflights for all
three arms and the 12-slot epoch were independently audited.

For attribution, median each goal's retained warm components across its arm's
processes and calls, then take the median across the eight goals. Natural setup
is 13.56 ms and ranking 62.77 ms; candidate setup is 6.53 ms, ranking 70.01 ms,
and validation 27.04 ms. Candidate ranking includes freshness; validation
includes both an explicit check and resolution. The code performs repeated
context and namespace checks on these paths, consistent with the measured
increment, but these component values do not isolate the cost of individual
scans or prove causation. They are not the per-goal gate calculation.

Per-arm process medians are shown below. Batch is the eight-goal batch, not a
per-goal gate. RSS and block counts are direct HOL `wait4` values. Byte figures
are the last available periodic `/proc` samples, not final I/O totals.

| Arm (processes) | Batch (s) | Peak RSS (KiB) | Input / output block operations | Sampled read / write bytes |
| --- | ---: | ---: | ---: | ---: |
| Natural (6) | 0.723 | 3,189,848 | 0 / 178,256 | 0 / 91,267,072 |
| Candidate (3) | 0.914 | 3,237,568 | 0 / 178,280 | 0 / 91,279,360 |
| Matched (3) | 3.097 | 3,725,064 | 0 / 178,256 | 0 / 91,267,072 |

All runs retained samples without reported sampling errors. A sampled zero is
not proof of zero total I/O. Values cover the direct HOL process including
qualification and audit work, not its full process tree or host-wide activity.
The report retains per-slot resource observations and raw evidence; the
[slot supervisor receipts](../warm-timing-epoch-launch-001/) identify the
associated owner result directories.

Cold means a fresh process, not a cold filesystem cache. Parent timings use a
monotonic clock; child phase timings use the runtime clock and are monitored for
observable discontinuities with finite sampling. Matched-reference results are
diagnostic and do not replace the natural-reference denominator.
