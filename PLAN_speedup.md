# PLAN: speed up HolyHammer problem generation and export

Branch: `holyhammer`.  Scope: everything that runs inside
`hhSchedule.export_problems` (`src/holyhammer/hhSchedule.sml:150`) before the
first prover starts.  Every `hh` call pays this time on the calling thread,
and the time-out clock only starts after it (`run_in`, `hhSchedule.sml:243`,
`execution_started`).  So it is pure added user latency.

Phases 1 and 2 make the export cheaper.  Phase 3 hides what remains: it
starts prover runs while the later problems are still being exported.

Source: the /simplify efficiency review of 2026-11-18, items 2, 4, 5, 7 and 9,
plus one allocation hotspot found while planning (step 5).  Out of scope:

  - Item 1, `translate_helpers` re-running `presimp` and `pass_lambda` over
    the main facts.  Its comment says the shared pass is intended: it keeps
    the `lam.<n>` names of the helpers from colliding with the main problem's.
  - Premise ranking (kNN/NB/MePo sharing).  That is a separate plan.

## Ground rules

  - **Behaviour must not change.**  For a fixed goal and schedule, every
    `atp_in` must be byte-identical before and after (modulo the gen_tyvar
    caveat under "Hazards").  The golden problem fixtures in
    `test-data/problems/` and the `golden_problem` tests in `selftest.sml`
    are the in-repo check.  The corpus byte-compare in "Measurement" below
    is the out-of-tree check.
  - One step is one commit, as a new commit (no amend or squash).
    `../../bin/Holmake selftest.exe && ./selftest.exe` must pass before each
    commit.  Run `smoke.exe` once at the end of each phase, not per commit.
  - Keep measurement tooling, timings and receipts out of the repo.  They go
    in `.agent-files/speedup/` (harness) and `.agent-files/evidence/speedup/`
    (results).  No timing assertions in `selftest.sml`.
  - Don't copy code.  Where a helper is shared, factor it out.

## Step 0: baseline and attribution (no code change)

The order of steps 1-5 below is a guess from reading the code.  Measure
before committing to it.

  1. Write the harness `.agent-files/speedup/bench.sml`.
     - It loads `holyHammer` and fixes a goal set: the 16 `smoke.sml` goals
       plus about 15 harder goals from `examples/hh02`-`hh08` (arith, list,
       set, real, induction, sorting).
     - For each goal it computes the rankings once (`hhLearn.rank` for each
       filter), then times `hhSchedule.export_problems` on the default
       24-slice schedule with E, Vampire and Zipperposition, into a fresh
       root.  The provers need not be installed: export does not probe.
     - It keeps every `atp_in` under `<out>/<goal>/<problem_key>/`.
  2. Profile one run per goal with `PolyML.Profiling.profile
     PolyML.Profiling.ProfileTime`, and once with `ProfileAllocations`.  This
     attributes time to `firstorderize`, `formula_skeleton`,
     `introduce_proxies`, `hhMonomorph.add_ground`/`merge_grounds`,
     `encoded_symbol`, `aiLib.sha1_string`, `types_of_formula`,
     `string_of_formula`, `fof_export_pbfile` and `thml_of_namel`, without
     instrumenting repo code.
  3. Record the baseline: wall and CPU time per goal (median of 5,
     `</dev/null`), the profile top 30, and the `atp_in` tree.  Save them in
     `.agent-files/evidence/speedup/baseline/`.

Then reorder steps 1-5 by measured share, and drop any step whose target is
under about 2% of export time.

## Phase 1: single-threaded work reduction

### Step 1: ground table in `hhMonomorph` (review item 4)

The table is an association list, `(string * hol_type list) list`.

  - `add_ground` (`hhMonomorph.sml:131`) runs `has_name`, `lookup` and
    `update` in turn: three O(N) scans plus a full re-allocation, for each
    constant occurrence.
  - `merge_grounds` (`:155`) is O(N^2) per round.
  - N is the number of distinct schematic constant names, which runs to
    hundreds per problem.

Change:

  - Make the table a `(string, hol_type list) Redblackmap.dict`.
    - `schema_names` builds the key set.
    - `add_ground` becomes one `peek` and one `insert`, and only adds when
      the key is present.  That is today's `has_name` gate.
    - `merge_grounds` becomes `Redblackmap.map` over `left`, folding in
      `peek right`.
    - `lookup` becomes `peek` with default `[]`.
  - Value lists stay sorted by `insert_type`.  Nothing reads the table's
    iteration order: `rounds` and `process_fact` iterate over `infos`, not
    the table.  So the output is unchanged.

Check: the selftest's hhMonomorph sections and goldens pass, and the corpus
byte-compare is unchanged.

### Step 2: reuse the ground pool across helper monomorphisation (item 4, part 2)

`make_problem` (`hhProblemGen.sml:1193`) monomorphises helpers against
`ground_pool`, a conjunction of the whole main problem, two or three times
per slice:

  - `translate_helpers` runs twice (preliminary and final).
  - `extensionality` runs once, with extra witness equations.

Each call re-walks the whole pool for `type_vars_in_term` and `add_grounds`.

Change:

  - Add an internal entry point to hhMonomorph (exported, documented as a
    cache hook):
    - `type pool`
    - `val pool_of : term -> pool`: the rigid tvars plus a name-to-ground-
      types map over all constants in the pool, unrestricted by names.
    - `val monomorph_in : pool -> caps -> (string * term) list -> ...`
  - `monomorph caps goal premises` becomes `monomorph_in (pool_of goal) ...`,
    so there is one code path.
  - Restricting the unrestricted map to `schema_names` gives the same lists
    as today's gated `add_ground`.
  - For the extensionality pool, extend the pool with the witness terms.
    The rigid set must not grow: if a witness has a type variable outside
    `rigid`, fall back to `pool_of` on the full conjunction.  A larger rigid
    set changes `is_ground` for entries already in the map.
  - `make_problem` computes `pool_of ground_pool` once and passes it to all
    three calls.

Check: goldens and the corpus byte-compare.

### Step 3: one skeleton and proxy pass per fact (item 2)

`make_problem` calls `firstorder` (`:1199`), which runs `formula_skeleton`,
then `introduce_proxies`, then `firstorderize`, on three supersets of the
main facts: `main_fo`, `preliminary_fo` and `final_fo`.

The skeleton and proxy steps work per fact.  The only cross-fact state is
`introduce_proxies`' `seen` list, which builds `proxy_ir.proxies`.
`firstorderize` ignores that list.  `firstorderize` itself needs the
combined head and arity table (`app_arities` also uses `length facts` for
the 45-fact cut-over), so it must still run on the combined set.

Change:

  - Compute `main_ir = introduce_proxies format (formula_skeleton
    main_terms)` once.
  - For each helper set, compute only the helpers' proxy IR, and run
    `firstorderize` on the concatenation (`main_ir` facts first, then the
    helpers, in today's order).
  - Factor out a `proxy_ir` concatenation that keeps the conjecture from
    `main_ir`.
  - The `proxies` field of the concatenation is the ordered union.  It is
    only observable through `translate_front`, which is unchanged.

Check: the order of facts given to `firstorderize` is the same as today
(main facts, then helpers), so its `Redblackmap` tables and fold orders are
the same.  Goldens and the corpus byte-compare.

Saves 2 of the 3 skeleton and proxy traversals per typed slice.

### Step 4: memoise symbols during encoding (item 5)

`encode_term` (`:581`) recomputes symbols at every occurrence:

  - `encoded_symbol` (`:542`) calls `raw_symbol` up to 5 times (string
    concatenation each time) and `mono_type_args` (`prim_mk_const`,
    `raw_match_type`, mangling, escaping).
  - `app_symbol` and `value_symbol` (`:563`, `:574`) run an SML SHA-1 at
    every `FOApp` and `FOValue` occurrence.

Change:

  - In `generated_problem` (`:1063`), build a per-problem symbol table once
    and thread it through `encode_term`, `encode_formula`, `gsy_line`,
    `premise_lines` and `helper_lines`.  Within one problem the encoding is
    fixed, so the key is just the head or the app signature:
    - `encoded : (term, string) Redblackmap.dict`, keyed by `Term.compare`,
      which is exact for heads (see `same_head`);
    - `app : (sig, string) Redblackmap.dict`, using the existing
      `signature_compare`;
    - `value : (term, string) Redblackmap.dict`.
  - Fill the tables lazily through a local `ref` inside `generated_problem`.
    This stays thread-local once step 7 runs problems in parallel, because
    each problem owns its tables.  Or fill them eagerly from the `heads`,
    `app_signatures` and `value_heads` lists that are already computed
    there.
  - Prefer eager filling if every encoded occurrence is in those lists.
    Verify this with an assertion during development, not in the committed
    code.
  - Fix the quadratic scans in the same step:
    - `unique_symbols` (`:1093`, `List.exists` over the `seen` strings)
      becomes a `Redblackset` of strings.
    - `premise_lines`' `copies` (`:823`, an association list with `List.find`
      and `add`) and `helper_lines`' `count` (`:1157`) become a
      `(string, int) Redblackmap.dict`.

Check: goldens and the corpus byte-compare.

### Step 5: `types_of_formula` allocation (found during planning)

`types_of_formula` and `types_of_fo_term` (`:414`) build a list of every
type of every head at every occurrence with `@` and `List.concat`.
`generated_problem` then appends these for all formulas and de-duplicates
with `distinct_types`.

Change: fold into an accumulator that keeps first occurrences: a
`Redblackset` for membership plus a reversed list for order.  It must give
exactly `distinct_types (all_types)` in the same order.  Note that
`all_types` is built as `types_of_formula formula @ result` over a
`foldl`, so the formula order is reversed.  Keep that.

Do this step only if step 0 shows `types_of_*` or the GC in the profile.

### Step 6: TPTP printing without nested concatenation (item 9)

`string_of_formula` and `string_of_term` (`hhTptpProblem.sml:128` and
`:171`) concatenate nested strings with `^`, so each subterm string is
copied once per nesting level, O(size x depth).  `export_pb_in` then builds
the whole problem string before writing it.

Change:

  - Rewrite the printers in `hhTptpProblem` to prepend fragments to a
    `string list` accumulator, for example `term_frags : format -> tptp_term
    -> string list -> string list`.
  - Keep `string_of_problem` as `String.concat (rev frags)`; selftest uses
    it for goldens.
  - Add `output_problem : TextIO.outstream -> format -> string -> problem ->
    unit`, which writes the fragment list.
  - Build the fragment list completely before opening the file.  Today a
    `Fail` from `check_special` leaves no file, because the string is built
    before `openOut`.  Keep that.
  - `hhProblemGen.write_problem` (`:1357`) uses `output_problem`.

Check: goldens (these compare `string_of_problem` output directly) and the
corpus byte-compare.

Phase 1 ends here: run smoke, re-run the bench, and record
`.agent-files/evidence/speedup/phase1/` against the baseline.

## Phase 2: less export work across slices

### Step 7a: export each distinct problem once (item 7, part 2)

`problem_key` (`hhSchedule.sml:77`) includes the prover, but problem
content doesn't always depend on it:

  - **Legacy FOF:** `hhExportFof.fof_export_pb` depends only on
    `(conjecture, named)`, and `named` depends only on
    `(filter, effective count)`.
  - **Generated:** content depends on `(filter, count, format, type_enc,
    lam_trans, mono_iters, effective mono_instances)`.
    - The effective `mono_instances` is `mono_instances options config slice`
      (`:142`), and it depends on the prover's floor.
    - `hhSlice.encoding_of` may also adjust the encoding per prover.  So key
      on the encoding after adjustment, not on the slice's strings.

In the default portfolio, the knn-512 FOF problem is exported 3 times, and
the knn-128 and knn-32 FOF problems twice each.

Change:

  - In `export_problems`, compute a content key per distinct problem (a
    local datatype, not a string), export the first slice with each content
    key, and link the others.
  - Link with `Posix.FileSys.link` from the first slice's `atp_in` into the
    other slices' directories, falling back to a copy on `OS.SysErr`.
  - `problem_path` and the per-slice directories stay unchanged, so
    `run_slice`, hhEval (`hhEval.sml:1969`, `:2057`), the cache key (which
    hashes content, not path) and the selftest at `selftest.sml:3841-3847`
    (distinct paths) don't change.

Check: selftest, then the corpus compare.  Every slice's `atp_in` must be
byte-identical to the baseline, and the count of distinct inodes must drop
as expected.

### Step 7b: generated problems on worker threads (item 7, part 1)

This needs thread-safety discipline.  Facts established while planning:

  - **Thread-safe already:**
    - `Type.gen_tyvar` and `Term.genvar` use `Portable.make_counter`, which
      is a `Synchronized.var` on Poly/ML.
    - hhLamTrans and hhMonomorph keep their state in refs local to each
      call.
    - HOL terms are immutable.
    - Reading the constant table (`prim_mk_const`) is safe while nothing
      writes to it.
  - **Not thread-safe; must stay on the calling thread:**
    - `mlThmData.thml_of_namel` under `smlRedirect.hidef`, which redirects
      the process-wide stdout.  (The existing comment at
      `hhSchedule.sml:148` says so.)
    - `hhProblemGen.memoized_lambda`'s `entries` ref (`:1325`).
    - The legacy FOF path (`hhExportFof`), through
      `hhTranslate.translate_cache_glob` (`hhTranslate.sml:14`), an
      unsynchronized global dict.  A lost update would only cost a cache
      miss, but keep this path serial rather than reason about it.

Change:

  1. Split `hhProblemGen.export_pb_in` (`:1363`) into:
     - `prepare_export memo options (conjecture, named)`: presimp, optional
       pre-mono, and the memoized lambda pass, all on the calling thread;
     - `finish_export prepared file`: `make_problem`, printing and writing,
       which is pure apart from its own file.
     Keep `export_pb_in` as their composition, so the selftest and hhEval
     callers are unchanged.
  2. In `export_problems`, run on the calling thread:
     - all `named_for` fetches;
     - all legacy FOF exports;
     - all `prepare_export` calls.

     Then run the `finish_export` calls in a bounded pool of
     `Int.min (#cores options, n)` `Thread.fork` workers, pulling from a
     shared queue under a mutex.
     - Copy the worker and queue pattern of `run_in` (`hhSchedule.sml:577`)
       by factoring it into a small local helper.  Don't duplicate it.
     - Then do the 7a linking.
  3. **Errors:** collect the result or exception for each problem.  After
     every worker has joined, re-raise the exception of the earliest problem
     in schedule order.  Today the first failing export, in schedule order,
     raises.  Keep that observable behaviour, apart from timing.
  4. **Interrupts:** if the calling thread is interrupted, for example by
     the user's C-c, interrupt the workers and join them before
     re-raising.  Otherwise `with_problem_dir`'s `Portable.finally` cleanup
     could remove the root while workers are still writing to it.  Run the
     join with interrupts masked, as `hhProver.start_process`' cleanup does.
  5. **Memory:** concurrent problems scale peak memory roughly with the
     worker count.  Measure the peak RSS in the bench.  If it grows too
     much, cap the workers lower (for example at 4) and say so in a comment.

Check: the selftest, including its export and scheduler sections (they run
under `with_problem_dir`); the corpus byte-compare (see Hazards); and the
bench at 1, 4 and 16 cores.  Also run one forced-interrupt test in the
harness (not in repo selftest): interrupt export mid-way, and check that no
thread survives and the root is removed.

Phase 2 ends here: run smoke, re-run the bench, and record
`.agent-files/evidence/speedup/phase2/`.

## Phase 3: start provers while later problems are still exported

### Step 8: pipeline export into `run_in`

Today `run_in` (`hhSchedule.sml:230`) runs in this order:

  1. `export_problems` for every slice;
  2. `hhCache.prune`;
  3. probing every config;
  4. starting the clock (`execution_started`, `deadline`, `hard_deadline`);
  5. launching `worker_count` slice workers, which pop `work` strictly in
     schedule order (`get_work`, `:282`).

The first prover therefore waits for the slowest export.  The default
portfolio puts the 8 legacy-FOF anchors first, and those are the cheapest
problems.  So once each slice waits only for its own problem, the first
provers can start after a fraction of today's export time.  A proof found
early also stops the whole schedule before the remaining problems are
exported.

#### Decision for the user: when does the clock start?

The `timeout` option is the wall-clock budget, counted from
`execution_started`.

  - **(a) Recommended: start the clock when the slice workers launch**,
    after rankings, fetches and probing, but before most of the export.
    - `timeout` then bounds the proof-search phase including the export
      that overlaps it, so the total latency of `hh` falls.
    - A slice whose problem is ready late gets
      `min(slice_budget, hard_deadline - now)`.  That is the same rule as a
      slice that starts late today because cores were busy.
    - This changes what `timeout` means.  Document it in
      `release-notes/next-release.md` and in the `timeout` option's doc
      string in `hhConfig`.
  - **(b) No change in meaning: keep the clock at "all problems
    exported".**  Slices still start early, but `deadline` is only fixed
    once the last export finishes.
    - Until then, a running slice is limited only by its own
      `slice_budget`.
    - The `get_work` deadline check counts as "not yet past the deadline".
    - This helps only when a proof is found before the last export
      finishes.  It needs a provisional deadline in `get_work` and `await`,
      so it is somewhat more complex.

The rest of this step is written for (a).  Under (b) only the deadline
bookkeeping in sub-step 4 differs.

#### Design

  1. **Serial prefix, on the calling thread before any thread starts:**
     - rankings are already checked (`ranking_for`, `:158`);
     - all `named_for` fetches;
     - `hhCache.prune`;
     - probing every config.

     Fetches run under `smlRedirect.hidef`, which redirects the
     process-wide stdout.  Running them while slice workers emit progress
     events would swallow those events.  So no fetch may overlap any
     other thread.
  2. **Export threads.**
     - **One serial exporter thread** takes the distinct problems in
       schedule order (`distinct_problems` already keeps first
       occurrences in order).  For each one it either:
       - runs the legacy-FOF export itself.  This is the only thread that
         touches `hhTranslate.translate_cache_glob`, so that global needs
         no lock; or
       - runs `prepare_export` (step 7b), the only thread to touch the
         lambda memo, and queues `finish_export` for the export pool.
     - **An export pool** for `finish_export`, as in step 7b.  Its size is
       derived from `#cores options` and measured, not hardcoded as an
       invariant (see `src/holyhammer/CLAUDE.md`).
       - Start with `max (1, cores div 4)`.
       - Provers are separate processes, and slice worker threads mostly
         block in `waitpid`.  The export threads are the CPU users on the
         SML side, so they compete with the provers for cores.  Measure
         the trade-off at 1, 2 and `cores div 4` threads.
     - When a problem's file is complete, the 7a links to the other slices
       with the same content key are made first.  Then every slice with
       that problem key is marked ready.
  3. **Readiness.**
     - Add `ready : string list ref` (problem keys) under `state_mutex`,
       plus an `exports_left` count.
     - The exporter marks a problem ready and calls `signal ()`.
     - `get_work` changes from "pop the head of `work`" to "take the
       earliest slice in schedule order whose problem is ready".
     - If none is ready but exports are pending, the worker waits on
       `state_changed` with the same 100 ms / `hard_deadline` wake as
       `await`.
     - If `work` holds only slices whose export failed or was cancelled,
       the worker exits.
     - Schedule priority is kept among ready slices.  A typed slice that
       is not ready yet doesn't block the FOF slices behind it.
  4. **Clock (option a).**
     - `execution_started`, `deadline` and `hard_deadline` are taken just
       before launch, after the serial prefix.
     - `await`'s completion condition gains `exports_left = 0` (or
       stopping).  So the schedule isn't declared `Exhausted` while slices
       are still waiting for problems.
  5. **Early stop.**
     - `kill_all` sets `stopping`.
     - The exporter and the pool check `stopping` before each job, and
       drop the jobs not yet started.
     - Jobs already running finish; they are pure CPU work, bounded by one
       problem.
     - Or interrupt them, if step 7b's interrupt handling makes that safe.
  6. **Export errors.**
     - Today an export error raises from `run_in` before any prover runs.
       Keep "an export error raises".
     - On an error, call `kill_all Interrupted`, join everything, and
       re-raise the error of the earliest failing problem in schedule
       order.
     - `stop_reason` is `MaxProofs | Timeout | Exhausted | Interrupted`
       (`hhSchedule.sig:11`).  None of these means an error, but the
       reason never escapes: `run_in` raises instead of calling `finish`,
       so `ScheduleDone` is not emitted.  This is the path the
       `| error => (interrupt (); raise error)` handler in `run_in`
       already takes.  So no new constructor is needed, and hhEval's
       journals are unaffected.
     - A suggestion already verified before the error is lost, exactly as
       it would be today, where none could exist.
     - Record this choice in a comment.
  7. **Joining.**
     - `run` wraps `run_in` in `with_problem_dir`, whose `Portable.finally`
       removes the root.
     - `run_in` must therefore join the exporter and the pool on every
       exit path (normal, interrupt, error) before it returns.  Mask
       interrupts for the join, as `hhProver.start_process`' cleanup does.
  8. **API.**
     - `hhSchedule.export_problems` stays the "export everything, then
       return" entry point that hhEval uses (`hhEval.sml:1969`, `:2057`).
       Implement it on the same exporter and pool, and wait for completion.
       That avoids duplicating the code.
     - Pipelining lives only inside `run_in`.
     - The events (`SliceStarted` and the rest) are unchanged.

#### Global-state audit (before coding)

The calling thread will now overlap with the reconstruction thread
(`reconstruction_worker`), the slice workers and the export threads.
Check each of these for process-global state that the export threads also
use:

  - Reconstruction compiles SML (`tactic_of_sml`).
  - `hhReconstruct.TC_OFF` temporarily sets `show_typecheck_errors`
    through `HOLFlags.with_bflags`.
  - Error paths call `Parse.term_to_string`, for example in
    `firstorderize`'s `fail` message.

Anything shared must be read-only during export or made thread-local.
Record the findings in the step's commit message.

#### Tests (in `selftest.sml`, scheduler sections, using fixture configs)

  - **A late problem is complete when its prover starts.**  Use a fixture
    runner script that fails unless `atp_in` exists and ends with the
    conjecture line.
  - **Later slices still run.**  Give a typed slice a slow export (a large
    generated problem, or a test hook on the exporter), and check that the
    earlier FOF slices run before it is ready and the typed slice still
    runs.
  - **Early stop.**  The first slice proves.  The remaining exports are not
    started (count them through a test hook), no prover process survives,
    and the root is removed.
  - **Export error after slices have started.**  The error is re-raised, no
    process or thread survives, and the root is removed.
  - The existing scheduler, interrupt and `max_proofs` tests pass
    unchanged.

#### Measurement (needs the real provers; smoke shows E, Vampire and Zipperposition are installed)

For the same corpus as step 0, at the default timeout and at a short one
(5 s), measure:

  - the time from the `hh` call to the first `SliceStarted`;
  - the time from the `hh` call to the first `Verified`;
  - the total wall time;
  - the number of goals proved.

Under option (a), late slices can get less time than before.  So the count
of goals proved, A vs B, is an acceptance criterion: no drop beyond the
B/B control's noise.  Use the hhEval Sched engine on a sample if it is
quicker than the bench.  Record the results in
`.agent-files/evidence/speedup/phase3/`.  Run smoke once at the end.

Run Phase 3 only after phase 2 has landed, and only if export time is
still a noticeable share of a typical `hh` call.  The phase 2 measurement
decides.

## Hazards

  - **gen_tyvar names in output.**
    - `hhMonomorph.rename_apart` (`hhMonomorph.sml:87`) renames clashing
      premise type variables with `Type.gen_tyvar`.
    - Type variables left over can reach the printer as opaque sorts.  The
      comment at `hhProblemGen.sml` pass 8 says "leftover variables name
      opaque nonempty sorts".
    - The gen_tyvar counter is process-global, so these names already
      depend on what else ran in the process.  With 7b they would also
      depend on thread interleaving.
    - Before 7b, check whether a `%%gen_tyvar%%` name can appear in any
      `atp_in` of the corpus:
      - If it can't, nothing to do.
      - If it can, the byte-compare must normalise those names, and it is
        worth considering per-problem deterministic renaming.  That is a
        behaviour change, so ask first.
  - **Selftest determinism hooks.**  `memo_lambda_runs` is asserted in
    selftest.  Step 7b must keep the memo on the calling thread, so the
    count is unchanged.
  - **Orders that matter.** Several passes fold in occurrence order and
    reverse:
    - `distinct_heads (rev ...)`, `all_types` and `app_signatures`;
    - the fact order given to `firstorderize`;
    - `heads_of` for `proxy_helpers`.

    Each step that replaces a list with a map must keep the observable
    order.  The corpus byte-compare is the safety net.  Make it run over
    all 24 slices, not just smoke's winners.

## Measurement

  - **Harness:** `.agent-files/speedup/bench.sml` and a small driver script.
    - Build A (the parent commit) and B (each step's commit) in separate
      `git clone --shared` clones from the main worktree.  See the
      shared-clone-chains rule: never delete a clone others borrow objects
      from.
    - Run A and B concurrently, one timing process per clone and about 14
      processes in all, with every command fed `</dev/null`.
  - **Byte-compare:** `diff -r` the `atp_in` trees of A and B for every goal
    and slice.  It must be empty.  It is deterministic, so it runs once per
    step, not over interleaved rounds.
  - **Timing:** median wall and CPU time of `export_problems` per goal over
    5 interleaved A/B rounds, plus the B/B control.  Report the geometric
    mean speedup and the worst goal.  Results go in
    `.agent-files/evidence/speedup/<step>/`.
  - **Verification budget** (minimize-verification-time):
    - per step: the selftest once, the byte-compare once, the timing once;
    - smoke only at phase ends;
    - no full `bin/build` (the changes are confined to `src/holyhammer`),
      apart from one `bin/build -t --seq=tools/sequences/upto-parallel` if
      a shared module is touched, which this plan does not expect.

## Expected outcome (to confirm in step 0)

  - Phase 1 cuts per-slice CPU in typed slices: 2 fewer skeleton and proxy
    passes, no O(N^2) monomorph table work, no per-occurrence SHA-1, and
    linear printing.
  - Phase 2 removes 4 of the 24 default exports and spreads the 10 or so
    typed exports over the cores.
  - Export latency should then be bounded by roughly the slowest single
    problem plus the serial fetch and legacy FOF work.
  - Phase 3 hides most of what is left.  The first prover starts after the
    serial prefix plus the first FOF anchor's export, and a goal proved
    early skips the rest of the export.
