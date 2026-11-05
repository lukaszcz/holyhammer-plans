# TASK12 — current implementation handoff

Status: independently reviewed and landed in main commit `bd689b7d0f`. The
older handoff below describes a different historical implementation. The only
change after the recorded tests was removal of an extra trailing blank line in
`scheduler-test/selftest.sml`; it does not change executable behavior.

## Implementation contracts

- `hhNB` and `hhNBData` supply the immutable NB baseline, verified delta
  projection, scoring and bounded synchronous computation. `holyHammer.nb`
  uses the compact ordinary kNN population; public `holyHammer.mash` uses the
  full ordered captured binding population, including same-sequent aliases,
  for its NB baseline and kNN leg. NB and MaSh are initialized only when
  requested; ordinary kNN and MePo do not initialize NB.
- `nb_set_delta`, `nb_initialize` and `mash_initialize` attach compatible
  evidence and publish completed state/model pairs atomically after freshness
  checks. MaSh initialization builds its full baseline without building the
  compact NB or MePo model. An unchanged baseline is reused across delta
  updates. Mixed MeSh/MaSh dispatch keeps the legacy MeSh leg and routes MaSh
  to the direct published model.
- Baseline proof eligibility requires complete original evidence and at most
  20 raw dependencies; exact admitted saved identities determine baseline
  premises. Learning-only observations may project a nonadmitted captured
  premise to an admitted candidate with the same structural goal, preferring
  an exact admitted identity. Saved and anonymous subjects remain distinct;
  proof/document identity is not rewritten by alias projection.
- Production scoring preserves legacy positive, absent and negative
  accumulation order, floating-point association and score-only tie ordering;
  the algebraically rearranged historical scorer is not the public path.
  Numeric shards and the NB/kNN overlap are bounded synchronous work: every
  started worker joins on success, failure and interruption, with HOL context
  and theorem operations on the caller. kNN timing counters are
  nontransactional and can include attempted work if the NB leg fails.
- Token-only legacy service context transitions preserve compatible learned
  evidence through `Context.Data.same_except`, the private service-token
  witness, ordered binding checks and recontextualization. The comparison uses
  immutable wrapper identity, not deep comparison of mutable payloads: callers
  must serialize HOL/namespace access and avoid in-place payload mutation.
  Unrelated context, theory or binding changes retain the inactive/new-context
  behavior. No persistence, automatic learning hook or retained service is
  introduced by the direct selector.

The full public no-generation baseline is deliberately stable across delta
updates. Historical retained-generation models use a different canonical
training projection, so parity with that legacy mode is not claimed. The
legacy no-generation fallback can treat a resolved subset of incomplete or
oversized dependencies as eligible; the adopted strict original-evidence
policy intentionally differs on those cases. Matched eligible-input
comparisons and explicit alias cases, rather than blanket fallback equality,
are the relevant semantic evidence. See the current worktree's
`src/holyhammer/README-nb.md` for full formulas and public semantics.

## Isolated cost observation

A single current-source diagnostic on the rebuilt runtime loaded the fixed
279-theory provider and used a synthetic 32-observation verified state. The
compact NB pool contained 27,672 candidates. Its recorded wall times were:
compact library setup 36.760975 s; 100 independent additions to the same
32-observation state 0.000781 s total; 100 resets of that same immutable state
0.000001 s total (at timer resolution, not a reliable per-reset latency); 10
attachments 0.080050 s total; and 20 numeric NB top-128 rankings 0.278978 s
total. Observation verification and synthetic-state construction were outside
these operation timers. In the same process, after compact setup, full public
MaSh initialization with an empty delta took 10.142509 s and 20 public MaSh
rankings took 0.942479 s total. The MaSh setup can reuse context/data warmed by
the preceding operations, so it is not an independent cold-start figure.
These are single-run component observations, not medians, p95s or performance
gates; screen-008 supplies the full public cold/warm comparisons. Exact fixture,
commands, output and input hashes are under `cost-test/` in the current
evidence directory. The initial fixture type-error attempt is retained there.

## Evidence and runtime

Current evidence is in `../evidence/TASK_12/current-implementation-001/`.
`output-006.log` records the passing `bin/build -t
--seq=tools/sequences/upto-parallel` integration, including the root
selftest and separate scheduler/NB fixtures. `harness.log` records both
fixture targets passing after their dependency and failure-log fixes;
`focused.log` records context witness, unrelated-slot, mixed public scheduler,
32 active observations and repeated-rescan checks. Earlier failures remain
in the numbered logs.

Screen-008 used the rebuilt runtime and three **fresh** natural reference
processes, interleaved with three fresh candidates for each E/R/G/M state;
all 80 comparisons passed. Each process used the fixed goals and 20 warm
rounds. `screen-report.json`, `SCHEDULE.md`, `inputs.json` and the compressed
raw outputs retain boundaries, rankings, commands, resource observations and
hashes. State heaps were ordinary in-memory engineering checkpoints, with
restore and attachment charged to the measurement; they do not demonstrate a
persistence interface. Earlier screen results, including failed and
interrupted epochs, are historical evidence for their own runtimes and are
not reused as screen-008 reference timings. A performance screen is an
engineering comparison under its recorded conditions, not final certification.

The reusable rebuilt upper layer is `.agent-files/task12-runtime-upper-001`;
the evidence README lists its retained TASK07/TASK09 lower layers and base
runtime. It was moved unchanged from the worktree after measurement, so the
screen input record names its former path. The parent integration owns cleanup
once TASK13 and subsequent dependants no longer need this runtime. Temporary
state heaps, profiling helpers and worktree scratch have been removed; the
compressed evidence retains the necessary commands and observations.

Intended changes are the modified `src/prekernel/Context.{sig,sml}` and
`FinalContext-sig.sml`; `src/AI/sml_inspection/smlParallel.{sig,sml}` and its
selftest; and the modified HolyHammer sources, README and Holmakefile plus new
`hhNB*`, `hhMash*`, `hhMesh*`, `README-nb.md`, `nb-test` and `scheduler-test`
source files. `git status --short` in `.agent-files/task12-current` is the
exact current file list. TASK13 and later remain subject to their own gates.

---

# Historical handoff — prior TASK12 implementation

Implementation **7b57a9992**, following 513a4ea50 on `task12-nb-adapter`.
W=/tmp/holyhammer-task12-nb, E=/tmp/holyhammer-task12-evidence; PR targets
`develop`. Existing branch originated at pinned origin/develop cccaa27d7 and
integrated accepted TASK10/11. Historical worktrees/experiments are preserved.

This supersedes the erroneous acceptance at 513a4ea50: its wrappers cleared
an existing caller pin on singleton inline execution. No kernel API change:
all three wrappers propagate Context only to a NEW thread, leaving inline
calls in the caller's existing slot. Success, failure and nested paths are
covered under pinned A with conflicting ambient B.

## Contracts and interfaces

`hhNB`/`hhNBData`, `holyHammer.nb`, configured `filter=mash`, `nb_library`,
`nb_model`, `nb_set_delta`, `nb_initialize` remain requested-only. Ordinary
kNN/MePo never initialize or disturb NB. Full exact arithmetic, population,
eligibility, aliases, query accumulation and legacy Listsort ties are specified
in `src/holyhammer/README-nb.md` and `hhNB.sig` and unchanged by this correction.
Observations add no kNN neighbors/dependencies and rebuild no unchanged library.
Atomic publication follows completed evidence/model construction; failed work
leaves the old publication intact. Caller serializes with HOL mutation.

Canonical learned rows now merge once directly into numeric output buffers;
unordered/duplicate folds seed a private sparse fallback, corrections keep
dense scratch. Projection reuses temporary exact slot vectors; no mutable
builder/scratch survives publication. Count/score arithmetic/order is retained.
The algorithm changes followed two failed complete screens, not noise retries.

TASK12 explicitly reconciles its old unqualified “worker” wording: bounded
synchronous internal construction threads are permitted, all started work joins
and remains inside both cold clocks; no learning worker/service, retained pool,
product file I/O, persistence format, automatic restore or later-task hook.

## Accepted evidence

[Final report](../evidence/TASK_12/REPORT-pin.md) records full per-goal table,
setup/scoring/update/reset/reattach, RSS/I/O, exact commands and SHA anchors.

- `E/workflow-pin-v3`: exit0, **3,383 directory assertions**, 14 inherited
  goldens, exact documented public example exit0, **2,714 runtime identities**.
- `E/pin-fix-v5`: **72 actual private-wrapper cases**, real Context/parallel
  implementation, empty/singleton/two-task calls on any processor count,
  inline/forced, pinned/unpinned and nested success/failure.
- `E/pin-fix-original-v3`: unchanged independent singleton reproducer exit0;
  former failure is preserved. Actual public delta/NB/data singleton tests
  check the pin BEFORE outer scope exit, not merely ambient restoration.
- New count/replay oracles cover buffer growth, canonical/reversed duplicate
  and zero folds, callback-once and exact score/rank equivalence. Full public
  useful learning, unknown candidates, duplicate events, reset, stale/theory
  incompatibility and ordinary-method isolation tests pass.
- `E/screen-v6/analysis.json`: **all 320 unchanged median/p95 gates PASS**,
  E/R/G/M, three fresh public processes/state, twenty actual warm rounds
  (60 calls/goal/state), eight goals, limit128, plus separate attribution.
  All 32 ranking lists exactly match old screen-v3. Tightest margin .0182417s,
  M post-load p95. Historical reference drift is disclosed, not certification.
- Reuse unchanged corpus-v53, dependencies-v54b, affected AI tests and TASK06
  upto-parallel kernel/library build. Only holyhammer compiled sources changed;
  full affected directory/public checks re-run. h4pedant/diff checks PASS.
- Committed read-only checker:
  `.agent-files/tasks/evidence/TASK_12/verification/check_acceptance.py`. Native `run.sh`
  execution exit0 verifies seals without writes and independently recomputes
  320 Decimal50 gates plus exact public ranks/regression outcomes.

Current in-tree `summary-pin.json`, `coverage-pin.json` and
`workflow-runtime-pin.json` are exact final copies. Old summary/runtime and
REPORT.md refer to their own preserved epoch, not the corrected implementation.
`E/pin-acceptance-inventory.json` binds 577 closed new evidence paths; final
screen binds 4,916 consumed identities. Final coverage/runtime SHA anchors are
in REPORT-pin.md. Contract v1 is unchanged.

## Reproduction and retention

Use `bash W/.agent-files/tasks/evidence/TASK_12/run.sh 'COMMAND'`, not copied
native heaps outside their mapping. Cwd is W/src/holyhammer. Directory checks:
`../../bin/Holmake selftest.uo`, then `HOL4_Z3_EXECUTABLE=/bin/true
HHTASK07_AUDIT=E ../../bin/hol --gcthreads=1 --maxheap=2048 run selftest`.
Documented public and generated pin workflows are in README-nb.md; fixed
measurement/restart commands are in REPORT-pin.md/PIN-FIX-PREFLIGHT.md.
No builds during frozen timing; restart uses run, never overwrite/freeze.

Retain W/E, original diagnostic `/tmp/holyhammer-task12-pin-review-M00dp5`,
predecessor runtimes and all failed/successful epochs. screen-v4/v5 FAILED M
p95 2.612820/2.583878s against unchanged 2.5778357s; screen-v6 uses the new
streaming/projection algorithm and passes. Raw failures, source snapshots and
immutable inputs remain. Closed SHA+byte-identical audit copies alone were
hardlinked to recover disk reserve (including closed v6 after final checks);
ledgers retain all paths/hashes. No other
task's scratch/workers or old experiment was cleaned. All launched tasks ended.

No TASK12 blocker remains. TASK13 may begin under its own semantic/performance
gates; it and all later tasks are NOT complete. No persistence, final balanced
certification or old TASK32/effectiveness work was started or claimed.

## Restoration and reset correction

A follow-up corrects exact context restoration and rejects publication of
older reset epochs in the same live lineage. The revision registry retains
bounded exact binding witnesses under weak snapshot keys. Publication assumes
caller-serialized ownership: equal-epoch forks and copying observations into
an explicitly new lineage are outside the epoch fence.

The initial kernel/library build and root selftest passed, but the full build
stopped at the scheduler selftest because its state directory was read-only.
After correcting that recipe, the scheduler and NB targets passed. A subsequent
incremental `bin/build -t --seq=tools/sequences/upto-parallel` passed, reusing
the root and scheduler results and rerunning NB. The source identities,
commands, and logs are in [restoration-fix-001](../evidence/TASK_12/restoration-fix-001/README.md).
The correction landed in main commit `93ac3e401c`.
