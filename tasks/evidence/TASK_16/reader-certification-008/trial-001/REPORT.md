# One fixed-M witness attribution diagnostic

The one reviewed trial completed with exit 0. Its input receipts checked before
and after; the public restore, fixed-goal ranking, selection check and resolve
completed; both post-result source/goal and public-owner checks succeeded; and
the harness confirmed process-group cleanup. `result.json`, `output.log`,
`input-before.log`, `input-after.log`, `analysis.log` and
`witness-attribution.json` retain the raw evidence. No unchanged retry was run.

The instrumented authority's elapsed wall counters were:

| Work | Time |
| --- | ---: |
| Receipt read and parse | 30.024 ms |
| Two snapshot read and SHA-256 passes, combined | 599.480 ms |
| Codec decode/rebind | 24,888.200 ms |
| Extract and certify 8,534 live bindings | 656.763 ms |
| Entire authority restore | 26,181.343 ms |

The binding-certification counter covers referenced-identity extraction,
qualified binding checks, theorem metadata construction and its nested
context/closure checks. The final manifest comparison and other overhead are
inside the whole restore but outside that counter. Codec decoding is ordinary
persistence work and must not be added again as witness-specific overhead.
The two snapshot passes include reads as well as hashing. These component
measurements are nested in the whole restore; they are not independent costs
to add to it.

For the actual reader path, the counters reported 286 files and 10,984,584
bytes. Per-file SHA-256 was 33.639 ms in total: 1.470 ms for two files recorded
while `hol.state0` was built, and 32.169 ms for 284 files in the trial process.
The aggregate ledger seal was 1.517 ms, including its 0.449 ms SHA-256. Four
live closure checks totaled 4.076 ms, overlapping authority restore and
certification. Reader one-read/conversion was 221.413 ms and ordinary raw
parse/decode was 6,532.487 ms. These latter operations are ordinary theory
work, not additional SHA cost. The controlled 42-event base replay is not a
measurement of an existing normal production startup path. The prebuilt two
imports and the 284 process imports were sampled in different processes, so
their sum is an attribution aid, not a single continuous cold-start result.

Externally measured process-to-first-resolved was 75.198485641 s,
pre-exec-to-first-resolved was 75.181361503 s, and post-theory-to-first-
resolved was 37.040001874 s. Against the separate TASK15 M median 1.10
ceilings, process time was 17.915369640 s below 93.113855281 s; the
conservative pre-exec upper bound was 11.687161503 s above the 63.4942 s
charged-postload ceiling. That upper bound also charges ordinary base replay,
so it neither establishes a comparable charged-postload pass nor proves a
budget failure. The boundaries, instrumentation and runs differ. One sample
cannot establish p95.

The first resolved result was provisional: the source/goal and public-owner
oracles finished 48.385933389 s later, at 123.584419030 s from process start.
That interval includes two complete oracle checks and associated work; it is
not separately attributed and cannot be subtracted or halved as an accepted
startup cost. The prototype publishes before that post-result check, so this
trial is not evidence of a verified-before-publication implementation or a
full normal-startup authority budget. HOL's reported peak RSS was 4,369,096
KiB; the 4096 MiB Poly/ML heap limit does not bound total process RSS. Direct
HOL `/proc` CPU counters include the later oracle; launcher wait4 statistics
are not HOL CPU or RSS.

The SML counters are instrumented elapsed real-time samples. Each
`Time.toMicroseconds` conversion truncates a measured interval by less than
1 µs when its interval is nonnegative; accumulated short-event totals can
therefore undercount by up to the number of measured events in microseconds.
The clock source, monotonicity and resolution of Poly/ML's real timer were not
independently established. Scheduling, instrumentation and allocator overhead
are included, and this is not a paired uninstrumented comparison. The
external Python harness separately checked CLOCK_MONOTONIC and its time
namespace, but that does not establish the properties of the SML timer.

The fixed source state and receipt are a trusted current-installation fixture,
not historical authority. Reader graph coverage, deterministic replay,
controlled external inputs, immutable trusted files, caller serialization,
SHA-256 collision resistance and no unreported raw namespace/loader bypass
remain assumptions. Local theory revision lineage, production atomic
publication, p95 and full cold-start or TASK16 acceptance remain unestablished.

The attribution-only runtime and heap were removed after the trial. The input
hashes were checked successfully immediately before and after execution, as
recorded in the retained logs, but the temporary runtime entries in
`timing-inputs.sha256` cannot now be independently rehashed. The pretrial
`SHA256SUMS-pretrial` is retained; the current `SHA256SUMS` is a retrospective
inventory including the results and report, not a pre-run seal.
