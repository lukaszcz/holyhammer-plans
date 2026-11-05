# TASK09 M2 screen and attribution

The third fixed epoch completed all 12 serial slots with clean owner and
supervisor receipts. The frozen report, independently reproduced, is
[`timing-screen-report-003.json`](../timing-screen-report-003.json), SHA-256
`87a4e304351646f1555a3b22f377e5377c3056127bc98c13483660c9a2b2a198`.
The [epoch completion](../timing-epoch-launch-003/COMPLETED.json),
[freeze manifest](../timing-epoch-freeze-003/MANIFEST.json), and
[report invocation](../timing-report-invocation-003/RESULT.json) bind the
execution and analysis. The two earlier failed epochs are retained and are not
included in this report.

The screen fails: candidate warm median and p95 ratios fail on all eight goals.
Pooled warm median ratios range from 2.45 to 4.05; pooled warm p95 ratios range
from 2.15 to 4.21. Both process-to-first and charged-first pooled cold
comparisons pass. Four reference-block warm p95 drift diagnostics exceed the
final protocol thresholds; those thresholds are diagnostics at M2, not extra
M2 gates. Noise remains a qualification concern. This is not task completion
or a final performance qualification.

For diagnostic attribution, taking the median over all retained per-call warm
components gives natural setup 13.8 ms and features/ranking 64.8 ms, versus
candidate setup 109.3 ms, ranking 78.4 ms, and validation 57.1 ms. These are
pooled component summaries, not the per-goal gate calculation or a controlled
causal experiment. Candidate ranking includes a freshness check. The candidate
implementation repeatedly checks theorem inventories, including namespace and
dependency sources, and reconstructs some capture data; it also performs
linear lookups during name resolution. These are hypotheses for investigation,
not demonstrated isolated causes of the slowdown.

Per-arm process medians from the retained report are shown below. Batch is the
measured eight-goal batch, not a per-goal gate. RSS and block operation counts
are direct HOL `wait4` values. Byte values are the last available `/proc`
sample in each process, so they exclude activity after that sample and are not
final totals; a zero sampled `read_bytes` is not a claim of no I/O.

| Arm (processes) | Batch (s) | Peak RSS (KiB) | Input / output block operations | Sampled read / write bytes |
| --- | ---: | ---: | ---: | ---: |
| Natural (6) | 0.683 | 2,989,950 | 0 / 178,256 | 0 / 91,267,072 |
| Candidate (3) | 2.066 | 4,250,372 | 0 / 178,280 | 0 / 91,279,360 |
| Matched (3) | 4.054 | 4,352,472 | 0 / 178,256 | 0 / 91,267,072 |

All twelve runs retained samples without reported sampler errors. These values
cover the direct HOL process, including qualification and audit activity, not
a process tree or host-wide memory and I/O. They do not isolate selection cost.
The report retains every per-slot sample and resource record; the corresponding
slot [owner receipts](../timing-epoch-launch-003/) and raw result directories
remain available for detailed investigation.

A possible direction is to reuse derived capture data only after exact state
and namespace validation and to index captured theorem names. Any change must
preserve rebinding, stale context, dependency, alias, ordering, and replay
semantics at every public boundary; it requires separate review, regression
coverage, and fresh qualification. Poly/ML namespace state is mutable outside
`Context`, so context identity alone is insufficient.

Fresh-process timing does not mean a cold filesystem cache. Parent timings use
a monotonic clock; child phase timings use the runtime clock, monitored for
observable discontinuities with finite sampling. Direct-HOL wait4 records peak
RSS and block operation counts. `/proc` byte counters are periodic observations,
not final totals, and unavailable or partial sampling is recorded as such.
Matched-reference results are diagnostic and do not enter the natural-reference
denominator. Full raw inputs, per-call output, audits, and owner records remain
under the existing epoch evidence directories.
