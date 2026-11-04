# Fresh-process readiness harness

Build `readiness-process.exe` with Holmake in this directory. The public
`../../tools/hammer-readiness` driver prepares a sealed experiment and runs
bounded batches. Actual whole-stdlib measurements and acceptance gates are
Phase4 TASK31; the TASK29 fixtures do not establish performance results.

Create a certified `hhTheoryInventory` inventory, a file containing one
selected theory name per line, and a goal TSV batch with these five fields:

```
identity<TAB>theory<TAB>theorem<TAB>filter<TAB>requested-count
```

Supply a JSON configuration like `test-data/readiness-config.example.json`.
Use absolute paths, valid generated per-theory bases, and an existing committed
user journal with nonempty evidence belonging to `store_id`. `kernel_files`
seals additional executable/heap/runtime files used by the native image;
the executable itself is always sealed. Selected theory outputs
(`.dat/.uo/.ui/.sig/.sml`) and the full selected parent closure are derived
from the inventory.
All five required outputs are sealed beside the exact declared `.dat`; the
unmunged loader stem is checked against ordinary, sigobj or `.hol/objs` layout.
Missing required outputs fail initialization and recertification.
`theory_files` seals supplemental non-theory dependencies; it does not replace
automatic selected-output sealing.
The runtime environment is fixed rather than inherited: explicitly include any
required HOLDIR or runtime GC settings. The default supplies only a fixed PATH.
Describe OS page-cache conditions honestly; the driver does not evict caches.

```
../../tools/hammer-readiness init /absolute/run-root /absolute/config.json
../../tools/hammer-readiness run /absolute/run-root --batch-size 4
../../tools/hammer-readiness report /absolute/run-root
```

Initialization copies inputs and prepares the exact compatible committed
model in an unmeasured fresh native process. Every measured process gets a
new private copy of its setup. The four conditions are valid base/empty
initial delta/no assembled cache, valid base/nonempty delta/compatible cache,
matched canonical evidence with all derived integer inputs removed, and
missing/stale base fallback. An absent `fallback_base` supplies an
empty root; provide stale generated files to select that recovery case.
Integer removal covers base-adjacent `.integer-v*` files and the whole per-user
cache; the worker also disables derived cache reads in that condition.

Post-load readiness includes source capture, committed publication, the actual
public selector construction and every requested ranking. Its retained durable
model must match the sealed committed delta; a ticket or temporary fallback
cannot be readiness. The parent also records launch-to-certified-ready receipt,
an upper bound that includes executable/heap startup, certification and
transport delay. Theory loading and worker post-load timings remain separate.
TacticToe is not exercised by this driver; its pre-hook time is explicitly
null.

`seal.json` binds inputs, executable/kernel, machine CPU/memory, OS/filesystem,
goal batch, exact delta and runtime environment. `observations/*.json` retain
complete raw outcomes and receipts; `runs/` retains worker logs and setup maps.
Resume/report recertifies these files before using them. `report.json` contains
all observations, median, nearest-rank p95 and exact matched data/model/count/
pool/ranking comparisons. It declares the condition1/2 10-second engineering
budget and labels the gate `not-assessed-TASK31`. Failed/incomplete outcomes
remain visible and never establish gate success.

Cancellation uses a private parent-owned path and a finite worker deadline,
followed by bounded TERM/KILL and exact-child reap. Once the exact child is
reaped, its numeric leader/group ID is never signalled again. Output drains
for at most the sealed `cancel_grace_seconds` interval after retirement;
an inherited writer exceeding it closes the stream and invalidates the sample.
Native fixtures also use
an explicitly sealed `READINESS_CANCEL_BASE_ROWS` threshold to interrupt the
first actual fallback row; those probes are separate from readiness samples.
No privileged cache-dropping commands are required.

Ordinary selftests cover timings, statistics, actual primitive counters and
cancellation, reset-only delta rejection, and 80 simulated raw observations.
`./extended-selftest` includes the `task29` native fixture: base generation for
all actual imported sealed sources, a committed kernel-theorem proof, four
fresh public-path workers and a separate real fallback cancellation probe.
These are small fixture contracts, not whole-stdlib benchmark evidence.

Service retirement preserves an actual thrown shutdown exception separately
from its diagnostic text. Measurement, cache preparation and fixture
preparation use the same typed retirement operation. Incomplete retirement
cannot certify readiness or successful preparation.

After the final SIGKILL attempt the monitor accepts actual wait/RSS receipts
for one sealed cancellation grace interval. If the leader remains unobserved,
it raises an observation failure and the owner independently attempts bounded
retirement and state cleanup. EOF alone never supplies a retirement receipt.

Owned signal delivery is drained with finite zero-time waits before caller
handlers and the original mask are handed back. If persistent signal primitive
failures prevent confirmation, the invocation fails and retains owned signals
blocked; diagnostics explicitly record uncertainty. It never reports normal
restoration or a successful observation from that state.

Guarding delivery continues through a failable mask handoff, including an
operation that changes the actual mask before raising. Caller handlers are
restored last. Any unresolved recovery reacquires guards before attempting a
reblock; uncertainty never substitutes for actual guarding or blocked delivery.

Fatal-signal fixtures use an independent Linux isolation owner. Its scope
protects fork registration, bounds real observation and cleanup, and retires
admitted orphaned workers through genuine waits. A saved child fence protects
unrelated resources. Every child branch exits even if its result report fails.

Fixture acquisition records its original fork/registration/identity exception
before attempting mask restoration. Later restoration/cleanup faults remain
secondary; successful acquisition followed by a first restoration fault still
fails with that actual first cause.

Startup retirement may change signal delivery only after the invocation has
acquired signal ownership and retained the original mask. Partial initial
snapshots keep caller delivery state intact while independent acquired-resource
disposal preserves the original failure. Fixture resource proxies delegate real
context entry and the original exit exception triple, retaining real closure
and exception semantics through normal log digest and later boundary faults.

The independent fixture owner also separates read-only initial snapshots from
acquired signal authority. Failed initial queries preserve caller-blocked
pending delivery without mutation or draining. Complete snapshots register
authority before actual handler setters; uncertain restoration retains that
authority. Independent acquired child/adoption/subreaper retirement remains
unconditional, finite and based on genuine waits. Isolated controls retain
queued caller signals and partial-setter recovery alongside every earlier
ownership boundary fixture.
