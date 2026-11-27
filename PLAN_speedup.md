# Speed up HolyHammer problem generation and export

Reviewed against HOL commit `813c77915c` on `holyhammer`.
`hhSchedule.run_in` exports every distinct problem on the calling thread,
then prunes the cache and probes the configs. Only then does it set
`execution_started`. Export therefore adds latency even on a prover-cache
hit. Ranking takes place before `run_in`.

Phases 1 and 2 reduce the cost of the blocking export. Phase 3 is a
conditional scheduler change with user-visible trade-offs. The candidates
come from items 2, 4, 5, 7 and 9 of the 2026-11-18 efficiency review,
plus the type-collection allocation in step 5. Keep premise ranking and
the shared lambda-naming pass in `translate_helpers` out of scope.
Pure `Combs` already translates just the new helpers there.

## Ground rules

- For phases 1 and 2 preserve the exact bytes at each existing
  `problem_path` for the same inputs and initial HOL state. This includes
  headers, fact-copy names, declaration order and whitespace. Check both
  the generated-file goldens under `src/holyhammer/test-data/problems/`
  and the whole export tree. Fresh-name differences need investigation
  before proceeding. The prover cache hashes the bytes.
- Keep one new commit per retained implementation step. The checks
  described in each step specify coverage. Use the validation schedule
  below to decide when to run them.
- Keep the benchmark under `.agent-files/speedup/` and its results under
  `.agent-files/evidence/speedup/`. Keep timings out of the selftest.
  Share helpers across callers where their behaviour agrees.

## Step 0 — baseline and attribution

1. Build a driver for the 16 entries in `hhEval.smoke_goals` plus about
   15 harder goals from `src/holyhammer/examples/hh02_*` through
   `hh08_*`. Capture the actual subgoal and its assumptions for examples
   using induction. Load the required ancestors and local definitions.
   Use premises available at the proof site and exclude the target theorem
   from its own ranking. Save the input manifest and theory setup.
2. Pin the options, including E, Vampire, Zipperposition, 24 requested
   slices and the core count. Record the realized `hhSlice.mk_schedule`.
   The configured slice default is 0, resolved to 24 times the core count,
   and the available tables limit the actual schedule. Freeze ordered
   premise IDs once per goal via `hhLearn.rank` at each
   `hhSlice.filter_maxima` maximum. Use the same theory and namespace
   setup to resolve them. Time just `hhSchedule.export_problems` into
   a fresh reserved root. It can run without ATP binaries. Save every
   relative problem path and its bytes, including duplicates.
3. During the baseline export record unprofiled wall and process CPU
   times. Include the poly-native and guarded FOF cases missing from
   the portfolio. Save the tree, manifest and timings under
   `.agent-files/evidence/speedup/baseline/`. Confirm repeatability on
   a representative fresh-name case from the same starting state.
   Profile representative slow goals separately in `ProfileTime` mode.
   Use `ProfileAllocations` if allocation or GC could change the choice
   of optimization. Save the profile top 30. Collect additional samples
   only where attribution is too sparse to choose the next step.

Use measured cost to prioritize steps 1–6. Try the cheaper fix first
when two target the same cost, then remeasure the residual. Treat about
2% of export time as a triage threshold and consider allocation cost and
large-goal regressions. Step 2 as described uses step 1's table.

## Phase 1 — single-threaded work reduction

### Step 1 — ground table in `hhMonomorph` (review item 4)

The table is an association list, `(string * hol_type list) list`.

  - `add_ground` scans for membership at each ground constant. A hit
    also scans for the value and rebuilds the association list.
  - `merge_grounds` looks up every left key in the right table, then
    merges the sorted type lists. Moreover, `process_fact` can recompute
    the *same* merge for each fact entering its initial round. Both
    `known` and `new` are immutable throughout that round.

Compute the merged table once per active round and pass it to
`process_fact` for initial-round facts and to the following round.
Keep separate `known` and `new` for later-round matching, which tries new
grounds first and can require a new match. Keep `next_new` separate too.

If name lookup/update still accounts for measurable time, use a
`(string, hol_type list) Redblackmap.dict` keyed by the same name from
`dest_const`. Seed **every** schematic name with an empty list.
`add_ground` peeks and inserts only for a present key. Map over the
left key domain when merging and use an empty dictionary for the
initial-round 'old' input. Keep unique values in `Type.compare` order
and process `infos` in rank order. The substitution-node, per-fact and
total caps make traversal order observable.

The monomorph selftests should cover facts entering on different rounds.

### Step 2 — reuse the helper ground pool (item 4, part 2)

In `hhProblemGen.make_problem`, each nonempty `translate_helpers` can
rescan the same `ground_pool` for rigid variables and grounds. The
extensionality path adds witness equations when `main_fo.used_app`.
These scans occur only for monomorphic encodings.

Factor the seed for `hhMonomorph.monomorph` into an immutable pool of
rigid tvars and sorted ground types by constant name. Build the reusable
pool on first demand. For each helper invocation, classify its premises
as today, project the pool onto *all* its schematic keys (including
absent keys with empty values), and merge in grounds from that call's
ground premises. Keep the rounds, instance refs and caps private to each
invocation. Retain the public `monomorph` entry point and a cheap one-off
seed for normal calls if building an unrestricted index regresses them.

For extensionality, seed exactly as if traversing
`list_mk_conj (ground_pool :: map witness app_types)`, including any
conjunction nodes the constructor adds. Reuse the base pool only when
the rigid set stays the same. If witnesses introduce a new tvar, rebuild
from the actual extended conjunction. Check empty and nonempty helper
sets, witness-only grounds, retained schematic helpers and a poly
encoding that bypasses monomorphisation.

### Step 3 — reuse the main skeleton and proxy transformation (item 2)

`make_problem` invokes the same three passes on the main problem, on
main plus preliminary helpers, and on main plus final helpers. Compute
the skeleton and proxy transformation of the main conjecture and facts
once. Factor out the per-formula transformation so new helper lists can
be transformed without a dummy conjecture. Preserve the observable
first-seen proxy list in the public `introduce_proxies` and
`translate_front` results. Internally `firstorderize` uses only the
conjecture and facts.

For each helper list feed the transformed main facts followed by those
helpers to `firstorderize`. Recompute the combined first-order result
when the list changes. In first-order formats, heads and quantified
variable types anywhere in the list affect application arities. In
poly-native encoding, even crossing 45 facts can change them. Preserve
the `heads_of` traversal used to select `proxy_helpers`. Compare exports
with no helpers and with helpers that cross the arity threshold.

### Step 4 — memoise symbols during encoding (item 5)

`encoded_symbol` repeatedly builds a head's raw name and, on the mono
path, can rematch and mangle its type arguments. In mono-native encoding
`app_symbol` hashes the application type triple, and `value_symbol`
hashes the type of a non-bound head. Other encodings have cheaper paths.

In `generated_problem`, share a per-problem lookup between declaration
generation, guard axioms and formula encoding. Cache expensive encoded
heads and value heads by `Term.compare`, and hashed applications by
the existing `signature_compare`. Compute a missing entry on demand.
`heads_of_fo_term` filters ordinary variables and `value_heads_term`
filters bound variables, yet both can reach `encode_term`. Keep the
direct variable path. Keep the three-argument `$ite` decision at its
use site and preserve explicit type arguments in poly-native terms.

Use a set for `unique_symbols` membership while emitting the first
representative in traversal order. For `premise_lines` and
`helper_lines`, count copies per name with a map, preserving their
separate counters, suffix conventions and the `lam.` exception.
Check the goldens, a bound function-valued variable, polymorphic uses of
one constant, and repeated ordinary/helper names against the old output.

### Step 5 — reduce type-collection allocation

`types_of_formula` and `types_of_fo_term` build occurrence lists with
`@` and `List.concat`. Fold types directly into a membership set and a
reversed list of first occurrences. Match `distinct_types all_types`
exactly. The current outer `foldl` prepends each formula's list to the
result, so walk the facts in reverse order, then the conjecture.

Walk each formula's types in their original order, including nested HOL
type arguments and all three types on `FOApp`. Feed the resulting ordered
distinct list directly to both `type_declarations` and `guard_types`.
Keep the separate first-occurrence rule for declaration symbols. Check
typed and guarded outputs. Retain the change only if type collection or
its allocation measurably contributes to export cost.

### Step 6 — TPTP printing without nested concatenation (item 9)

`hhTptpProblem.string_of_formula` and `string_of_term` repeatedly copy
child strings in nested formulas. Build ordered fragments in one traversal
and concatenate once for `string_of_problem`. Preserve left-to-right
validation and the existing error order, separators, special syntax,
section counts and final newline. Include type printing in the change
if the profile attributes significant copying to nested types.

Start with the same `write_problem file text` boundary. If the final
whole-problem string is itself costly, expose a fragment-producing
function from `hhTptpProblem`. Fully evaluate it **before** opening the
destination, then write the prepared fragments in buffered chunks and
close the stream on every path. Both output APIs use the same formatter.
An invalid AST must leave a missing destination missing and an existing
destination intact. The string printer tests and `golden_problem` tests
cover both interfaces. The latter call `export_pb` and read the file.

## Phase 2 — reduce export work across slices

### Step 7a — generate shared content once (item 7, part 2)

Keep `distinct_problems` and `problem_key` as the definition of the
public paths and their first-use order. Add a second, invocation-local
key to share the work behind different paths. Validate every ranking
before creating any slice directory, as `export_problems` does now.

- Key the named premise selection by filter and actual prefix length.
  For `none`, take the entire ranking up to the optional `max_facts`.
  Other filters take up to the adjusted slice's `nfacts`. Preserve rank
  order, duplicates, the namespace lookup and the theorem-hypothesis
  filter. Equal lengths across different filters do not establish equal
  rankings. Cache the result only within this export call.
- Legacy FOF can share by this selection for a fixed conjecture and
  fixed legacy printer flags. In the current full portfolio, kNN/512
  occurs three times, and kNN/128 and kNN/32 twice each. That saves four
  generator calls when the rankings reach the requested lengths.
- For generated problems also include the **full** parsed format
  (including syntax flags), adjusted type encoding, requested lambda
  mode, `mono_iters` and effective `mono_instances`. Use
  `hhSlice.encoding_of` on the adjusted slice. Its adjustment depends
  on format. The prover config affects the instance floor, computed
  from the slice's `nfacts` even if the ranking was shorter. The
  generated header includes both caps and the requested lambda mode.
  Enable generated sharing only after the fresh-name check below.

Export the first occurrence and byte-copy the completed file at each
later occurrence to its own `problem_path`. A copy retains independent
files for debug inspection and for the supported repeated calls to
`export_problems` on the same root. With hard links an `openOut` on one
old path can truncate a sibling whose contents must now differ. Use a
fresh sibling temporary and rename on successful copy, closing streams
and cleaning the temporary on error or interrupt. Measure generator
invocations and copied bytes to verify the saving.

Check identical legacy bytes at distinct paths, different
generated caps (explicit and per-prover), `none` with and without a cap,
and a retry that re-exports just one former duplicate with a different
ranking. Compare both files after the retry. Keep the existing
`test_schedule_export_wiring` and `test_schedule_mono_cap_export` checks.

### Fresh names and ordering before deduplication or parallelism

`hhMonomorph.rename_apart` uses `Type.gen_tyvar`.
`hhLamTrans.combin` also calls `gen_tyvarify`. A synchronized counter
makes names unique, but skipping a call or reordering jobs can change
which names later problems receive. Names participate in type comparison
during bounded substitution search. They can also reach opaque sorts,
escaped identifiers and the inputs to truncated SHA-1 symbol hashes.

Use a focused fixture with clashing schematic and rigid variables,
combinators and applications. Compare raw bytes against the baseline
at matching initial counter states. Vary the counter history in both
builds and force different completion orders when testing workers. Inspect
the HOL terms and type ordering at the first divergence. A text search
for the literal counter prefix cannot find a hashed name. A normalized
diff can help diagnose a mismatch, but cannot establish byte or cache
equivalence. Keep the affected computation in its original serial order
if equivalence is unresolved, including any earlier jobs that advance
its counters. A change to naming is a separate decision.

### Step 7b — bounded workers for generated problems (item 7, part 1)

Use a representative slow export to decide whether the remaining
parallelizable work warrants a worker pool. Start with a worker boundary
after the fully materialized `hhTptpProblem.problem`, where the AST
contains only TPTP data. The caller resolves theorems, runs HOL
translation and prepares generated jobs in schedule order. Workers can
format the AST and write private temporary files. Keep `export_pb_in`
and `export_pb` as synchronous compositions for direct callers.
In particular, mono `Combs` performs pre-monomorphisation and bypasses
`memoized_lambda`. Preserve that branch and the memo reuse tests.

Move the boundary earlier towards `make_problem` only if measurements
justify it and the following dependencies have been addressed.

- `hol_helpers` calls `DB.fetch` for combinator laws, guard analysis in
  `hhTypeEnc` consults `TypeBase.fetch`, and symbol encoding calls
  `prim_mk_const`. A fresh Poly/ML thread does not inherit the caller's
  thread-local HOL context pin. See `src/prekernel/Context.sig` for the
  constraints on `with_context`. Resolve context-sensitive data on the
  caller or explicitly pass the required inputs. Exercise a caller
  whose context differs from the live one.
- Keep the export memo under one owner. Apply the raw-byte and ordering
  checks above to both the serial prepare and parallel finish paths.
  Include helper lambda translation and error printing in the audit.
- `mlThmData.thml_of_namel` can evaluate namespace ML and runs under
  `smlRedirect.hidef`, which changes the process's stdout descriptor
  and its global stack. Legacy FOF uses both the translation cache and
  the mutable `atoml` scratch list in `hhTranslate.atoms`. Two overlapping
  traversals can mix formulas. One serial exporter *per invocation*
  does not protect either resource across simultaneous `hh` calls.
  Keep unsafe work on the existing serial path. Before introducing any
  new overlap, isolate the affected state or coordinate all overlapping
  users of it. Check two concurrent invocations in the regression harness.

Run inline with one worker. Cap the pool by the configured cores and
number of distinct generated jobs. Bound prepared and completed jobs
waiting for publication as well as running workers. Consume results
in the order of `distinct_problems`. At each index account for fetch,
prepare, legacy export, worker, copy and publish errors. If a later
prepare fails, stop admitting work, resolve earlier indices, publish
the successful prefix and raise the earliest failing index. Use private
staging so later speculative work cannot replace later final files on
failure. The legacy writer opens its output before arity
collection. If staging that path, close and discard it on *every*
exception, including failure before the first write.

Protect fork-and-register, completion accounting and cleanup against
asynchronous interrupt and partial launch. Use repository interrupt
bracketing and an always-run worker finalizer. Record exceptions for the
caller, wake waiters on every terminal state, cancel outstanding work
and wait for actual worker exit before cleaning temporary files or
returning. Avoid waiting for threads while holding their mutex.
Standalone `export_problems` propagates the caller's interrupt.

Use a small sample including a large combinator problem to select a
worker count. Compare inline execution with 4 and 16 cores where
available, measuring wall/CPU time and peak RSS. Exercise out-of-order
completion, an early worker error followed by a later
prepare error, interrupt during work and partial launch. Check that all
threads exit and no later writes occur. Verify both automatic root
removal via `with_problem_dir` and retained debug roots. Keep the serial
implementation if the safe parallel portion does not pay for the pool.

## Phase 3 — overlap export with proof search

### Step 8 — pipeline export into `run_in`

Proceed only if blocking export still accounts for a material share
of user-visible latency. Use the accepted blocking-export timings and,
if needed, a small sample timed through the first slice and return.
Today the first eight portfolio entries are legacy anchors. Pipelining
could start a prover after the first anchor is ready. It also changes
which slices run, when progress and cache writes occur, and which export
errors a caller can observe.

#### Clock decision

Decide the timeout contract before landing this phase. Both variants
keep the standalone exporter blocking. The proposed option (a) is easier
to specify and must pass the proof-count comparison below.

- **(a) Start the clock at worker launch**, after ranking validation,
  named fetches, pruning and probing. Export that overlaps search then
  consumes the search budget. Stop claiming new slices at `deadline`.
  Preserve the existing `slice_budget`, remaining-time clamp against
  `hard_deadline`, minimum budget and integer conversion in `run_slice`.
  Reconstruction may minimize up to the soft deadline and is interrupted
  at the hard deadline. Keep `t_total` measured from entry to `run_in`.
- **(b) Start the clock when the last export finishes.** Earlier starts
  still change search opportunities and can improve latency even when
  the first proof arrives *after* export completes. Before the clock is
  set, each running slice needs its own finite budget. Specify admission,
  retry, minimization and wait behaviour on both sides of the transition
  (including termination before the last export). Signal waiters when the
  deadline becomes known. This variant needs its own tests.

Record the chosen semantics in the `hhConfig` timeout option and
`release-notes/next-release.md`. The design below assumes (a).

#### Readiness, cancellation and errors

1. Share step 7's ordered work description, generation and publication
   with the blocking exporter. Validate all rankings before side effects,
   and perform named fetches, pruning and version probes on the calling
   thread before launching this run's workers. Preserve empty-schedule
   behaviour. Keep context-dependent generation with its owner. Audit
   overlap with `reconstruction_worker` before allowing producer and
   prover pipelines to run together. Reconstruction uses `hidef`,
   `tactic_of_sml` and `TC_OFF`. Include progress callbacks, legacy
   flags and other concurrent runs in the audit. Keep unaudited work
   before launch or retain the blocking path for the affected case.
2. Track pending, ready, failed and cancelled export work under the
   scheduler mutex. In pipelined mode publish a completed file as soon
   as its path is ready, independently of earlier pending files. Copies
   depend on their canonical file. Do file I/O outside the mutex. Mark the
   corresponding slices ready and broadcast under the lock. A slice worker
   claims the earliest ready entry still in `work`. Keep separate slice jobs
   for different commands sharing a file. When nothing is ready, recheck
   the predicate after a signal or timed wait until the **soft** deadline,
   even when no file becomes ready.
3. Bound the submitted export work as in step 7b. Account for aggregate
   CPU and memory across exporter, prover processes and reconstruction.
   Measure the one-core case and compare a serial exporter with a small
   bounded pool. Use the blocking path where overlap loses.
4. On soft timeout stop admitting slices and cancel exports with no
   remaining consumer. Allow already-started searches and reconstruction
   their existing grace. On `MaxProofs`, hard timeout, external interrupt
   or fatal export error, close the queues, wake waiters, cancel remaining
   exports and kill/reap registered processes as appropriate. Bound the
   response to cancellation inside large jobs. A worker waiting on a
   condition variable and a worker computing an export must both be able
   to terminate. Recheck registration against concurrent stop.
5. Update `get_work`, `take_success`, `completed` and both checks in
   `await` together. Track partial launches and exporter termination.
   Declare exhaustion only when all producers are terminal, slice workers
   are finished and reconstruction is drained. On stop, wait for every
   launched worker and producer, even if work was cancelled. Preserve
   the current launch-phase interrupt result (`Interrupted` followed by
   `ScheduleDone`), and pre-launch propagation of interrupts. Keep
   kernel-verified replay as the condition for `Verified`.
6. Define the error race explicitly. For pipelined search, record the
   first fatal export error or stop reason under the same mutex. If an
   export error wins, cancel, join, and re-raise it on the caller without
   a successful result or `ScheduleDone`. If normal stop wins, discard
   unstarted work and late errors from cancelled jobs. A caller
   interrupt during cleanup must not strand a thread or child process.
   An error from work never started cannot be reported. Earlier progress
   events and completed cache writes remain observable. This rule needs
   review with the clock decision. Standalone export retains step 7b's
   schedule-ordered error contract. Document that a caller-owned
   `run_in` root may contain only the published subset on early stop. For
   `debug_dir`, use blocking export to retain the full problem set that
   users can currently inspect.

#### Scheduler regressions

Use fixture configs and synchronization barriers in `selftest.sml`.
Use bounded waits for test failure detection. Elapsed sleeps and the
size of a chosen formula cannot reliably force a worker interleaving.

- Hold one generated job before publication, let an earlier FOF slice
  start, then release it. Have the fixture read and compare the **whole
  expected file** on entry. Require both slices to run. Exercise several
  slice paths with shared content.
- Force a verified first proof with `max_proofs = 1` while an export
  is in flight and other work is queued. Verify that queued work stays
  unstarted *after stop*, processes and threads exit, and cleanup
  finishes before return.
- Exercise both orders of error versus stop, soft timeout with only
  pending work, hard timeout with running work, and caller interrupt
  during launch and during export. Check propagation, progress events,
  cache cancellation, debug retention and automatic directory cleanup.
  Run overlapping invocations with different goals. Retain the existing
  budget, reconstruction, `max_proofs`, cache and isolation tests.

## Validation schedule

1. **During implementation**, build the affected targets as needed.
   Collect the regression cases described above in the component
   selftest. Run a focused case or short measurement early when its
   result determines the next change, such as whether generated problems
   can share fresh names or whether workers pay for their memory cost.
   A failure calls for reproducing the smallest failing case.
2. **When the blocking exporter is ready to land**, validate the combined
   retained changes from phases 1 and 2. If work stops at phase 1, use
   that revision. Run the repository and smoke checks below. Compare one
   complete candidate output tree to the saved baseline and benchmark
   this candidate against step 0. Capture the tree during one unprofiled
   timing round. Compare the files after stopping the timer. Use the
   chosen production worker count for the full corpus and focused
   fixtures for alternate counts, counter histories and forced races.
   Save results under `.agent-files/evidence/speedup/phase1/` or
   `phase2/`, according to the last retained phase.
3. **If the scheduler pipeline is implemented**, validate its final
   revision with the repository and smoke checks, including the new
   scheduler regressions. For proof coverage and latency use the
   accepted blocking exporter as the control. Repeat the full export
   comparison only if shared generation or publication changed. The
   readiness fixtures always check the bytes that a prover actually
   reads, including when an early stop leaves other paths unpublished.

For each landing with compiled edits run
`bin/build -t --seq=tools/sequences/upto-parallel` from the HOL root.
On Poly/ML, that sequence includes `src/holyhammer`. With
`HOLSELFTESTLEVEL` set by `-t`, its `all` target depends on
`selftest.log`. Count a successful component selftest for the candidate
from that build. Use `../../bin/Holmake selftest.exe && ./selftest.exe`
in `src/holyhammer/` if the build provides no such result. Run
`../../bin/Holmake smoke.exe && ./smoke.exe` there once with the real
provers. The build compiles the smoke executable. Running it exercises
the ATPs. Record any unavailable prover or skipped integration coverage.

## Measurement

- Keep the step 0 build and inputs for comparison. Use separate
  configured builds for the control (A) and landing candidate (B).
  Record revisions, Poly/ML version, options, CPU allocation, goal order
  and cache state. In a fresh checkout run
  `poly < tools/smart-configure.sml` and build the dependencies. Give
  each run private `HOL4_HAMMER_DIR`, `HOL4_SCRATCH` and output roots.
  Retain any object store that shared clones depend on.
- Compare the relative paths and raw bytes for the entire frozen
  schedule and supplemental encodings. Keep differing files. If a
  comparison fails, replay that goal and encoding at intermediate
  commits to locate the first divergence.
- For the blocking-export comparison, alternate A/B order in five paired
  unprofiled rounds on the same idle resources. Separate cold and warm
  cache results and keep the applicable cache state fixed within each
  pair. Feed unattended drivers `</dev/null`. Record per-goal medians,
  geometric mean paired speedup, worst regression and peak RSS. Estimate
  run-to-run noise from repeats of the same build in those rounds. Add
  a matched same-build control only if noise could reverse the decision.
- For phase 3 compare A and B with the same eligible premises, real
  prover versions and core limits, at the default timeout and at 5 s.
  Disable the result cache and match the interactive `max_proofs = 1`.
  In the harness build, timestamp interactive entry, `run_in` entry,
  first `SliceStarted`, first `Verified` and return on the same call.
  Record verified goals, failures and timeouts. `SliceStarted` precedes
  process creation. Stock hhEval Sched enables the cache and its journal
  lacks these timestamps. Start with paired runs across the corpus.
  Repeat matched trials when proof counts or latency are close enough
  that run-to-run variation could change the decision. Review gained
  and lost goals. Retain the blocking scheduler if proof coverage drops
  beyond that variation or latency gains are indistinguishable from it.
  Save results under `.agent-files/evidence/speedup/phase3/`.

## Expected outcome to verify

Phase 1 should lower CPU and allocation per generated problem. Phase 2
should remove redundant generation while preserving every public file.
Parallel latency still includes serial preparation, publication and the
finish jobs assigned to each worker. Phase 3 earns its complexity only
if it shortens time to a verified proof at comparable proof coverage.
