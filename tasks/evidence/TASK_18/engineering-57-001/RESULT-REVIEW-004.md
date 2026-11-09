# Independent actual004 result review

Verdict: valid engineering FAIL. All 57 rows and semantic validators completed
normally. The unchanged independent audit matches all decisions: 485/512
latency checks pass, 27 fail; all 66 reference-validity checks pass. Reported
validity errors are empty and the original deadline was met. No unresolved
audit discrepancy was found. TASK18 performance acceptance remains open.

Ran the existing `audit_actual_003.py` exactly once, unchanged, using the CLI
in [AUDIT-REUSE-004.md](AUDIT-REUSE-004.md). It completed EXIT0 and produced
[INDEPENDENT-AUDIT-004.json](INDEPENDENT-AUDIT-004.json) with `audit=MATCH`,
`reported_status=FAIL`, `status=FAIL`, 57 normalized rows, 57 raw rows and
9120 warm calls. The script imports no benchmark tools and launches no child.
No new controller verify, native execution, qualification, framework or
inventory was run by this reviewer.

This is normal completed evidence, not recovery: original `analysis.json`
and `complete.json` exist. The audit pins the reviewed controller/schema,
permits only the three declared Decimal clock-duration fields to become
their exact string values, and compares every other clock field unchanged.
All 171 allowed conversions and numeric equalities match. Source remains
the previously reviewed audit hash `2b0292104d52...`, without an actual004
adapter or any change to denominator, clock or timing arithmetic.

The audit verifies frozen manifest and completion-seal coverage; each raw
row, start, done marker, log, declared output and semantic validator hash;
actual argv/environment/working-directory; primitive completion, process
resources, timeout/interruption/OOM flags; serial process/validator ordering;
resource preflights; and the original deadline. Public first and all warm
rankings, learned snapshots, state prefixes, load outcomes and NB capture
counts match the fixed independent oracles. Each row has one cold call and
20 rounds of eight goals. Actual preloaded cost is 0.040204 seconds with 14
calls. Raw output noise remains retained and charged: 2148 lines total,
11 per candidate and 180 per reference.

Using Decimal precision 50, ROUND_HALF_EVEN and the unchanged nearest-rank
rules, every required sample count, statistic, ratio, ceiling and pass flag
matches. All 512 latency keys and 66 reference-validity keys have exact
required coverage. Parent cold passes 128/128, postload cold 104/128, warm
253/256. The 27 exact failed entries and their ratios remain in the independent
JSON, grouped as follows:

| Failing group | Decisions |
| --- | ---: |
| MeSh/G postload cold | 8 |
| NB/M postload cold | 8 |
| MeSh/M postload cold | 8 |
| MeSh/E warm p95 | 1 |
| MeSh/R warm p95 | 1 |
| MeSh/M warm p95 | 1 |

Each cold group fails pooled median/p95 and first-goal median/p95 for
`integral/gauge'`, `gcd/IS_GCD_MINUS_R` and `seq/SEQ`. Warm failures are
MeSh/E `divides/ALL_DIVIDES_0`, MeSh/R `transfer/right_unique_EQ` and MeSh/M
`transfer/right_unique_EQ`. No historical samples or denominators substitute
for current004 reference measurements. The valid failures do not authorize
a rerun, relaxed threshold or TASK18 completion.

Read the owner's primitive RUN-EXIT and exact-one COMPLETED-VERIFY receipts.
Both native controller and completed verify exit 1, consistent with valid
performance failure. The completed verify records zero native, validator
or other children, byte-identical original/verify stdout, and empty stderr.
This reviewer did not run another verify. Analysis and completion hashes
match the initial pins, owner before/after pins, the audit's pins and the
reviewer's final readback; neither changed.

| Artifact | SHA256 |
| --- | --- |
| audit_actual_003.py | `2b0292104d52b0e18725792b591ab591f34458b30192a6bf038e0efe0d718f0c` |
| INDEPENDENT-AUDIT-004.json | `b604010259f6bb138b5d44f440752ad802d1906912e3499ccd91a1bbf560625b` |
| actual004 analysis.json | `4eaa57678c0bed72736974e76b4fa819078b17f4134edb69c62814e6f6904226` |
| actual004 complete.json | `712774ada8a942b4e2c75639039181f63e9b2384d630bb9024041a94c13c2b03` |
| actual004 manifest.json | `a492e017893b65f5d90af2f2c931d3c7750a79b0756e4fe6bb931d2b7dd15c52` |
| actual004 COMPLETED-VERIFY.json | `d6bdbc8f1b0b9e13021c8cb16b11a8beab97200715a35f1c44a4ca5702cea354` |

Actual epoch, relative to MAIN:
`.agent-files/artifacts/task31/reference-refresh/epochs/task18-engineering-final-004/`.
The prior actual003 483/512 valid failure and other historical outcomes
remain unchanged. This review closes the read-only actual004 arithmetic
audit; it does not claim implementation repair or performance acceptance.
