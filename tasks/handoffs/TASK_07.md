# TASK07 — direct public kNN handoff

> **Landed (2026-11-04):** TASK07 landed as
> `96c5db29c6d287f873a4136ed034d4eb013904f2`. Its `src` tree matches tested
> candidate `75fb0df9c0ae4e1d3131d61b1e0ceaf43ef2a1b9`, which fixes shared
> feature and ancestor cache validation. Its
> [affected integration run](../evidence/TASK_07/cache-exact-integration-run-002/COMPLETED.json)
> passed, including ML cache regressions and a public direct kNN kernel proof;
> optional prover, hhEval, expensive and help-doc skips are recorded in the
> [current evidence handoff](../evidence/TASK_07/HANDOFF.md).
> The [full current-context comparison](../evidence/TASK_07/cache-fix-full-profile-comparison-001.json)
> matches original TASK03 reference and repaired candidate on the frozen 279
> theories, eight goals, 64 count observations, ordered audits and exact
> weight/score sidecars. This is untimed and does not establish historical
> cross-version parity or a TASK09 performance pass. The documented standalone
> nonancestor workflow [passed on 75fb](../evidence/TASK_07/nonancestor-75fb-run-001/COMPLETED.json);
> independently reviewed within the standalone/static-graph scope. A separate
> [instrumented public boundary fixture](../evidence/TASK_07/public-final-run-001/COMPLETED.json)
> observed 18 selected process-local counters at zero on the public route and
> each positive control afterward in the same process. Independent receipt
> review accepted this scoped test-only recovery/session derivative.
> Its unmounted scratch has been removed after retaining the [derived sources](../evidence/TASK_07/public-final-retained-sources-001/MANIFEST.json)
> and receipts; raw generated executables can no longer be directly rehashed.
> The [cleanup record](../evidence/TASK_07/public-final-cleanup-001/RECEIPT.json)
> was created after removal.
> Current public semantics are in
> [README-direct-knn.md](../../../src/holyhammer/README-direct-knn.md).

> **Earlier status (2026-11-04):** The material below records a historical
> source/runtime epoch. Its candidate was
> `d68dd44f11e321e424774759e428af0f1c49e3f2`, based on main `b286adca1`;
> the current candidate and evidence are stated above.
>
> The uninstrumented affected selftest passed at `7940390bf` in
> [final-selftest-run-004](../evidence/TASK_07/final-selftest-run-004/COMPLETED.json)
> (owner clean, log SHA-256
> `f89104b9f696423a914430f1c91860521aa803ad83f7558bfc32f741b8aaef81`).
> The subsequent `d68dd44f1` changes SML whitespace only. Its real
> `bin/build -t --seq=tools/sequences/upto-parallel` integration and
> HolyHammer selftest passed in
> [final-integration-run-003](../evidence/TASK_07/final-integration-run-003/COMPLETED.json),
> with clean owner; its output, selftest and static loader hashes are bound.
> Its [authority](../evidence/TASK_07/final-integration-freeze-002/AUTHORITY.json)
> pins the inputs.
> Earlier test-only per-site controls in
> [fork-recovery-run-001](../evidence/TASK_07/fork-recovery-run-001/COMPLETED.json)
> passed under
> controlled failures and empty-view NB; they are not a reproduction of the
> failed [full-probe-run-012](../evidence/TASK_07/full-probe-run-012/FAILED.json),
> whose failure remains preserved and unexplained.
> Neither result is a current population or performance acceptance.

**Historical handoff follows; its completion and next-task statements describe
the earlier epoch, not the current tracker.**

**Complete: every TASK07 acceptance criterion and the reopened integrated kNN
screen pass.** No final/all-method/M3/persistence certification is claimed.
TASK09 current-runtime reacceptance and TASK13's separate composite repair are
next; they are not silently marked complete. Old TASK32 remains paused.

## Landing / interfaces

- Landing commit containing this handoff on `task07-direct-repair`, target
  develop. W=`/tmp/holyhammer-task07-repair`.
- Branch starts at actual pinned develop `cccaa27d7`, then fast-forwards the
  retained integrated predecessor `997c898f8`. Historical direct implementation
  `d335ae47a` and all later completed support/freshness work are retained.
- E=`/tmp/holyhammer-task07-repair-evidence`; exact protocol, outcomes, commands,
  scope and artifact identities: [repair report](../evidence/TASK_07/repair/REPORT.md),
  [coverage](../evidence/TASK_07/repair/coverage.json),
  [preflight](../evidence/TASK_07/repair/PREFLIGHT-v3.md).

Ordinary `hh`/`holyhammer` choose requested work before setup and use complete
ordered direct kNN results through preserved checked scheduling/export/replay.
No ticket, background preparation, partial result, other-method fallback,
NB-data/model construction, learned restore, service capture or learning worker.
The selection-only `knn`, real configured `select_current`, explicit-thmdata
`select`/`main_hh`/optional lemmas, actual premise maxima/counts, zero, negative
rejection and `none` semantics remain intact. Other supported methods are not
changed or substituted. Caller-serialized HOL/namespace mutation remains the
supported contract. [README-direct-knn.md](../../../src/holyhammer/README-direct-knn.md)
documents current semantics and the regression workflow.

`hhThmData.capture/create` retain the ordinary immutable weights/ordered rows,
raw bindings and selected-name checker. Exact Context-pointer ancestor reuse,
actual current/namespace rereads, goal-based admission and live ordinary
one-level dependencies remain unchanged. No new catalog, image, global name
index, identity platform or persistent candidate data.

The measured necessary repair uses existing `hhNBFeature.new_capture` only on
misses of the SAME shared `mlFeature` goal cache. Despite its historical name,
this is a pure exact feature helper, not NB/learning setup. Its bounded syntax
scratch is lazy, traversal-local and discarded. The additive interface is:

```
mlFeature.fea_of_goal_cached_with :
  (bool -> goal -> fea) -> bool -> goal -> fea
```

The supplied miss function must return exact original features. Existing
alpha-equivalent cache representatives ALWAYS win, including earlier ordinary
or TacticToe clients. Cleaning invalidates both interfaces; failed extraction
publishes nothing. The original entry/cache functions and all existing clients
are byte-unchanged. `feature_extension.py` proves removing only the declared
addition recovers both pinned source/signature files exactly; no claim that the
extended candidate feature source itself is source-identical to develop.

TF-IDF evaluates the ORIGINAL expression once per distinct integer frequency
within each call. No weights/rankings are cached. Immutable frequency counting
uses the prior simple integer map. A redundant second freshness traversal is
removed only AFTER successful live resolution and identical-pointer comparison.
Unused structure opens no longer compile an unused old printer. Two inherited
style lines and private barrier whitespace are wrapped without semantic change.

## Exact reference / public integration

- Same-context natural/replacement full profile: **27,587 rows**, 29,376 raw
  bindings, 1,567 alias groups. Six complete JSONL audits are byte-identical to
  the retained pinned reference, SHA256 `7da77c6b…b6f480`. Exact ordered TSV
  candidates, features, weights, raw aliases, dependencies, neighbors and
  expanded rankings are preserved—no sorting/deduplication for agreement.
- Final documented public/prover fixture: **5,332 rows**; natural/replacement
  JSONL bytes are identical, SHA256 `75300ca3…f8ac62`, also identical to the
  original TASK07 fixture. Its real current/namespace facts, four-row duplicate/
  alias TSV, independent weighted/tie oracle, dependencies and n=0/1/2/8/32
  matched roundtrip all pass. The standalone reference fixture has 5,301 rows
  because it lacks the support-test theory; that context difference is explicit,
  not hidden population coercion. Full matched comparisons use identical context.
- Original `mlNearestNeighbor` scorer/dependencies remain pinned bytes. Preserve
  input-sensitive score-only heap ties, exact count-sensitive heap selection,
  same-order deduplication and live one-hop expansion, not lexical ties or an
  assumption of prefix equivalence across separate requested counts.
- Real ordinary default tactic/term and explicit-data calls drive hermetic ATP
  subprocesses, preserved exporters and real Metis/kernel replay. All 11,173
  assertions/fourteen export goldens pass, including current/namespace/context
  freshness and verified observation regressions. No installed ATP/effectiveness
  experiment or learning/persistence implementation is needed for this fixture.

## Commands / evidence

Use the mandatory native aliases in
[run.sh](../evidence/TASK_07/repair/run.sh). Copied products have no hardlinks;
main/stopped and predecessor runtimes are unchanged. Source, inputs, tests and
runtime remained frozen while each harness consumed them. Full commands and
raw paths are in REPORT/PREFLIGHT; all task-controlled work was serial.

| Check | Result / raw output under E |
| --- | --- |
| root `bin/build -t --seq=tools/sequences/upto-parallel` | exit0, `broad-v3-final.log`; shared-source milestone |
| HolyHammer `Holmake --maxheap=2048 HOLSELFTESTLEVEL=1` | exit0, `directory-v3.log` |
| final documented `../../bin/hol --gcthreads=1 --maxheap=2048 run selftest` | exit0, 11,173 assertions/14 goldens, `workflow.log`; `public-audit/` retained |
| count and current-body isolation directory selftests | exit0, 1,050 and 1,149 checks, `count-v3.log`, `isolation-v3.log` |
| reference selftest / Python driver tests | exit0, 12 and six checks, `reference-v3.log`, `driver-v3.log` |
| actual ML selftest | six shared-cache assertions plus training pass, `ml-workflow.log` |
| directory h4pedant / diff whitespace | exit0, `style-v3.log`; `git diff --check` pass |
| `screen-v3.py freeze`, `run`, `seal`, `analyze` | all exit0; `screen-v3/` immutable plan/runtime graph/receipts/audits/analysis |
| restart `run`, then `analyze` | no extra process; every original receipt byte unchanged, `verify-restart.log` |

Both standalone and configured kNN routes use the full 279-theory/eight-goal
fixed profile at n128. Each has three fresh processes plus twenty real ordered
warm rounds: 60 calls per goal. All **120/120** unchanged Decimal50 median AND
p95 <=1.10 inequalities pass against TASK15 natural3, TASK13 natural3 and
TASK09 natural24 separately. No pooling, selection after results, common-load
subtraction, epsilon, hidden setup or method substitution.

| Route | Parent median/p95 s | Charged postload median/p95 s |
| --- | ---: | ---: |
| standalone | 17.410218 / 17.449261 | 1.530965 / 1.535694 |
| configured | 17.380176 / 17.458056 | 1.544530 / 1.544777 |

Primary reference parent 15.925517/15.933698s; worst cold ratio across every
comparison 1.095669; worst per-goal warm ratio 1.031162. Whole-process clocks,
RSS/I/O and every raw component/result are retained. This is expanded selftest
runtime, NOT stock-develop executable timing or final balanced24/480/p95
certification. Historical reference time/affinity differences and absence of
contemporary final bracketing remain explicit limitations.

Resources: observed cgroup32GiB/no CPU quota; actual maxheap=minheap4096MiB,
one GC thread inside parent clock. Fresh processes; unknown filesystem/OS
caches, no exclusive host/cache-flush claim. Whole-process RSS includes the
reserved arena/audits. Unsupported component RSS/I/O is not invented.

## Reuse / failures / scratch / next

The original integrated TASK15 failures remain failures. Our first two bounded
repairs also FAILED (cold, plus V2 warm tails); all twelve observations and both
exact runtime copies are retained at E/screen*, E/failed-runtime*. A diagnostic
profile attributed 1.35s to cached feature extraction, justifying the final
exact-miss repair. Unhelpful transient tree/hash counters were discarded, not
landed. `verify-failures.sh` revalidates BOTH original immutable failures under
their actual alias mappings; it expects BLOCK, not a verifier crash.

Shared ML extension invalidated its compiled integration evidence, so the broad
sequence was rerun. First broad run stopped at inherited/generated long lines;
only style was fixed and finished diagnostic sources moved to E/profile-source.
Final broad/narrow/workflow tests pass. Original default feature behavior,
reference scorer/runtime and unrelated support evidence are reused. An EOF-only
ML test cleanup was outside the selection graph; the actual ML test then ran
again. No unchanged expensive measurement was repeated solely for task closure.

No TASK07 blocker or required work remains. TASK09 may reuse the sealed current
kNN observations and full workflow evidence at their declared identities; TASK13
still owns composite setup failures and TASK15 remains incomplete until every
current method/state gate passes. Do not infer all-method/persistence acceptance.

Retain W/E, raw attempts, copied failed runtimes, source/runtime archives, fixed
inputs, sealed plans/audits and public fixtures for replay. Only the completed
owned profile directory is removed from W; its generator/source/logs remain in
E. No owned process remains; no other task's worker, runtime, store or scratch
was cleaned. Compact handoff/progress copies in the original worktree are
continuity documentation, not a wholesale source reset or experiment resume.
