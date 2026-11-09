Independent actual-result verdict: **valid engineering FAIL**. All 57 native
processes and their semantic validators completed normally, but 29 of 512 latency
decisions fail. All 66 reference-validity decisions pass. No unresolved audit
discrepancy was found; the performance failures remain open acceptance issues.
No retry, threshold change or TASK18 completion is justified by this result.

The retained audit_actual_003.py was executed once against the closed actual003
epoch. It imports no benchmark tools and launches no child. Its result is
MATCH: 483/512 latency,66/66 reference validity, 57 normalized/raw rows, 9120 warm
calls, no reported validity errors and the original serial deadline met.
The owner reports controller primitive EXIT1 from tool session57935, consistent
with a valid performance failure. The existing completed verify ran once,
also EXIT1 with zero native, validator or other children; its stdout equals
the original report byte-for-byte and complete.json remains unchanged.

This is normal completion: original analysis.json and complete.json exist.
The audit pins frozen controller cc625b23d and its schema, verifies exactly
the declared three raw Decimal clock durations per row become their exact
str values, and compares every other clock field unchanged. Numeric equality
is also checked. All 171 permitted conversions match. No recovery adapter or
reconstructed completion is used. The old002 serialization EXIT2, recovery
and valid FAIL remain separate retained history.

The audit verifies the frozen manifest/seal, complete seal's exact row-file
coverage, starts, done markers, raw/output/validator hashes and actual launch
arguments/environments. It checks primitive success, timeout/interruption/OOM
flags, resource limits and memory/disk preflights, serial process/validator
ordering and the original deadline. Completion was 6727503829199748ns, before
the original 6731638427376468ns deadline. There is no deadline extension.

All 48 candidate and 9 reference sections are matched to their declared slots.
Public first rankings, all warm rankings, learned snapshots, state prefixes,
load outcomes and NB capture counts match the fixed independent oracles.
Each process has one cold call and 20 rounds of all 8 goals. Parent-cold and
postload-cold arithmetic is recomputed from actual event receipt times and
raw clocks, including public restore/setup and the declared ordinary-import
exclusion. The candidate preload is the actual 0.040399 seconds with 14 calls;
reference ordinary accounting retains its EnumType/279-theory ledger.

Non-marker output remains counted: 11 lines per candidate and 180 per reference,
2148 total. Inspected representative output contains ordinary compiler/theory
warnings, ReferenceContext creation and reference theorem-loading messages.
Those lines remain in the raw receipt/time stream; they are not deleted from
timing evidence. Exact semantic section counts and completion still pass.

Using 50-digit Decimal arithmetic and the unchanged nearest-rank rules, the
audit independently recomputes every decision's sample count, statistic,
ratio, ceiling and pass flag. All 512 latency and 66 reference decision keys
have exact required coverage. Parent cold passes 128/128, postload cold 104/128,
and warm 251/256. The exact 29 entries, including ratios, match the owner's
FAILURE-DETAILS-003.json without omission.

| Failing group | Decisions |
| --- | ---: |
| MeSh/G postload cold | 8 |
| NB/M postload cold | 8 |
| MeSh/M postload cold | 8 |
| MeSh/E warm p95 | 3 |
| MeSh/R warm p95 | 1 |
| MeSh/M warm p95 | 1 |

Each cold group fails pooled median/p95 and first-goal median/p95 for
integral/gauge', gcd/IS_GCD_MINUS_R and seq/SEQ. Warm failures are
MeSh/E transfer/right_unique_EQ (ratio 1.12745), HolSmt/real_div_smt_rdiv
(1.12531) and divides/ALL_DIVIDES_0 (1.34644), plus MeSh/R
transfer/right_unique_EQ (1.20535) and MeSh/M transfer/right_unique_EQ
(1.17722). Displayed ratios are rounded; exact values and all 29 decision
records are in INDEPENDENT-AUDIT-003.json. The worst cold ratio is 1.62235
for MeSh/M, first-goal seq/SEQ median, against the unchanged 1.10 ceiling.

Comparison with 002 is diagnostic only. Both have 29 failed decisions, but
the sets differ: NB/M warm transfer/right_unique_EQ p95 is no longer failing,
while MeSh/R on that warm decision newly fails. The remaining 28 decision
keys coincide. Neither historical measurements nor historical denominators
replace current003 reference measurements or its acceptance rules. The result
does not identify which implementation bucket dominates current costs.

The already reviewed source/runtime/input binding is final003 at source
de95f9e463c559e8494e999fc0b1506cfbe14c0b, with normal010 closure and the exact
two-phase candidate/reference preparation. Reviewer performed no new native
experiment, qualification, broad inventory or runtime copy during this audit.

| Artifact | SHA256 |
| --- | --- |
| audit_actual_003.py | `2b0292104d52b0e18725792b591ab591f34458b30192a6bf038e0efe0d718f0c` |
| INDEPENDENT-AUDIT-003.json | `d6a0b7915c5c9766eeb2087cbc89c473eb8409030609acc78d7f5eb43853fb30` |
| actual003 analysis.json | `72fe9be2a85397ef48b463dd5b58fff717e3632c7b2b8cb027b92629736be3e5` |
| actual003 complete.json | `feaabf801c04e8bc874580de71e68d5e70e65c2086aa928aaf8be4e1a73bcb8a` |
| actual003 manifest.json | `66be8398d96413761e439b228b385e69c30081ff2eca0f95207d4253e7298ebb` |
| actual003 RUN-EXIT.json | `4525e229f8ed630651562bac93841d1fcd82f08fd7f56437d83f8de9395701b5` |
| actual003 COMPLETED-VERIFY.json | `24f8f4acd3fa6e061218c7cdb1856c69d4f515589f47dd68dc6fd54e35214383` |
| FINAL-RESULT-003.json | `a6b535d0ab7d33cc37acca3d04fed01001ac577b49e6b57c141594303edd1c9a` |
| FAILURE-DETAILS-003.json | `811ecbce422fbd24e8fbf78b56db017c21ba6bc4b192ebea0fbc6253a4832cdc` |
| FAILURE-COMPARISON-002-003.json | `309bb44285a20265c573cf7eb8a1918ce709ee608a1389d3ff3fad3f8bafbb95` |

Actual epoch: `.agent-files/artifacts/task31/reference-refresh/epochs/task18-engineering-final-003/`.
Owner result/details: `.agent-files/task18-lifecycle/.agent-files/task18-engineering-57-001/`.
Reviewed 2026-11-09 by independent reviewer normal008_review.
