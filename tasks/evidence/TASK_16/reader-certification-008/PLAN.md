# Proposed fixed-M witness attribution: independent review required

No M attribution run has been launched. The proposed single trial uses the
reviewed current 8192-observation snapshot, receipt and pre-restore oracle,
the fixed 286-import order and exact first-goal/ranking inputs from
`../public-cold-boundary-001`. It starts the rebuilt instrumented
`hol.state0`, replays the required first 44 import names, dynamically loads the
public consumer, imports the 279-theory profile, verifies the pinned
286-event root, restores and publishes through `mash_initialize`, then runs
public selection, selection_check, selection_resolve and the full expected
ranking check. The original harness also requires its post-result source/goal
and public-owner oracle, resource markers, before/after input hashes, process
group cleanup and exit checks. A failure invalidates the sample. The existing
`trial.py` and `pre-exec.py` are copied unchanged; `launch.sh` only targets
this isolated runtime and its local pre-exec script.

`stage/TheoryReader.sml` adds wall-clock cumulative counters around the actual
one-read input/conversion, per-file SHA-256, ordinary HOLsexp/raw decoding,
bootstrap seal, its nested aggregate SHA-256, and live closure checks.
`stage/AllBindingAuthority.sml` times receipt reading/parsing, the two exact
snapshot read/hash passes together, codec decode/rebind, live referenced-
binding certification, and total authority restore. `PublicMain.sml` prints
those counters after the first resolved ranking and before the mandatory
post-result oracle; `cold-main.sml` prints counters already in the two-import
kernel heap before replay. `analyze.py` requires exactly one set of markers,
checks their order and expected 2/286 import and 8534 binding counts, and
rejects an invalid underlying trial. Its parser selftest passes.

The first two import counters are measured during the separate kernel heap
build and serialized into `hol.state0`; the remaining 284 are measured in the
trial process. They are not a single observed end-to-end cold process. The
fixed 42-import replay is an experimental reconstruction, not evidence that
normal production startup currently has this behavior. This prototype still
assumes the trusted current loader/receipt, deterministic controlled replay,
serialized callers, immutable files and no unreported raw namespace bypass.
The first two events and pre-exec setup do not become ordinary-process startup
measurements merely because the counters are reported.

Counters are elapsed wall time with timer and allocation instrumentation;
there is no paired uninstrumented run of this new build. The per-file digest
and aggregate ledger digest are distinct. Ordinary read/conversion and raw
parse/decode counters are shown for context and must not be added to witness
cost as if baseline code did not decode. Seal hash is included in seal time.
Reader closure-check time overlaps authority certification and other restore
work; authority total contains its component phases. Do not add these nested
numbers. Context-fence tick and command-observer bookkeeping are not separately
attributed. The snapshot counter includes both read-and-SHA passes; codec
decode is ordinary persistence work, not a witness-specific increment. A
single sample cannot establish p95 or production TASK16 acceptance.

`timing-inputs.sha256` freezes the 897 mapped inputs before a prospective run.
It derives from the earlier reviewed 889-input cold-boundary receipt, retargets
the private runtime, omits the unused `hol.state` removed by the kernel build,
and adds the instrumented stage and attribution scripts.
`mapped-differences.tsv` contains the nine changed compared entries: the
instrumented reader signature/source, authority and PublicMain/cold-main
sources, rebuilt kernel heap, and retargeted launch. All other mapped hashes
match the prior receipt. The fixed source snapshot/receipt/oracle and task
inputs remain unchanged. `input-check.log` verifies the resulting frozen
receipt. The actual runtime copies of the staged source were checked for
identity.

The narrow `../reader-certification-005/small.log` check starts in the actual
instrumented kernel heap, observes two already-loaded files, replays to 44,
and seals that closure. Its one sample reported 37,505 bytes / 1,470 µs SHA
for the two heap imports, 1,592,509 bytes / 6,804 µs cumulative SHA for 44,
and 178 µs seal including 114 µs aggregate SHA. Raw decode was 932,911 µs;
this is ordinary theory work, not a witness increment. Separate epoch 007
small public-fixture tests passed and emitted authority counters, but they
include multiple success and rejection calls and are not an M measurement.
Earlier missing-sigobj, source type and load-order failures are preserved in
epochs 002, 004 and 006. The full compatible sigobj profile was restored in
one non-overwriting batch after the kernel-only rebuild.

Before any prospective run, independently review this plan, instrumentation,
input mapping, marker analyzer and trust limits. If approved, run exactly one
fresh process in the serial slot using `./trial.py NEW_OUTPUT_DIRECTORY`, then
`./analyze.py NEW_OUTPUT_DIRECTORY` only if the trial reports success. The
original fixed M fixture and runtime must remain unchanged. Retain the trial
logs/results and perform cleanup only after the consumer is finished.

The isolated runtime is `/tmp/task16-witness-timing-current`, scratch is
`/tmp/task16-witness-timing-tmp`; both are owned by this attribution experiment.
The original `/tmp/task16-corrected-current` and fixed fixture were not changed.
