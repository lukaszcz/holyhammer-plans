# Independent warm-rank allocation review

Reviewed six-file commit `c9d2f8ec742bc8ef0809625ed77ed431e3d2c70a` against
selective seam `e8dba241d1`, whose selector basis is frozen ecb. **PASS: no remaining finding or required correction.** No native rerun, product edit,
broad inventory, qualification, or performance experiment was performed.

NB's shared range runner retains the original processor/8192 threshold,
two/four partitions, fork tree and exception-release order. Partitions cover
each row exactly once in ascending within-partition order. The ranker now
writes one request-local RealArray instead of shard vectors plus concatenation;
query preparation and each row's arithmetic are unchanged. All rows still
score before pool filtering, including malformed rows outside the selected
pool. Prefix sorting, unstable ties, caller pool order/repeats, unknown-name
filtering, and the nonpositive-bound shortcut are unchanged. Existing
fork_join joins every started worker before releasing an error; no started
writer survives sorting or unwind. The array does not escape the opaque
structure or immutable public diagnostics, and concurrent requests allocate
separate arrays.

MePo statuses retain exactly the three previous values in byte storage.
Fresh score/dirty arrays are zero-marked and generation starts at one, so the
first score cannot falsely hit. Live generations are 1..255. At wrap both
stamp arrays clear before generation one is reused; relevance status values
remain intact. Each dirty closure is consumed before the next generation
advance. Threshold retries retain generation and score reuse. All arrays
remain local to one ranking request; interruption discards that request's
state and cannot affect the context or another request. Eligibility, scoring
arithmetic, bonus/shadow handling, finite-result guard and ranking order are
unchanged. Public signatures are unchanged.

The NB fixture compares arrays to immutable vector scores, exact legacy
prefix ranking and existing independent formula/accumulator tests. It covers
8193 rows, two/four shards, signed-zero/nonfinite behavior, aliases, repeated
and unknown names, malformed excluded rows, concurrent requests and sibling
join on failure. MePo retains its independent full old scorer and existing
rich typed/shadow/bonus/retry fixtures. Direct byte tests check joint clearing
and 600 generation advances; the real ranking fixture checks 271 iterations,
old-kernel parity and the exact chain followed by a delayed final fact.

Initial validation failed because distinct-owner remote chain facts scored
zero and the unchanged iteration-five hopeless purge removed them. The
retained diagnostic reports six steps and exact old/new parity. The sole
correction changes long-fixture owner metadata to current theory Fixture,
providing small positive background relevance without changing production
source or fudge parameters. Frozen001-to002 changes only that test file.

The final delayed-fact assertion materially checks old relevance retention.
With the unchanged default weights, its score is approximately 0.61534 with
both the old first symbol and new final symbol relevant. Losing only the old
first symbol reduces it to approximately 0.45232, below the approximately
0.53844 threshold after 270 admissions. Thus the exact delayed-last output
would fail under that status-loss defect; shared theory relevance does not
make this check vacuous.

## Final receipt and reuse audit

The retained six-file patch is byte-exact the committed seam-to-candidate
diff, SHA256
`bbe76d91db01bf24dffa5ecd784d1188065d067ba4d249787e82510a59f920ff`.
All six retained final source/fixture files match the reviewed commit. Raw
001, diagnostic and corrected002 log copies match their reviewed originals.
Final diff whitespace passes and the corrected pedant log is empty.

There are exactly **1100 applicable NB PASS checks** before the explicit NB
completion in run001. The runtime reports 32 physical processors, establishing
actual entry into the numeric shard branches. Its continuation into the MePo
harness under the strict sequential shell chain establishes NB phase success.
The overall initial run remains EXIT1 due to the invalid long-chain fixture;
that failure and its six-step parity diagnostic are retained unchanged.

Corrected MePo002 contains exactly **54 PASS checks**, including the actual
`steps=271 parity=true actual=271 expected=271` trace and delayed-fact output
assertion, then the existing independent semantic workflow. RESULT records
corrected MePo EXIT0. Frozen001 and frozen002 differ only in the corrected
MePo test file; NB product, fixture, signature and borrowed runtime pins are
unchanged. Reusing the completed NB phase while rerunning the affected
two-process MePo workflow is justified. Applicable evidence totals **1154
checks**, with the failed epoch explicitly excluded as an overall pass.

No source defect was discovered. The invalid wrap-fixture expectation is
resolved by the bounded input correction and actual corrected evidence.
This completes independent source/functional review for the pinned candidate;
it establishes no performance gain, combined integration/workflow pass, or
TASK_18 engineering acceptance. The later normal014 workflow must validate
the integrated source.

Integration follow-up: all six files at lifecycle A `aa4ba06229` are
byte-exact the reviewed repair commit. This is a finite merge-identity check;
normal014 native validation remains pending.
