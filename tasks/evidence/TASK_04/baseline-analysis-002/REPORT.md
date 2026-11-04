# Profile005 exploratory reference observations

Six frozen reference processes completed: three natural develop kNN, followed
by three matched-input reference processes. Each made a first call, an eight-
goal batch, and five real warm rounds of all eight goals. All retained rankings
match the independently qualified audit; all six full audit files have SHA256
`b2bb819b08734fa0d72466dafa7323b45bbf33148bc24e81d4e716a381ea187d`.
The matched input is the exact natural candidate export. This is reference-only
baseline evidence, not a replacement result or a final acceptance comparison.

`ANALYSIS.json` contains the exact raw values, all per-process/per-goal
summaries, output hashes, resource counters and receipt references. It was
produced by source commit `a9f267976124905e64252aef09d44f0f07396246` using the
pinned v1 `contract_math.py` SHA256
`6693c422747c005eede8eb9cf1a9aae3df55df8462908f5ffd07371a2201f10c`.
`STARTED.json`, `EXIT.json` and test logs record the source-verified command,
interpreter, before/after source identities and successful 38-test suite.
The analyzer replays the source-pinned supervisor seal checks, including
resource controls and recorded limits, and verifies each driver command,
working directory and environment. It rejects interrupted owners, surviving
process groups and observed live or unknown descendants. It also checks plans,
source/authority pins, clocks, raw log/audit/resource hashes, event order,
limit-128 goal identities and exact retained rankings; it excludes no rows.
Process ownership checks cover the observed owned group, not the entire host.

Values below are seconds, rounded for display only. The exact Decimal inputs,
medians and nearest-rank p95 values are retained in `ANALYSIS.json`. Cold and
batch entries have n=3 per arm, so p95 is the maximum. Every cold first call
uses the first declared goal, `integral/gauge'`; these data do not establish
all eight first-goal guards. Warm entries pool five calls per goal in each of
three processes (n=15); their p95 is also the maximum. The repeated calls are
not 15 independent processes and do not establish a tail distribution.

| Boundary | Natural median / p95 | Matched median / p95 |
| --- | ---: | ---: |
| Parent process to entry | 6.569478 / 6.715978 | 6.671986 / 6.686676 |
| Parent process to first complete result | 37.079248 / 37.212350 | 35.998964 / 36.085415 |
| First post-load result | 2.466099 / 3.401833 | 0.424230 / 0.467285 |
| Explicit theory load and attachment | 27.241509 / 27.896961 | 28.899220 / 28.988995 |
| First-call setup | 2.288279 / 3.296620 | 0.318644 / 0.360859 |
| Eight-goal batch | 0.710859 / 0.730755 | 3.042147 / 3.137036 |
| Parent whole process, including post-timing audit | 62.620543 / 63.287354 | 78.264665 / 86.714388 |

| Goal | Natural warm median / p95 | Matched warm median / p95 |
| --- | ---: | ---: |
| integral/gauge' | 0.116811 / 0.164419 | 0.419413 / 0.439059 |
| gcd/IS_GCD_MINUS_R | 0.090902 / 0.135086 | 0.397183 / 0.413829 |
| seq/SEQ | 0.087067 / 0.130734 | 0.390501 / 0.409351 |
| bool/BOOL_CASES_AX | 0.065962 / 0.108312 | 0.364870 / 0.395247 |
| sigma_algebra/IN_PROD_SETS | 0.072852 / 0.117386 | 0.387651 / 1.560512 |
| transfer/right_unique_EQ | 0.054807 / 0.056620 | 0.366579 / 0.403113 |
| HolSmt/real_div_smt_rdiv | 0.068625 / 0.106220 | 0.384439 / 0.610327 |
| divides/ALL_DIVIDES_0 | 0.073633 / 0.109180 | 0.381616 / 0.401427 |

The matched view attaches already-extracted candidate features and recomputes
TFIDF on each call; natural develop normally reuses its ancestor-frequency
cache. Warm setup medians were approximately 0.0123–0.0126 s per goal for
natural versus 0.290–0.328 s for matched. The matched view's shorter first
post-load result and longer warm calls therefore describe different adapter
work; it is not an alternative candidate performance result or a reason to
inflate the natural reference denominator. The first and last cumulative
`/proc/self/io` snapshots per process, and the individual setup, feature and
score/dependency times, are retained in the machine-readable analysis.

GNU time maximum RSS was 2,798,712–3,618,872 KiB for natural and
2,892,180–2,986,808 KiB for matched. Its filesystem inputs were 0 or 16 blocks
and outputs were 181,864 blocks for each process; these are GNU time blocks,
not bytes. Whole-process RSS/I/O includes the post-timing audit. `/proc` byte
counters are cumulative and cached-I/O semantics differ. None of these is a
per-component RSS measurement.

All six owner receipts report a clean process group and stable monitored clock;
the largest recorded monotonic-vs-raw delta was 19,919 ns, and the largest
sampling gap was 52,524,446 ns. Sampled available memory remained at least
60,154,032,128 bytes and sampled available disk at least 190,289,281,024 bytes.
Pressure-stall cumulative counters changed on all six rows; these include
shared-cgroup activity and cannot be attributed to the measured process. No
change in the recorded CPU-throttling or memory-event counters was observed by
the analysis. OS cache state and unrelated host activity remain unknown. The
matched `sigma_algebra` warm maximum of 1.560512 s and all other slow values
are retained, not filtered; their causes are unproven.

Three fresh observations per arm characterize only this small initial screen.
They cannot certify p95 tails, final 24-process/480-warm requirements, all
first-goal rotations, nonempty states, non-kNN selectors or a `<=1.10` product
comparison. Population/loader provenance, independent oracles and the frozen
state and later certification gates remain separate obligations.
