# Independent actual005 result review

Verdict: INVALID due to an unstable reference cohort. The unchanged independent
audit matches the report exactly: 61/66 reference-validity checks pass and five
fail. All 57 normalized/raw rows and their semantic validators completed, the
original deadline was met, and 9120 warm calls remain covered. There is no
unresolved audit discrepancy. The 484/512 latency passes and 28 failures are
diagnostic only; this epoch supports no candidate performance acceptance or
valid candidate-failure conclusion.

Ran the existing `audit_actual_003.py` exactly once, unchanged at SHA256
`2b0292104d52b0e18725792b591ab591f34458b30192a6bf038e0efe0d718f0c`,
through its ordinary CLI with actual005 as the input and
[INDEPENDENT-AUDIT-005.json](INDEPENDENT-AUDIT-005.json) as the exclusive output.
The audit completed EXIT0 with `audit=MATCH`, `reported_status=INVALID`,
`status=INVALID`, `deadline_met=true` and
`reported_errors=["unstable reference cohort"]`. This is normal completed
evidence using original analysis/completion files, not recovery.

The five failed positions below are zero-based indexes into the original
`report.reference_stability` array. Ratios here are rounded for readability;
the exact Decimal50 ratios, original values and decisions are retained in
the independent JSON. Every ceiling is the unchanged 1.10.

| Position | Scope | Boundary/goal | Statistic | Ratio |
| --- | --- | --- | --- | ---: |
| 23 | blocks 0,2 | postload | p95 | 1.1150508052 |
| 33 | blocks 0,2 | warm sigma_algebra/IN_PROD_SETS | p95 | 1.3280569526 |
| 43 | blocks 1,2 | postload | p95 | 1.1039389709 |
| 53 | blocks 1,2 | warm sigma_algebra/IN_PROD_SETS | p95 | 1.3297243297 |
| 61 | first goal integral/gauge' | postload | max/min | 1.1412039064 |

Last-block reference `slot-54` is rotation 0 with first goal `integral/gauge'`.
Its postload value is 11.672068521 seconds, the high value in the failed
postload comparisons; its sigma warm p95 is 0.098498 seconds. This identifies
the relevant observed position without attributing a host or source cause.

The existing audit independently recomputes all 512 latency and 66 reference
decision keys, sample counts, medians/nearest-rank p95 values, ratios, ceilings
and flags using Decimal precision 50 and ROUND_HALF_EVEN. It pins the unchanged
controller/schema, accepts only the three declared Decimal clock-duration
fields becoming their exact strings, and preserves every other clock field.
All 171 permitted clock conversions and numeric equality checks match.

The same audit verifies the frozen manifest/seal and exact row coverage;
starts/done/raw/log/output/semantic-validator hashes; actual argv/environment
and working directories; process/validator serial ordering, primitive success,
timeouts/interruption/OOM/resource bounds and preflights; and the original
deadline. Fixed-oracle first/warm rankings, learned snapshots, state prefixes,
load outcomes and NB capture counts match. Each row has one cold call and 20
rounds over eight goals. The actual preloaded cost is 0.045242 seconds with
14 calls; all 2148 non-marker output lines remain retained and charged.

Read the owner's primitive RUN-EXIT and exact-one completed-verify receipts.
Controller and verify both exit 2, consistent with completed INVALID status.
COMPLETED-VERIFY records exactly one verify with zero native, validator or
other children, byte-identical run/verify stdout and empty stderr. No second
controller verify, native execution, qualification, source inventory, new
audit code or framework was run by this reviewer. The unchanged audit imports
no benchmark tools and launches no child.

Analysis/completion hashes match root's initial pins, the owner's before/after
verify pins, the audit's pins and this reviewer's final targeted readback.
No source, frozen input, control, old receipt or runtime was modified.

| Artifact | SHA256 |
| --- | --- |
| INDEPENDENT-AUDIT-005.json | `4269d2fc7cb5b6a3683c182e86704d91ce00141424bb6b7663251f5e9da09f32` |
| actual005 analysis.json | `404a5df84da7589c90343e33f4be228eb8e59f827f2d58e827a54fed9d58a2ba` |
| actual005 complete.json | `4b4effa1a41cd7d7cc49183c6f6b9e6285e881e480681967f2be2fdac110142e` |
| actual005 manifest.json | `7547c4748b6631a5a3b37d3d5b51a8692292459708f57375fda0138b0dd32e57` |
| actual005 COMPLETED-VERIFY.json | `4c6195cf7c60042bd50281db801f02c37fc4297cd8b3bbba42df0688ecb583b7` |

Actual epoch, relative to MAIN:
`.agent-files/artifacts/task31/reference-refresh/epochs/task18-engineering-final-005/`.
All preceding epochs, including actual004's valid FAIL, remain unchanged.
This closes the read-only actual005 arithmetic audit while preserving INVALID
status and the lack of performance acceptance.
