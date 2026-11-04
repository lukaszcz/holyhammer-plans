# TASK07 reopened direct kNN — exact cache-miss extraction preflight

## Epoch v3: measured necessary extraction, not another retry

V2 also failed, all twelve v1/v2 rows and both runtimes retained unchanged.
Hash counters reduced first-call setup only marginally and changed GC/tails;
they are NOT landed. Diagnostic E/profile.log (instrumented, not acceptance
timing) attributes cold2.266s to cached feature calls1.350s, frequency work
0.214s, theorem validity0.149s, goal comparisons0.432s and weights0.0014s.
This justifies reusing the existing exact hhNBFeature extractor on MISSES of
the shared goal cache. No pure-extraction bypass is safe: alpha-equivalent
representatives can carry different named-binder features.

Add mlFeature.fea_of_goal_cached_with as an additive, exact-miss API. The
existing default entry, shared caches, cleaning controls and TacticToe callers
are BYTE-UNCHANGED; the new caller must supply exact legacy features. Hits
always use the existing representative. Exceptions never publish. Only misses
create a request-local hhNBFeature.new_capture builder, shared during this
one traversal and discarded. This helper builds no NB data/model, learned
counts, learning state, service, worker, candidate catalog or durable data.
Restore the simpler immutable integer-frequency accumulation; discard the
unhelpful transient-counter/hash machinery. Keep per-call TFIDF arithmetic
reuse and the redundant validity-check removal qualified by prior tests.

Because this deliberately extends shared ML source/signature, rerun the
required broad sequence. The first run stopped at pedant on inherited long
lines and task-owned generated diagnostics. Wrap the two inherited comment/
test lines, wrap inserted barrier whitespace reversibly, and move completed
profile sources to E/profile-source. No semantic/support change. Broad final
run passes including the six actual shared-cache regression assertions.
Regenerate/rebuild private narrow tests against the final shared API/heap.

The candidate feature source is NOT byte-identical to develop. The dedicated
feature_extension.py proves removing ONLY its declared additive function/API
recovers BOTH original pinned files exactly. Freeze records actual graph
hashes and this audit; all other pinned feature/scorer/dependency checks stay
strict. The NATURAL reference still uses its retained original pinned sources
and runtime, with no new callback, and is not replaced by current code. Exact
full-profile feature/candidate/weight/audit/output parity is mandatory.

Use screen-v3.py, E/screen-v3, exactly six fresh processes, all original
workloads/modes/reference denominators/clocks/flags/gates. Directory, count,
isolation, reference, driver, broad and style evidence use separate v3 paths.
No changed source is covered by earlier failed-runtime timing. No shared
TacticToe behavior changes or isolated heap substitution to hide compilation.

Below are the retained v2/v1 rationale and unchanged measurement protocol;
v3 script and product descriptions above supersede their implementation.


## Epoch v2: actual code change, not a timing retry

First repair screen E/screen completed all six rows with exact outputs, audit
and every warm gate passing, but parent cold still failed (median standalone
18.260976374s/configured18.327916738s versus15.925516652s reference). It is a
valid retained failure, not dismissed as noise or retried. Its consumed runtime
is copied at E/failed-runtime; all raw inputs/results remain immutable.

V2 changes construction: tree lookups remain per DISTINCT feature only;
repeated incidences use private resizing integer buckets, checked with full
integer equality. Their counters are frozen before publication and buckets
never survive traversal. This adapts the existing local hhNB integer-builder
pattern WITHOUT importing hhNB on the direct path or exposing a shared API.
A deliberate many-collision/resize/negative-integer fixture complements the
original count/weight/immutability oracles. Feature memo calls and ordering
remain untouched. Remove unused holyHammer opens, avoiding hhTptp compilation;
no supported function is removed or lazily relocated outside a clock.

Use screen-v2.py and E/screen-v2 (fresh roots) with the EXACT same workloads,
clock boundaries, modes, reference denominators, flags, rules and finite six
rows as v1. V2 directory/count/isolation/style logs are separately named;
reference/driver evidence is reused because those sources/dependencies did not
change. Runtime changes invalidate new public timings; NOT kernel/library
builds, the natural reference graph or unrelated semantic evidence.

Directory-wide pedant reports pre-existing long lines in two predecessor
files and in generated private barrier modules. It does not pass; check exact
changed-source copies separately (style-v2-scoped.log, exit0). No source was
changed to mask inherited/generated diagnostics. File arguments are unsupported
by this pedant; that empty failed attempt is retained too.

The remainder gives the unchanged protocol and initial repair rationale.
The v2 script/commands supersede the v1 script name below.

W=/tmp/holyhammer-task07-repair; E=/tmp/holyhammer-task07-repair-evidence.
Branch task07-direct-repair starts at actual pinned develop cccaa27d7 and
fast-forwards accepted integrated predecessor 997c898f8. No original/stopped
ref, source, runtime, failed epoch, or other worker is changed.

## Evidence audit and reason for new work

TASK15 screen-v2 is a valid failure, not noise: kNN parent median/p95
1.108505/1.112961 and gcd warm p95 1.140555. Retain it unchanged. TASK07 is
reopened in the current ledger; do not repeat its original implementation on
an obsolete isolated runtime. TASK13's composite failures remain separate.

Only hhThmData changes: transient per-traversal counters replace repeated
persistent tree path reconstruction; counts are frozen before publication.
Current/namespace deltas cannot mutate inherited data. Exact original TFIDF
expressions are evaluated once per distinct integer frequency per call;
request-local scratch is discarded, with no cached weight/ranking or worker.
Goal admission uses nonexceptional inDomain. Checked resolution still resolves
and checks the live theorem, then compares its pointer to the captured value;
checking freshness twice for that identical pointer is unnecessary under the
existing serialized-mutation contract. Context pointer reuse, cached-feature
encounter order, candidate ordering/aliases, ordinary dependencies and original
kNN scoring/ties/count semantics are untouched. No shared AI/TacticToe changes.

Reusable TASK06 broad dependency build and current TASK08/14 context tests:
no kernel, library, shared ML, launcher or heap source/product change. Products
are copied without hardlinks and consumed through native path aliases in
run.sh. Only narrow HolyHammer/reference integration coverage is invalidated.
The directory suite, independent count/TFIDF/immutability oracle, current-body
learning read barriers with negative controls, and reference/driver suites
pass before timing. Complete invalidation/performance certification is not
claimed merely from a task transition.

## Frozen screen

Use the exact TASK15 gate workload and expanded runtime; generate_screen.py
changes ONLY its chosen public kNN function. Two modes: actual
holyHammer.knn, and holyHammer.select_current [("knn", n)] (the configured path
used by hh_goal). Both include full setup, validation, features, original
scorer and live dependency expansion. The harness imports the same integrated
closure; no deferred module load is hidden outside parent time. No learning
initialization, restore, state acquisition or worker occurs on these paths.
Existing current-body owner barriers cover empty/nonempty/pending/projected
learning states independently of state size; no R/G/M timing/setup is hidden.

279 ordered theories, empty ReferenceContext, all eight original goals/n128;
27587 admitted rows, raw aliases/duplicates retained. Audits must be byte-exact
7da77c6b4d4ab01f8ad88faa09008035a6a980dbd8fa2d91e59280cc44b6f480,
including raw bindings, dependencies, features, weights and output. Export
replacement rows exactly and compare TSV with TASK04's natural candidates.
No population coercion, sorting or removal of aliases for agreement.

3 fresh processes/mode, one first result, eight batch calls, twenty actual
ordered warm rounds: 60 calls/goal/mode. Serial controlled trials only.
Existing reference runner preserves started/failed/completed receipts and
rejects mutation/overwrite; restart never replaces a failed row. All first
result work is inside postload and parent clocks. Same diagnostic feature
extraction/emission as TASK15; no subtraction. A valid failure requires another
implementation fix, not retry, filtering or changing frozen contract v1.

Reuse exact unchanged natural references: TASK15 v1 natural3 primary, plus
TASK13 v19 natural3 and TASK09 natural24 as separate denominators, never pooled
or chosen after seeing results. Primary reference validation maps its original
native aliases to its retained source, not this replacement's paths. Preserve
and hash all referenced receipts/audits. Their time/affinity differences and
lack of contemporary final bracketing remain limitations. No stock-develop
executable timing, final p95, balanced cold-goal matrix or all-method acceptance
is implied. No duplicate broad build or reference timing without invalidation.

Each mode must pass ALL median AND empirical p95 <=1.10 comparisons at parent
cold, postload cold and EACH goal's warm calls against all three denominators.
Use unchanged contract Decimal50 arithmetic and exact ranks/features per call.
No epsilon, common-load subtraction, averaging over states/goals or retry.

Maxheap=minheap4096 MiB/one GC thread, native arena reservation inside parent
clock. Resource preflight checks >=8GiB effective limit and current headroom
(4GiB beyond heap), plus 4GiB disk reserve. Record real cgroups/quota/affinity;
unknown OS/filesystem caches, no exclusive host/cache-flush claim. Timeout600s.
Expected six fresh processes ~4 minutes plus hashing/audits; retained full
JSONL/TSV artifacts ~500MiB. No persistence or unrelated effectiveness run.

## Commands (native aliases mandatory)

From W/src/holyhammer through run.sh, serially:

```
python3 -B ../../.agent-files/tasks/evidence/TASK_15/generate_count_test.py
python3 -B ../../.agent-files/tasks/evidence/TASK_15/generate_isolation.py
../../bin/Holmake --maxheap=2048 HOLSELFTESTLEVEL=1
# In gate-count and gate-isolation:
../../../bin/Holmake --maxheap=2048
../../../bin/hol --gcthreads=1 --maxheap=2048 run selftest
# In ../AI/machine_learning/reference:
../../../../bin/Holmake --maxheap=1024
../../../../bin/hol --gcthreads=1 --maxheap=1024 run selftest
python3 -B -m unittest -v test_driver
# Generate/build knn-repair, then from the original cwd:
python3 -B ../../.agent-files/tasks/evidence/TASK_07/repair/screen.py freeze
python3 -B ../../.agent-files/tasks/evidence/TASK_07/repair/screen.py run
python3 -B ../../.agent-files/tasks/evidence/TASK_07/repair/screen.py seal
```

Freeze source, runtime graph, fixed inputs, tests, helpers and acceptance logs
before consuming any screen. Keep them unchanged throughout. Final source
changes invalidate affected observations; documentation-only closure does not.
