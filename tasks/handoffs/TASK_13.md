# TASK13 — current implementation and review status

Landed in main commit `5057a051b5`.
## Current implementation and evidence (projected-weight screen)

The historical handoff below records an earlier implementation and its historical
measurements. The current TASK13 implementation is the separate worktree
change based on the landed TASK11/TASK12 code and restoration correction.
`select_current` and `select_current_with_work` preserve ordered requests and
cache only completed exact method/count legs within one evaluation. MeSh uses
the completed MePo and MaSh legs, MaSh's remaining unknowns and conclusion
identity. Goal features and steep weights are shared lazily within the request;
no ranking survives it. The production paired path joins bounded numeric work,
keeps theorem/dependency work on the caller, and preserves failure and
interrupt behavior. None-only capture avoids constructing a kNN model; checked
resolvers retain alias, nonancestor, namespace and context freshness semantics.

The corrected-runtime selector suite (`focused-026.log`), NB differential and
freshness suite (`nb-focused-011.log`), and final scheduler suite
(`scheduler-final.log`) pass. They cover independent blend and public proofs,
single/batch and completed-leg reuse, actual-owner work, failed/interrupt
paths, scorer ties/rounding/duplicates/missing weights, alias and stale
bindings, and mixed nonancestor resolution. The final-source
`bin/build -t --seq=tools/sequences/upto-parallel` passed, including a real
965-second root selftest and its scheduler/NB fixtures; its logs and initial
failed attempts are retained in `../evidence/TASK_13/final-integration-001/`.

The fixed projected-weight engineering screen in
`../evidence/TASK_13/projected-screen-009/` passes **80/80** comparisons: three
fresh candidates in each of states 0/1024/4096/8192, eight goals and twenty
warm rounds, comparing cold process/post-load and each warm median/p95 against
three natural references. The worst ratio is 1.069495 (maximum-state transfer
warm p95); worst process and post-load p95 ratios are 0.602971 and 0.387950.
Every candidate completed real public selection, sharing, singleton and
independent blend checks. Per-process resource counters and raw observations
are retained in the archive.

The screen-009 measurements preceded formatting-only line wraps in `hhMash.sig`, `hhMash.sml`, `hhSelection.sml` and `holyHammer.sml`; their source hashes therefore differ from the final formatted source. The final integration build used the formatted source.

The natural references are the three fresh screen-005 observations. Their
reference predictor, corrected heap, executable and workload are unchanged;
the current aiLib module differs because an array helper was replaced by a parallel-array helper;
the reference predictor calls neither helper. Whole module bytes differ and the reference processes
preceded candidates, so these are not contemporaneous identical-module
references. The recorded screen is an engineering result, not a population
p95 guarantee. It records the 4096 MiB heap limit, one GC thread, monotonic
clock and end-of-process RSS/I/O, but not contemporaneous per-attempt cgroup
limits, available CPU/count, host CPU usage or load. TASK04 §4 final
certification must capture those conditions prospectively. Earlier failed and
interrupted epochs remain separately retained under `../evidence/TASK_13/`;
no failed run was discarded or relabeled.

## Historical handoff (earlier implementation)

The following preserved text describes an earlier implementation and is not the current task status or next-task sequence.

# TASK13 — accepted: exact MeSh, local reuse and passing per-state screen

Implementation: `task13-dependency-setup`, continuation of `7fec58f8d` and
`f17f55b62`, target develop. Current W=/tmp/holyhammer-task13-deps.
[Report](../evidence/TASK_13/repair/REPORT.md),
[seals/coverage](../evidence/TASK_13/repair/coverage.json),
[frozen preflight](../evidence/TASK_13/repair/PREFLIGHT-v6.md).

## Request/leg contract

- `select_current` / `select_current_with_work` preserve ordered requests and
  duplicates. Validate methods/counts before setup; memoize only COMPLETED
  exact method/count legs within that request. An exception aborts the whole
  request, never publishing a partial-ready rank. No request memo survives.
- Extract common integer goal features once; MePo keeps its distinct typed
  schema. Only requested methods/required legs construct data. Actual-owner
  isolation proves ordinary kNN/MePo never enter learning setup or read its
  publication. Explicit `select data` keeps caller weights/rows and empty NB;
  ambient calls use the current learned model. Matched singleton/batch results
  agree; distinct counts do not reuse unsafe ranking prefixes.
- MeSh blends completed MePo/MaSh, preserving original arithmetic, aliases,
  unknowns, nominations, induction exclusion, dependencies and ties. Equivalence
  compares alpha-equivalent CONCLUSIONS, not full sequents/hypotheses.
- Composite kNN resolves optional query weights once and fills the reference
  heap directly. Right-associated sums, all heap comparisons and duplicate
  extraction remain exact. Missing intersection weights fail even at zero
  cutoff; absent nonintersecting weights do not fail. Ordinary kNN unchanged.
- Library readiness requires completed weights AND dependency resolver for
  the actual NB library, not just metadata or an index. `mash_initialize`
  acquires/attaches/prepares without MePo; `mesh_initialize` includes typed
  setup. NB plans compile independently of typed setup; all started tasks
  join before return/exception. Both attachment and composite preparation
  finish before atomic NB publication; failed setup preserves the old model.

## Final implementation and coverage

Packed rows validate all merged cells, then fuse key/count/log emission with
shard-local paired caches. Only changed rows compile; unchanged rows share
baseline data. NB's unique-document DF reduction uses bounded private integer
shards and half-occupied exact-key buckets. No floating sum/order changes.
Ordinary dependency indexes build in <=8 context-pinned synchronous chunks,
retaining captured demand-time exceptions and caller pin on inline execution.
No shared AI/kernel/TacticToe semantics change, persistence/service/cache
hierarchy, retained worker or ranking I/O is introduced.

13,060 directory assertions/fourteen export goldens; 1,149 actual-owner
isolation assertions; three executable README workflow assertions; full gate
body compile-run guard; pedant/diff PASS. Independent blend, public explicit
assembly/weight, order/count/dependency, alias/conclusion-equivalence, Context/
namespace, exception/readiness, exact heap, packed-cancellation and uneven-DF
oracles pass. Final test sources/logs and actual runtime graph are sealed.
Reuse TASK07's broad build: no foundational/shared compiled invalidation.
TASK10/12/14 unchanged count/update/limit/observation evidence remains valid.

## Performance acceptance — not just fast kNN

V6: **480/480 inequalities PASS**. MaSh AND MeSh E/R/G/M each have three
fresh standalone processes, original279 theories/eight goals/n128/27,587
ordered candidates, twenty warm rounds/process. All exact oracle ranks,
original MeSh lists and state dimensions agree. All192 actual post-timing
multi-requests equal singletons with features1/kNN2/NB2/MePo1/MaSh1/MeSh1.
No other selector warms standalone cold/warm measurements.

Against EACH separate unchanged natural3/natural3/natural24 denominator,
median AND empirical p95 pass at BOTH cold boundaries and EACH warm goal.
Worst ratios: parent1.086376, postload.657414, warm.997461; ceiling stays1.10.
Read-only closure audit independently recomputes all gates and verifies seals.
This is engineering acceptance, not TASK15/M3 exit or final certification.
Historical references are not contemporary bracketing; small-n empirical p95
is not a population-tail guarantee. Sharing timing is diagnostic, not pure
memoization savings. Whole-process RSS/I/O includes later sharing/audits;
component RSS/I/O/transient peaks unsupported. Same4096MiB heap/oneGC and
both clocks charge all acquisition/setup/projection. Caches/host exclusive
status unknown. No save/restore/durability/effectiveness claim.

## Preservation, reproduction, commands

Failed v3 (40/480), v4 `7fec58f8d` (8/480), rejected bulk v5 `0ac6cb3c6`
(20/480), syntax failures and warm-result erratum remain retained. V5's
bulk-array/open-addressing implementation is NOT merged into the accepted
runtime. New epochs followed actual product changes, never unchanged retry.

Root disk temporarily fell below the unchanged output reserve; v6 outputs
used existing /dev/shm with ample observed memory/disk headroom, before freeze.
Inputs/runtime/references/heap/GC unchanged; no limit reconfiguration. Tmpfs
is volatile. Durable lossless archive, all281 entry bytes/targets verified:

```
/tmp/holyhammer-task13-deps-evidence/v6-evidence.tar.gz
sha256 26ca8548dce63579e9e9e34c46582af5108b95def89c89684159c4bc9694335f
```

Receipt: same directory `v6-archive.json`. Restore only if E is absent:

```
test ! -e /dev/shm/holyhammer-task13-deps-evidence &&
  tar -xzf /tmp/holyhammer-task13-deps-evidence/v6-evidence.tar.gz \
    -C /dev/shm
P=/tmp/holyhammer-task13-deps/.agent-files/tasks/evidence/TASK_13/repair
bash "$P/run.sh" "python3 -B $P/screen.py analyze"
```

Expected exit0/PASS. Wrapper aliases are REQUIRED; archived source snapshots
contain absolute legacy links. Retain W, compiled runtime and predecessor
inputs: this archive is not a relocated self-contained HOL installation.
Exact validation/freeze/run/seal commands are in the preflight/report. No
sources/tests/logs may change while a frozen harness consumes them. Doc-only
closure edits do not invalidate timings or require another broad build.

TASK15 current all-method reacceptance is next (TASK14 already accepted).
Audit reusable coverage for the changed NB setup/dependency paths first;
do not blindly duplicate broad checks. TASK16+ remain gated. All launched
processes ended. Retain task scratch/diagnostics/archives for reproduction;
no other task scratch/workers removed. Old TASK32/effectiveness stays paused.
