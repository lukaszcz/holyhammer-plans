# Independent engineering006 result review

**MATCH: valid FAIL, 484/512 latency and66/66 reference-validity PASS.**
The task remains open. All57 processes completed and their57 validators exited
zero. There are57 raw rows,57 validated rows,57 cold calls and9,120 warm calls;
all fixed semantic ranking/state oracles match. Reported errors are empty and
the original hard serial deadline was met. Controller primitive EXIT1 denotes
the valid failed latency result, not a failed process or invalid reference.

The unchanged independent audit was executed once, without importing
benchmark tools or launching native children:

`python3 -B audit_actual_003.py <engineering-final-006> INDEPENDENT-AUDIT006.json`

Its source SHA256 is
`2b0292104d52b0e18725792b591ab591f34458b30192a6bf038e0efe0d718f0c`;
the audit command exited0 and produced [INDEPENDENT-AUDIT006.json](INDEPENDENT-AUDIT006.json).
No timing rerun, new qualification, source inventory or new audit framework
was introduced.

## Exhaustive fixed failing groups

Every latency ceiling remains1.10. Postload groups below each contain eight
failed decisions: pooled median/p95, plus median/p95 separately for the three
fixed first goals `integral/gauge'`, `gcd/IS_GCD_MINUS_R`, and `seq/SEQ`.

| Method/state | Boundary and scope | Failed decisions | Observed ratio range |
| --- | --- | ---: | ---: |
| MeSh G | postload, pooled and three first-goal groups | 8 | 1.173083–1.200044 |
| MeSh M | postload, pooled and three first-goal groups | 8 | 1.569222–1.597976 |
| NB M | postload, pooled and three first-goal groups | 8 | 1.445147–1.471628 |
| MeSh E | warm pooled p95, transfer/right_unique_EQ | 1 | 1.312407 |
| MeSh R | warm pooled p95, transfer/right_unique_EQ | 1 | 1.184750 |
| MeSh G | warm pooled p95, transfer/right_unique_EQ | 1 | 1.236539 |
| MeSh M | warm pooled p95, transfer/right_unique_EQ | 1 | 1.255395 |

These are all28 failures. Parent boundaries pass128/128; postload passes
104/128; warm passes252/256. By method, kNN andMePo each pass128/128,
NB passes120/128 andMeSh passes108/128. The audit preserves every failed
full-precision decision and its fixed identifier; no smaller cohort or changed
denominator is used.

## Actual evidence and completed readback

The independent audit recomputed all512 latency and66 reference-validity
ratios, medians/p95s, sample counts, exact coverage sets and decision booleans
with the unchanged Decimal arithmetic. It checked frozen manifest/controller
identity, completion/row seals, all raw process/validator receipts, serial
ordering/deadline/resource floors, timestamps, output/validation identities,
fixed oracles, all cold/warm semantic traces and learned snapshots. The shared
actual preload remains0.050198s from14 ordinary calls.

The root's one completed zero-HOL controller verify exited1 with the same
valid FAIL report. Its before/after analysis, completion and run-output hashes
are equal and match the actual files. Its stdout matches the original run;
its stderr is empty and all recorded stdout/stderr hashes match. The initial
wrapper filename collision stopped at exclusive output creation before any
controller/HOL launch; the distinct-name completed verification was executed
once. The receipt records that distinction explicitly.

The existing completed verifier supplies actual frozen-input readback; the
independent audit then checks the frozen identities against actual rows,
validation output and semantic oracle assets. The reviewed006 binding and
protocol remain unchanged: source aa4ba,44 actual module records,41 reused and
3 changed preimages, same57 schedule/512+66 gates and17 tools. Historical005
INVALID61/66 and004 VALID FAIL485/512 retain their original status and receive
no acceptance credit from this result.

Final immutable result identities:

- manifest: `0ce580eb690f4209a30b19dcff847d23c7ad1ed093ac2a419050c2e149d9eacf`
- analysis: `304f306080d0e1e0df5acdb434f3565794dde6c6b487346370b49ec4c5688e9d`
- complete: `ea23c9c0f344b9f229894b7f3b8394bda0d535bd3d71349198ef6304d495ed33`

No audit discrepancy was found. Engineering006 is a valid failed screen,
with no task-completion or latency-acceptance claim. A bounded source repair
and new frozen epoch are required before another timing attempt; repeating
this unchanged candidate is not acceptance work.

Audit SHA256: `83fcae283d546c6f6bf927cacf741f8fd56d6ddd8e7eaa715067dc84082bdb34`.
Completed-verify receipt SHA256: `f5e257f97eb90509652ac98b6ca75fb43859f58d36ba82984c2ad3520267cbc5`.
