# HOL4-selection-performance-v1 — frozen contract

**Adopted autonomously at TASK_04 exit, before replacement implementation.**
Normative numerical manifest: [contract-v1.json](contract-v1.json).
It is immutable: later tasks may pin new implementation/runtime identities,
not change its ceiling, workloads, arithmetic, states or noise allowances in
response to replacement results. No human approval is needed. The old artifact-
specific four-condition/80-run and ten-second protocols are **superseded, NOT
passed**. Old TASK_32 remains paused in its original epoch.

## 1. Matched workload and reference

Reference pin: `cccaa27d7099cbadc886983020cbe745db7793f3`. Use the retained
279-theory ordered input, eight readiness goals, limit **128**, freshly created
empty `ReferenceContext`, pinned true-feature schema and ordinary dependency
policy. Exact source/input/runtime hashes and commands are in the frozen plans
and [REPORT.md](REPORT.md). This is an **expanded ordinary selftest runtime,
NOT a stock-develop executable measurement**. The ordinary corpus is rebuilt
against the pinned kernel, not grafted onto incompatible historical revisions.

The measured population is **27,587 admitted rows**, in the exact natural
`create_thmdata` sequence; 29,376 raw bindings, 1,567 alias groups, no stale
bindings. Preserve real score-only heap ties, goal-based admission and ordinary
one-level dependency expansion, same-order name deduplication and final limit.
Do not sort/deduplicate candidates just for agreement. The reference contains
all genuine aliases admitted by that policy; dependency results may name facts
outside the admitted population. Learned examples do not add candidates or
change ordinary dependencies. Exact goal/feature/candidate/weight/dependency
and kNN result parity is a correctness gate, not a timing tolerance.

**Use natural public kNN as the matched end-to-end reference when the exact
inputs agree**, as independently demonstrated here by byte-identical natural
and explicit matched audits. Every reference call includes `create_thmdata`,
true goal features and `thmknn_wdep`. Do not use the slow TSV adapter to inflate
the warm budget: it recomputes whole-population frequencies on every call,
whereas develop normally caches ancestor frequencies. Conversely TSV attachment
uses already extracted features, so its shorter post-load cold time is not a
measurement of natural theorem-data setup. It is a diagnostic isolation arm,
not the end-to-end acceptance denominator. Both views remain published.

Final TASK_23 must verify the actual replacement inputs before calling them
matched. A different input population/order/schema/context is not automatically
approved by this contract: report it, preserve it verbatim, and resolve the
semantic mismatch before certification. Never coerce inputs for agreement or
silently replace the fixed workload with a cheaper population. Targeted changed-
context tests use both implementations on the same deliberately changed HOL
context, with the same source-identical public reference; no old TSV or stale
reference may stand in for new facts.

## 2. Required boundaries: no hidden setup

For **each method kNN, MePo, NB/MaSh, MeSh**, and each normal state below:

1. **Cold parent process-to-first-result**: monotonic parent start immediately
   before launch to receipt of the flushed complete first ranking. Includes
   native startup, heap restore, ML dependencies, ordinary theory/context
   load, attachment, theorem features/frequencies, requested-method setup,
   state restore/compatibility and output emission. Fresh process, one method;
   never a method following another selector.
2. **Cold charged post-theory-load first result**: starts when ordinary theory/
   current/namespace setup is complete, before theorem-data/method setup and
   any learned restore. Include any requested-method preprocessing, learned
   restore or special attachment performed earlier during loading by adding
   its measured duration here, as well as charging it to parent cold time.
   Ordinary common kernel/theory loading remains separately reported. No work
   moves outside a gate merely by changing the initialization phase. No ticket,
   partial ranking or asynchronous unready state is a first result.
3. **Warm public call**: unchanged library, real repeated complete public calls;
   includes context/freshness checks, goal features, requested setup, scoring
   and dependencies. Do not divide a batch time or return a cached ranking.
   Restoration is not repeated, but any real per-call storage/setup is charged.

Also report process-to-entry, explicit load/attachment/preprocessing, components,
all-goal batch, per-goal behavior, whole-process wall/RSS/I/O, actual restore,
update/save/reset/restart timings. Batch and RSS/I/O are diagnostic, not an
alternative latency gate. Reference whole-process RSS/I/O include post-timing
full audits. Unsupported per-component RSS, scoring/dependency splits and host
power-loss guarantees are not claimed. State I/O assumptions explicitly.

## 3. Numerical decision and per-goal guard

At **both cold boundaries and the warm public boundary**, require independently:

```
median(candidate) <= 1.10 * median(matched kNN)
p95(candidate)    <= 1.10 * p95(matched kNN)
```

No arbitrary absolute allowance, subtraction of common loading/setup, rounding
before comparison, epsilon, slow-row trimming, winsorization, best-of-runs,
four-selectors-versus-one comparison, or cross-state averaging is allowed.
Positive finite raw seconds are parsed as Decimal strings (precision 50),
reference and candidate statistics computed separately; display C/R only after
that. Zero/missing/nonfinite reference latency blocks the comparison. An even-n
median averages the two middle sorted observations. Empirical p95 is the
one-indexed sorted element **ceil(95*n/100)**, with no interpolation. Executable
arithmetic and boundary tests: [contract_math.py](contract_math.py),
[test_measurement.py](test_measurement.py).

Cold aggregation uses **24 fresh observations/arm**, balanced across all eight
possible first goals: three fresh processes for each original-order cyclic
rotation. Compute the two statistics on all 24 cold observations, AND require
the same two inequalities for each first-goal group separately (n=3, p95=max).
This small per-goal guard is deliberately strict, but is not a per-goal tail
estimate. Warm aggregation is **per goal**, using **20 full ordered rounds per
process**, i.e. **480 calls per goal/arm**. All eight goal groups must pass;
cheap goals cannot conceal a regression. Pooled/equal-weight goal summaries
may be reported but cannot override a failed goal or cold boundary.

For n=24, p95 is element 23; for n=480, element 456. Three samples' p95=max is
only exploratory, and even final p95 is a finite-sample decision protocol, not
a population-tail/confidence/independence guarantee. GC/scheduler variance is
real call cost, not a timer-error allowance.

## 4. Counts, matrix, order, noise and restart

Initial architecture screen: **3 fresh/arm, 5 warm rounds/goal/process**.
Full-profile engineering screen: **3 fresh/arm, 20 warm rounds/process** at
each state and requested method; median/p95 inequalities are screening gates,
not final certification. Include all fixed goals. Final normal-state matrix:

| State | Evidence records | Methods | Fresh/method | Warm/goal/method |
| --- | ---: | --- | ---: | ---: |
| E | 0 | all four | 24 | 480 |
| R | 1,024 | all four | 24 | 480 |
| G | 4,096 | all four | 24 | 480 |
| M | 8,192 (supported maximum) | all four | 24 | 480 |

Corresponding learning-independent natural/matched kNN reference needs 24
fresh processes with the same rotations and rounds; it may be shared across
methods/states since its inputs and work do not depend on learned evidence.
That is **384 candidate + 24 reference = 408 processes** before any justified
sharing of genuinely identical kNN/MePo state arms. Such sharing requires
TASK_23's explicit consumed-work/isolation proof, not assuming restore is free.
Cold trials already contain warm calls; TASK_25 can reuse them at unchanged
identities after TASK_24, rather than run a duplicate warm matrix.

All agent-controlled trials/builds/bulk work are serial; internal ordinary
build parallelism is bounded and never overlaps timings. Cold is fresh process,
not cold OS/filesystem cache. No eviction, privileged host probe, exclusive-
machine receipt or host-wide process census is required. Record observed
cgroup limits/current usage, CPU quotas/set, heap/GC, cache labels and available
I/O before each attempt. Unknown host interference alone is not invalidity.

Baseline evidence found <=3% repeated-median drift at most goals, <2% cold
median drift, but per-process warm p95 differences up to **1.41x** at small
n=20. This justifies 480 warm calls rather than treating 20 as a tail guarantee.
Timer fields resolve microseconds; warm calls cost ~50–150ms, so observed
variation is dominated by execution/GC/scheduling, not rounding error.

Final reference-only validity controls: arrange the 24 reference processes in
three blocks of eight (one first-goal rotation each), before candidates, at
the midpoint, and after. Compare **every pair of reference blocks**: max/min
median <=**1.05**, p95 <=**1.10**, at each pooled cold boundary and at each
per-goal warm boundary. Additionally max/min of the three reference cold values
for each first goal <=**1.10**. These are validity checks, NOT an extra candidate
allowance. Fix candidate order: E,R,G,M each kNN,MePo,NB,MeSh in the first half;
reverse this arm order in the second half. Each arm's first-goal order is the
same eight cyclic rotations repeated three times. TASK_23 enumerates exact
slots and midpoint before any final trial.

Identity mismatch, lost required clocks/output, failed/timeout/interrupted row,
OOM, or effective memory-limit/CPU-quota/heap/GC change invalidates an epoch.
Do not success-filter. A reference-noise-invalid epoch is retained in full and
cannot pass performance. At most **one complete new epoch**, after documenting
improved observable conditions, is permitted without revisiting preflight.
Never retry an epoch merely because candidate ratios failed when reference
controls were valid. A valid failure requires an implementation fix, affected
tests and a new runtime/preflight epoch, not a changed threshold. No unknown
host condition requires user approval; unreliable measured evidence does block
certification until actual conditions/evidence are corrected.

Restart preserves completed/pending/failed rows and first receipt bytes. A
started row without receipt is interrupted, never automatically substituted.
Any correction consumes a new plan/output root. Freeze exact consumed source,
module graph, runtime, goals, candidates, state and clocks before each epoch;
never edit them while the runner consumes them.

## 5. Nonempty construction and bounded supported growth

[freeze_states.py](freeze_states.py), [state-fixture/selftest.sml](state-fixture/selftest.sml)
and the frozen qualification/semantic workload use **actual checked anonymous
proofs composed from real human-source statements**, not predicted premises or
experiment outcomes. [STATE_CORRECTION.md](STATE_CORRECTION.md) records why the
uncommitted ordinary-proof-rescan draft was rejected before adoption.

Qualify source facts in admitted order: exclude all eight query bindings,
definitions/userdefs and pure-logic conclusions; require intact, complete
ordinary proof/premise resolution, original dependency count <=20 and nonempty
non-pure learned premises. For each eligible source, its original dependency
count fixes support size max(2,min(20,count)). Take that many consecutive cyclic
eligible sources and form their actual kernel-checked LIST_CONJ proof. Extract
its real anonymous goal features; reject an existing ordinary/previous goal
or dimension overflow; retain the first 8,192, then fixed prefixes. This yields
genuinely additional observations, not duplicate ordinary baseline proofs.
Support-size distribution comes from real proofs; the workload is a declared
synthetic composition, NOT an effectiveness or minimized-hammer dataset.

No candidate/ranking is changed. Learning-only premise alias resolution uses
exact structural goals; ordinary kNN dependencies remain untouched. Inherited
eligibility, pure-logic filtering and the source-proof count limit 20 are not
relaxed by the larger generic record caps below. Task 10 must reconstruct the
exact LIST_CONJ structural goals/supports and compatible theory revisions,
recheck eligibility and counts, without adding anonymous kNN neighbors. This
is diagnostic workload evidence, **not a persistence representation**.

| Prefix | Feature occurrences | Premise occurrences | Feature-premise incidences | Unique premises |
| ---: | ---: | ---: | ---: | ---: |
| 1,024 | 113,903 | 9,911 | 1,282,660 | 1,051 |
| 4,096 | 414,806 | 37,912 | 4,554,954 | 4,218 |
| 8,192 | 870,100 | 75,563 | 9,568,327 | 8,525 |

Learned-input bounds (including retained inactive evidence and provenance):
8,192 distinct observations and goal-feature documents; <=512 features and
<=128 distinct resolved premises per observation; <=4,096 feature-premise
incidences per observation; <=16,777,216 total incidences; <=128 MiB total
semantic UTF-8 payload; learned cell increment <=8,192. No limit implies a
format or a model-array layout. Beyond ANY bound, explicitly reject the update/
load transaction with a Limit outcome, preserving prior valid memory and file;
never silently drop/prune observations or claim unbounded growth. Boundary
and overflow tests must exercise exactly-at and just-over limits. A caller may
explicitly reset/prune; inactive observations remain charged to the same caps.

E/R/G/M are all normal performance states. kNN/MePo must honor declared state
controls without initializing NB/learned counts; their state-independent work
can share evidence only if actually equivalent. NB and learned MeSh use the
same verified observations without adding anonymous kNN neighbors. Compatible
cold state restore/compatibility must fit the SAME startup budget. Warm
nonempty calls cannot hide a deferred restore outside first result.

Also freeze targeted integration coverage: duplicate proof/provenance merge;
a distinct proof for the same structural goal; anonymous checked proof;
failed/unverified observation; new theory and changed/reverted revision;
namespace aliases; Context.restore; incompatible inactive evidence/reactivation;
update/reset/relearn; explicit save then restart; unsaved reset versus reset+
save; malformed/unsupported/corrupt/read-only state; pre-/post-publication
failure, interruption/exceptions; only caller-serialized operations (no
multiwriter promise). Use existing directory selftests/oracles. At R/G/M record
at least three timed update/save/load/reset operations and compatible restarts,
plus actual bytes/RSS/counts. Recovery/corruption is separately labelled, not
normal readiness or an excuse to remove successful ordinary-state samples.
Reuse applicable TASK_10/14/17/18 evidence under its identities. No arbitrary
new save-duration allowance enters the selection gate; compatible restore is
already gated, other operation costs are disclosed and bounded by the 600s
trial timeout/resource envelope, not claimed instant or power-loss safe.

## 6. Resource, cost and evidence reuse envelope

Current observed parent limit is 32 GiB, not a permanent guarantee. Use an
actually effective **4096 MiB maxheap, one GC thread**; require >=8 GiB effective
memory limit and >=4 GiB observable headroom outside the heap, or stop preflight
and resolve resources without silently reducing the workloads. Reference peak
RSS ~1.8–2.0 GiB, including audits; this leaves bounded non-heap/state headroom.
The 24 GiB ceiling is not an allocation target. Supported dimensions above
bound work but do not assert an unmeasured memory/performance pass for future
algorithms: every state still must pass its screen before persistence.

Expected full final matrix **5.7–8 hours** at observed 40–53s/process (warm=20
adds roughly 10s to shorter runs); reserve ~42 GB uncompressed evidence plus
4 GiB free working disk, or >=12 GB with lossless completed-audit compression.
Record original/compressed hashes; reconstruct exact bytes for consumers.
Per-trial timeout 600s; a timeout is failure, not a censored sample. Task 23
must recalculate remaining cost from applicable engineering measurements and
stop rather than spend blindly on failed architecture. Reference-only sharing
is intentional; comparisons never sum four requested methods against one kNN.

Build/semantic evidence is reusable when the consumed components remain
unchanged. Final timing reuse additionally requires the exact runtime, inputs,
boundaries, rotations/round counts, serial conditions and valid reference
controls. The present nine natural/three diagnostic-matched processes establish
baseline scale/noise, **not final samples** (different schedule and no final
replacement runtime). Source fixes invalidate affected observations, not
unrelated library proofs. Documentation-only edits do not justify a rebuild.
