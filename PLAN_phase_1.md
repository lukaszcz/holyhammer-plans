# Plan: Phase 1 — scheduler core (slices, parallel exec, cache, params)

Status: owner decisions recorded 2026-07-19; corrected B30/S30 and
B10/S10 gates completed 2026-08-02 after the first full-corpus run
exposed an invalid timeout comparison and mixed executable provenance.
Owner: Łukasz.  Branch: `holyhammer`.  Parent plan:
`.agent-files/PLAN_sledgehammer_parity.md` (§7 Phase 1); this plan
makes that phase directly implementable.  All paths relative to the
repo root; sources live in `src/holyhammer/`.

Evidence base (all claims below are verified against these):

- Current code on this branch, HEAD `7fa1495bf` (Phase 0 complete:
  registry, runner, harness, baselines; see
  `.agent-files/reports/PHASE0_EXIT.md` and
  `.agent-files/tasks_phase_0/PROGRESS.md`).
- `.agent-files/sources/sledgehammer.ML` (schedule construction,
  `Par_List` launch, `max_proofs`, memoize),
  `sledgehammer_prover.ML` (`params`, `slice_timeout`),
  `sledgehammer_atp_systems.ML` (per-prover `good_slices` tables) —
  all read this session at the pinned mirror commit.
- `.agent-files/research/sledgehammer-source-audit.md` §2
  (slicing is the central scheduling abstraction).
- `.agent-files/reports/PHASE0_BASELINE.md` — the numbers the
  Phase 1 exit gate is measured against.
- Poly/ML capability probe run this session: `Posix.Process.fork`,
  `Posix.ProcEnv.setpgid`, `Posix.Process.exece`,
  `Posix.Process.kill` with `K_GROUP` all exist.

---

## 1. Owner decisions (record, 2026-07-19)

- **P1-1 — Process execution: direct Posix, process-group kill.**
  The Phase 0 runner's `Unix.execute` plumbing is replaced by
  `Posix.IO.pipe` + `Posix.Process.fork`; the child calls
  `setpgid(0,0)` then `exece`; the parent reads stdout from the
  pipe and kills with `Posix.Process.kill (K_GROUP pid, sigkill)`
  on budget expiry or early stop.  Rationale: `Unix.execute`'s
  abstract proc hides the pid, so only the direct child can be
  signalled — Vampire `--mode portfolio` children survive the kill
  and squat on cores the next slices need.  Fork-then-immediately-
  exec is the one safe fork pattern in a threaded Poly/ML process
  (`Unix.execute` does the same internally).  Prover-native limits
  stay as the second defence line, the watchdog as the third
  (parity plan §9 risk 1).
- **P1-2 — Gate measurement: real schedule cells + per-slice
  cells.**  `hhEval` gains a schedule-mode condition whose cell
  runs the actual `hhSchedule` (thread pool, budgets, group kill,
  early stop, cache) on the goal, with a per-cell core budget so
  total machine load is controlled; per-slice one-shot cells are
  kept as a second condition kind (the substrate for Phase 8's
  greedy-set-cover tuning).  The Phase 1 gate is a full-corpus,
  equal-wall-time schedule run at 30 s that preserves exact full-time
  E/128, Vampire/96, and Zipperposition/128 baseline anchors and beats
  a freshly reproduced current-source-state B30 union on both proved and
  reconstructed counts.  The historical Phase 0 B30 union (9,507
  proved = 38.46 %, 8,050 reconstructed = 32.56 %, of 24,721 goals)
  remains a separately reported fixed threshold.
- **P1-3 — Interactive semantics: first verified suggestion
  returns.**  The scheduler API takes `max_proofs` and counts
  *reconstruction-verified* suggestions (stricter than
  Sledgehammer, which increments its counter at ATP-success time
  before preplay — verified in `sledgehammer_prover_atp.ML:313`;
  recorded delta).  The blocking interactive path (`hh`,
  `holyhammer`, tactic) passes `max_proofs = 1`: it cancels all
  remaining slices and returns the moment one suggestion
  verifies.  A failed reconstruction does *not* stop the search.
  The harness and later Phase 7 async UX use the full
  `max_proofs = 4` semantics; Phase 7 flips the interactive
  default when streaming makes the wait visible.
- **P1-4 — Options surface: string-keyed `hh_set`.**  One key
  namespace shared by the config file, env vars, and the REPL:
  `hh_set : string * string -> unit` with typed validation at set
  time, `hh_get`, and `hh_params ()` printing every effective
  value with provenance.  Precedence: runtime set > config file >
  env > built-in default.  Internally a single typed record
  snapshot feeds the scheduler; no stringly-typed values cross
  module boundaries.  `set_timeout` kept as a deprecated alias.
- **P1-5 — Cache hashing: reuse in-tree SHA-1.**  Cache keys use
  the existing portable `src/portableML/SHA1` (what Isabelle's
  memoize uses).  **Recorded deviation** from the parity plan §7
  Phase 1 text ("SHA-256 of (problem text, command line)") —
  owner-approved 2026-07-19.  Non-adversarial keying; SHA-1 is
  sufficient and adds zero new code.  `hhEval`'s
  `/usr/bin/sha256sum` subprocess for binary identity in run
  headers is unchanged (once per run, not per lookup).
- **P1-6 — Corrected gate protocol: eight slices, pinned binaries,
  fresh B.**  Owner-approved 2026-07-22 after the original TASK_11
  S30 completed.  Eleven effective slices on eight cores require two
  budget waves, so the original nominal 30/10-second slices received
  about 15/5 seconds and were not comparable with full-time B cells.
  Recovery also mixed an unpinned `/usr/bin/eprover` worker into an
  experiment whose header named E 3.2.5-ho.  Those S30/S10 artifacts
  are diagnostic-only.  The corrected gate requests exactly eight
  frozen slices on eight cores, pins absolute executable
  path/version/hash triples, uses fresh isolated caches, reproduces B
  on the same runtime source state, and treats any S-vs-fresh-B loss as
  a scheduler regression rather than an acceptable measurement
  outcome.  Literal manifest commits may differ only across recorded
  documentation-only commits that leave HolyHammer runtime sources
  identical.

---

## 2. Verified ground facts this plan builds on

Current code (HEAD `7fa1495bf`):

- `hhProver` already carries the Phase 1 hooks Phase 0 promised:
  the `slice` record `{prover, format, type_enc, lam_trans,
  nfacts, filter, extra_opts, slice_size}` and a per-config
  `slices : unit -> slice list` (today `one_slice`, one
  legacy-equivalent entry: e/128, vampire/96, zipperposition/128,
  z3/32).  `run` is synchronous; `read_process`
  (`hhProver.sml:463-546`) uses `Unix.execute`, a reader thread,
  a 20 ms-poll watchdog at `timeout + 2 s`, and single-process
  `Unix.kill`.
- `holyHammer.sml` still races whole provers: `parallel_call`
  forks one SML thread per prover config, polls `race_lemmas`,
  and `interruptkill`s losers; reconstruction (`hh_reconstruct`:
  metis + `psMinimize`, 1 s + 1 s refs in `hhReconstruct`) runs
  on the caller's thread after the race.  Scattered refs:
  `timeout_glob` (10), `premise_selection_flag`, `all_atps`,
  `eval_flag`/`eval_thy`, `race_lemmas`/`lemmas_glob`/`atp_ref`.
- Premise counts are per-prover `default_nfacts`; problems are
  exported once per prover into `<state>/<name>_files/atp_in`
  (`export_to_atp`); FOF only; axiom names `thm.<escaped>`,
  parse-back via `axioms_from_tstp`.
- `hhEval`: conditions `{cond_id, regime, selector, prover,
  timeout, reconstruct}`, JSONL journal (schema of Phase 0 plan
  §3.5), buildheap worker per theory, resume by
  `(goal_id, cond)`, report with portfolio-union rows.  One
  external prover process per worker at a time (load = ncore).
- Sledgehammer reference (read this session):
  `schedule_of_provers` truncates/extends a hand-tuned rotation
  by round-robin; `prover_slices_of_schedule` walks the rotation
  consuming each prover's `good_slices` head-first, capping
  `slice_size` at `ceil(slices_left / max_threads)` and
  decrementing `slices_left` by `slice_size`; per-slice budget
  `slice_timeout = slice_size * timeout / ceil(slices /
  max_threads)` computed from the *requested* slice count
  (`sledgehammer_prover.ML:181-187`); launch via `Par_List.map`
  with a pre-launch guard (`found < max_proofs andalso elapsed <
  timeout`) and a per-launch hard timeout of `5 * timeout`;
  memoize = SHA-1 of the argument string, one file per key, no
  bound, no LRU (we add both, parity plan §7 Phase 1).
- Baseline to beat (`PHASE0_BASELINE.md`): B 30 s portfolio union
  9,507 / 8,050 of 24,721 (38.46 % / 32.56 %).  Strongest single
  prover: Vampire 30 s, 8,798 / 7,353 (35.59 % / 29.74 %).
  Uniques at 30 s: Vampire 2,210 proved, E 506, Zipperposition
  13 — the rotation below is Vampire-heavy accordingly.
- Concurrency facts: this machine has 32 cores;
  `Thread.numPhysicalProcessors`/`numProcessors` available (used
  by `src/portableML/poly/Multithreading.sml`); Poly/ML `Mutex`/
  `ConditionVar`/`Thread` available (used throughout `src/AI`).
  HOL4 tactic machinery is *not* safe for concurrent execution
  (metis option refs, `hidef` global output redirect); today at
  most one tactic runs at a time (in an `smlTimeout` worker
  thread) — the scheduler must preserve that invariant.

---

## 3. Module designs

### 3.1 `hhConfig` options layer (extend `hhConfig.sml/.sig`)

The `hh_params` analog (P1-4), implementing parity plan §4's
"Configuration & discovery … options record" role.

Typed snapshot consumed by the scheduler:

```
type hh_options =
  {timeout : int,            (* overall wall budget, s        *)
   max_proofs : int,
   provers : string list,    (* registry names, validated     *)
   slices : int,             (* schedule length cap           *)
   cores : int,              (* worker pool size              *)
   filter : string,          (* "knn" | "none" (Phase 3: more)*)
   max_facts : int option,   (* NONE = per-slice tables       *)
   minimize : bool,
   preplay_timeout : real,   (* feeds reconstruction_timeout  *)
   minimize_timeout : real,  (* feeds minimization_timeout    *)
   cache : bool,
   cache_dir : string,
   cache_max_entries : int,
   debug_dir : string option}
```

- Key table (name, default, parser/validator, doc line):
  `timeout` 30 (**changes the Phase 0 default 10 — lands here
  per parity §5**), `max_proofs` 4, `provers`
  "e vampire zipperposition" (space-separated; each name
  validated against the registry at set *and* snapshot time),
  `slices` 0 meaning `24 × cores` computed at snapshot,
  `cores` 0 meaning `numPhysicalProcessors` else
  `numProcessors`, `filter` "knn", `max_facts` "" meaning NONE,
  `minimize` true, `preplay_timeout` 1.0, `minimize_timeout`
  1.0, `cache` false, `cache_dir` `<state_dir>/cache`,
  `cache_max_entries` 100000, `debug_dir` "" meaning NONE.
- API: `hh_set : string * string -> unit` (unknown key or
  unparsable value → HOL_ERR listing valid keys/expected form),
  `hh_unset : string -> unit` (drop runtime override),
  `hh_get : string -> string`, `hh_params : unit ->
  (string * string * string) list` (key, effective value,
  provenance ∈ set/config/env/default) plus a printer,
  `snapshot : unit -> hh_options`.
- Precedence: runtime `hh_set` > config file > env > default.
  This *extends* Phase 0's file>env>default with a runtime layer
  on top; the Phase 0 `get`/`get_int`/… functions and existing
  keys (`eval.dir`, `prover.<p>.executable`) are unchanged and
  join the same namespace.
- Reconstruction timeouts: `snapshot`-time assignment into the
  existing `hhReconstruct.reconstruction_timeout` /
  `minimization_timeout` refs (their `.sig` stays; the refs
  become implementation detail set from options).
- `holyHammer.set_timeout n` kept, implemented as
  `hh_set ("timeout", Int.toString n)` with a one-line
  deprecation note in the README; `all_atps`,
  `premise_selection_flag`, `timeout_glob` deleted
  (release-notes entry; `premise_selection_flag := false`
  becomes `hh_set ("filter", "none")`).
- Selftests: precedence including the new runtime layer,
  validation errors, provenance reporting, snapshot defaults
  (`slices`/`cores` computed), round-trip with temp
  HOME/HOLDIR fixtures.  No binaries.

### 3.2 `hhProver` async runner (rewrite the process layer, P1-1)

Interface change (`.sig`):

```
type running =
  {kill : unit -> unit,        (* SIGKILL the process group  *)
   wait : unit -> run_result}  (* join reader, reap, parse   *)

val run_async : prover_config -> run_request -> running
val run : prover_config -> run_request -> run_result
    (* = wait o run_async, kept for probe/simple callers *)
```

Implementation (replaces `read_process` internals; the public
parsers, registry, probe, and `run_result` shape are untouched):

- `Posix.IO.pipe` for stdout+stderr; `Posix.Process.fork`.
  Child: `setpgid(0,0)`, `dup2` the pipe over stdout/stderr,
  close fds, `exece(path, argv, env)`; on exec failure `_exit`.
  Nothing between fork and exec allocates or takes locks.
- Parent: close the write end, reader thread drains the pipe
  (as today), watchdog thread/poll kills the *group*
  (`Posix.Process.kill (K_GROUP pid, sigkill)`) at
  `timeout + 2 s`; `kill` from the scheduler does the same at
  any time (idempotent; ESRCH ignored).  Reap with
  `Posix.Process.waitpid`; a killed run parses as `SzsTimeout`
  exactly as Phase 0 did.
- `version_args` probing goes through the same code path.
- Selftests (hermetic, no provers): spawn `/bin/sleep` and
  assert kill-before-exit; spawn a fixture script (test-data;
  `sh` used *as a test fixture only* to simulate a forking
  prover: parent spawns a `sleep` child, prints, sleeps) and
  assert that after `kill` the *grandchild* is gone (poll
  `Posix.Process.kill (K_PROC pid, ...)` for ESRCH via the pid
  the fixture prints); exec-failure path returns
  `RunFailure`; stdout captured intact for a fixture that
  prints a recorded E output.

### 3.3 `hhSlice` (new: `hhSlice.sml/.sig`) — tables and schedule

Pure module (fully selftestable without binaries).  The `slice`
type stays in `hhProver` (registry configs return it); `hhSlice`
consumes the registry.

- **Per-prover tables** (initial, hand-written; FOF only,
  `type_enc = ""`, `lam_trans = ""` = the existing `s(·)/p(·)` +
  lifting pipeline; `filter = "knn"`; `slice_size = 1`).  These
  replace the `one_slice` placeholders in each config's
  `slices` hook:

  | prover | slices (nfacts @ extra_opts) |
  |---|---|
  | vampire | 96, 512, 32, 1024 (no slice extras; the base command supplies `--mode portfolio --schedule casc`) |
  | e | 128, 512, 32 @ `--auto`, 1024 (the base command supplies `--auto-schedule`; do not duplicate it) |
  | zipperposition | 128, 512, 32 |

  11 slices total.  Content rationale: nfacts variation is the
  only quality lever live before Phase 2 (formats) and Phase 3
  (filters); values bracket the Phase 0 defaults the way
  Sledgehammer's tables bracket theirs (16–2048).  These are
  *starting points*: a sampled harness run (§5) may reorder or
  swap entries before the exit run; systematic tuning is
  Phase 8.  Removing options already supplied by a base command
  is a command-equivalence correction, not slice tuning.  E/128,
  Vampire/96, and Zipperposition/128 must be effective-command
  equivalents of the Phase 0 B cells.  `e-legacy`/`vampire-legacy`
  registry entries are
  deleted (their Phase 0 purpose — baselines C/A — is served);
  `z3` (legacy TPTP) contributes no slices and stays callable
  per parity §5.
- **Global rotation** (hand-written, Vampire-heavy per the
  Phase 0 unique-contribution data, tuned Phase 8):
  `vampire e zipperposition vampire e vampire zipperposition
  vampire e vampire vampire` — Sledgehammer-style prover-name
  list; `schedule_of_provers` behavior as in `sledgehammer.ML`:
  filter to requested provers, truncate to `slices`, extend by
  round-robin over requested provers if `slices` exceeds the
  rotation.
- **`mk_schedule : hh_options -> (prover_config * slice) list`**:
  walks the rotation consuming each prover's table head-first
  (Sledgehammer's `translate_schedule`), skipping provers whose
  tables are exhausted, applying overrides (`max_facts` caps
  nfacts; `filter` overrides the slice filter), de-duplicating,
  and stopping at `slices`.
- **Budget**: `slice_budget schedule_len options = slice_size *
  timeout / ceil(schedule_len / cores)` — computed from the
  *actual* scheduled length, not the requested `slices` count.
  Recorded deviation from `sledgehammer_prover.ML:181` with
  rationale: Sledgehammer's requested-count formula assumes
  tables deep enough to fill the request (triplicated ×3
  filters, 60+ slices per ATP); Phase 1's 11-slice FOF tables
  would get 2.5 s fragments from a 768-slice request while 21
  of 32 cores idle.  The formulas coincide whenever tables fill
  the request, which Phase 2/3 restore.  The corrected gate takes
  the first eight frozen slices on eight cores, so
  `ceil(8 / 8) = 1` and every slice receives the full 30/10-second
  budget.  The original 11-slice/eight-core protocol had two waves
  and only 15/5 seconds per slice; its artifacts are diagnostic only.
  The corrected schedule preserves all three B anchor attempts and
  adds five fact-count variants in the same wall budget.
- Selftests: golden schedules for fixture options (provers
  subsets, small `slices`, `max_facts`/`filter` overrides),
  budget arithmetic table, rotation exhaustion, dedup.

### 3.4 `hhCache` (new: `hhCache.sml/.sig`) — result cache

- Key: `SHA1.sha1` (P1-5) of the concatenation of prover name,
  probed version string (`""` if unknown), the argv list with
  the problem-path element replaced by `SHA1` of the problem
  file *content*, and the problem content hash again as a
  separate field — i.e. moving the problem file never misses,
  changing timeout/options/content always misses, and a prover
  binary bump (new version string) misses.  Layout:
  `<cache_dir>/<key>` (flat), one JSON object per file
  (`JSONPrinter`): `{szs, used_axioms, time, version}` — the
  recorded outcome, returned as a `run_result` with
  `output_file = ""`.
- API: `lookup : hh_options -> key_parts -> run_result option`,
  `store : hh_options -> key_parts -> run_result -> unit`,
  `prune : hh_options -> unit` (called once per schedule
  invocation when the cache is enabled: if entry count >
  `cache_max_entries`, delete oldest by mtime down to 90 %),
  plus `key_of` exposed for tests.  `lookup` touches the file
  (mtime = LRU clock).  Corrupt/unparsable entries are deleted
  and treated as misses, never fatal.
- Enabled by `cache = true` (default off interactively, on in
  the harness driver, per parity §7 Phase 1).  Timeout results
  *are* cached (the argv key includes the timeout, so a longer
  rerun misses correctly).
- Selftests: key stability/normalization (same content at
  different path hits; different timeout misses), round-trip,
  corrupt-entry recovery, LRU prune order, bound enforcement.

### 3.5 `hhSchedule` (new: `hhSchedule.sml/.sig`) — executor

The generalization of `parallel_call` (which is deleted).

**Types.**

```
datatype event =
    SliceStarted of hhProver.slice
  | SliceDone of hhProver.slice * hhProver.szs * real
  | ProofFound of hhProver.slice * string list   (* axioms  *)
  | Verified of suggestion
  | ScheduleDone of stop_reason
and stop_reason = MaxProofs | Timeout | Exhausted | Interrupted

type suggestion =
  {stac : string, tac : tactic, lemmas : string list,
   prover : string, slice : hhProver.slice,
   t_prover : real, t_recon : real}

type result =
  {suggestions : suggestion list,        (* verified, in     *)
                                         (* arrival order    *)
   slices_run : (hhProver.slice * hhProver.szs * real) list,
   stopped : stop_reason, t_total : real}

val run :
  {options : hhConfig.hh_options, goal : goal,
   premises : string list,               (* ranked, longest  *)
   progress : (event -> unit) option} -> result
```

**Execution model.**

- `mk_schedule` from `hhSlice`; problem export up front on the
  calling thread (thread-safety: `hhExportFof` and
  `thml_of_namel` touch global state, so no export happens on
  pool threads): one FOF problem per *distinct nfacts prefix*
  of the ranked premise list, shared across provers (identical
  format/encoding in Phase 1), written under
  `<state_dir>/problems/<nfacts>/atp_in`.  The ranked premise
  list is computed by the caller with
  `n = max nfacts over the schedule`.
- Worker pool: `min(cores, length schedule)` Poly/ML threads;
  a mutex/condvar-protected queue of slices in schedule order;
  a global `deadline = now + timeout`; a stop flag.  Each
  worker: dequeue; if stop set or `now ≥ deadline`, exit;
  compute `budget = min(slice_budget, deadline − now + slack)`;
  cache lookup (when enabled) else `run_async` with
  `timeout = ceil budget`; on completion emit `SliceDone`,
  store to cache, and on `SzsTheorem` with axioms enqueue
  `(slice, axioms, t_prover)` to the reconstruction queue and
  emit `ProofFound`.
- **Reconstruction: one dedicated consumer thread** (the only
  sound placement — HOL4 tactic machinery is single-tactic-at-
  a-time, §2; this also matches today's practice where
  `hh_reconstruct` runs alone after the race).  It pulls ATP
  successes in arrival order, runs the existing
  `hh_reconstruct` (metis + `psMinimize` under the options
  timeouts) via `hidef`, and on success appends the suggestion,
  increments the verified counter, emits `Verified`; on failure
  logs and continues (P1-3: failures never stop the search).
  Duplicate premise-sets (same sorted lemma list as an already
  verified suggestion) are skipped without re-verification.
- Early stop: when the verified counter reaches `max_proofs`,
  set the stop flag and `kill` every running slice's process
  group.  Hard stop: at `deadline + 2 s` slack, same kill
  path, then drain the reconstruction queue head (at most the
  in-flight item) and return.  `Interrupted` (SML interrupt in
  the caller) also kills all groups — no orphans on ^C.
- Progress: `progress` defaults to a printer reproducing
  today's `log_eval` lines; the full event stream is Phase 7's
  UX contract, declared now so Phase 7 only consumes.
- Selftests (hermetic): fixture prover configs whose
  executables are test-data scripts (fixture-only `sh`, §3.2)
  that sleep/print recorded outputs — assert: early stop kills
  laggards (pool returns ≪ slice budget), `max_proofs = 1` vs
  `2` behavior, budget truncation near deadline, cache-enabled
  second run spawns zero processes (spawn counter threaded
  through a test hook in `run_async`), event sequence sanity,
  reconstruction failure does not stop the schedule (fixture
  axioms that metis cannot replay on a fixture goal).

### 3.6 `holyHammer` rewiring (edit `holyHammer.sml/.sig`)

- `main_hh`: build thmdata once, rank premises once with
  `thmknn_wdep` at `n = max nfacts` over the schedule
  (`filter = "none"` ⇒ all premises in dependency order),
  call `hhSchedule.run` with `max_proofs = 1` (P1-3), take the
  first suggestion's tactic.  `hh_pb` keeps its signature and
  restricts `options.provers` to `wanted_atps`.  `hh`,
  `holyhammer`, `hh_fork`, `hh_goal` signatures unchanged.
- `main_hh_lemmas` (the TacticToe hook, parity §8.3) returns
  `SOME (#lemmas suggestion)` from the same call — same
  minimized-lemma semantics as today, now via the structured
  result instead of the `lemmas_glob` ref.  `tacticToe.sml` is
  not edited; its `import_hh` contract is unchanged.
- Deleted: `parallel_call`, `race_lemmas`, `lemmas_glob`,
  `atp_ref`, `timeout_glob`, `premise_selection_flag`,
  `all_atps`, `export_to_atp`/`fof_dir` per-prover dirs (the
  scheduler owns export), the `eval_flag`/`eval_thy` logging
  refs (progress events subsume them; `hhEval` never used
  them).  `set_timeout` aliased per §3.1.
- Failure path (pre-Phase 5 minimum): if the schedule ends with
  ATP successes but zero verified suggestions, the error lists
  each unverified premise set and its prover, plus the problem/
  output file locations when `debug_dir` is set — never a
  silent loss.  If no ATP succeeded, today's error stands.
- README + release-notes: new options surface, deleted refs,
  30 s default, legacy registry entries removed.

### 3.7 `hhEval` schedule mode (extend `hhEval.sml/.sig`, P1-2)

- Condition type v2:

  ```
  datatype engine =
      Prover of string                    (* one-shot, as v1  *)
    | Sched of {provers : string list, slices : int,
                cores : int, max_proofs : int}
  type condition =
    {cond_id : string, regime : regime, selector : selector,
     engine : engine, timeout : int, reconstruct : bool}
  ```

  Journal schema v2: header field `schema = 2`; `Prover` cells
  emit exactly the v1 fields (plus `engine: "prover"`); `Sched`
  cells emit one line per cell with `engine: "sched"`, the
  engine parameters, the winning suggestion fields (as v1), a
  `stop` reason, `t_total`, and a `slices` array (per slice:
  slice descriptor, szs, time, cached flag).  Parsing accepts
  v1 and v2 (v1 journals — the Phase 0 baselines — remain
  readable by `report`); resume key stays `(goal_id, cond)`.
- Worker: a `Sched` cell snapshots options overridden by the
  engine record (`cores` per cell, cache on, `debug_dir` off)
  and calls `hhSchedule.run`; premises per the cell's
  regime/selector exactly as v1 (chainy pool + kNN ranking at
  max-nfacts).  Reconstruction inside the scheduler *is* the
  cell's reconstruction (`reconstruct = false` is invalid for
  `Sched` — rejected at condition validation).
- Driver: `run_eval` gains nothing; the caller sizes `ncore` to
  `machine_cores div cores_per_cell` (documented; the run
  header already records conditions, hence the engine core
  budget).  Load = `ncore × cores_per_cell` prover processes,
  predictable as in Phase 0.
- Report: `Sched` condition rows appear beside prover rows and
  union rows (same proved/reconstructed/quantile columns, plus
  slices-run and stop-reason distributions); a
  schedule-vs-union comparison table is emitted when both
  exist in an experiment set.
- Smoke suite (`run_smoke`) gains one `Sched` goal exercising
  export → schedule → group kill → reconstruction end-to-end,
  and a repeat-with-cache assertion (second run: all slices
  cached, zero spawns).
- Selftests: v2 encode/parse round-trip, v1 back-compat
  parsing, condition validation, resume with mixed v1/v2
  fixtures, report aggregation over `Sched` fixtures.

---

## 4. What Phase 1 explicitly does *not* change

No new formats or translation changes (Phase 2 — slices carry
`format`/`type_enc`/`lam_trans` fields but only FOF/""/"" values
are constructible from the tables); no premise-selection changes
beyond making the ranking shared across slices (Phase 3); no
persistence of learning state (Phase 4); no preplay ladder or
prover-based minimization — reconstruction stays metis +
`psMinimize` behind the same `hh_reconstruct` entry (Phase 5);
no HolSmt edits ever (D3); no async REPL/streaming UX (Phase 7
consumes the progress events declared here); no slice-table
tuning beyond the §5 sanity sample (Phase 8).  The Z3 legacy
TPTP entry remains callable and schedule-less (parity §5).

---

## 5. Measurement protocol (the Phase 1 exit numbers)

All runs on the harness, full corpus (P0-4: 24,721 goals, 253
theories), chainy regime, kNN selector, reconstruction enabled, on
this machine (32 cores).  Recorded in
`.agent-files/reports/PHASE1_SCHEDULE.md` + `PHASE1_EXIT.md`.

| run | conditions | purpose |
|---|---|---|
| B30-current | exact Phase 0 B E/KNN128, Vampire/KNN96, Zipperposition/KNN128 `Prover` cells, 30 s each, rerun on the gate source state | fresh like-for-like non-regression baseline |
| S30-v2 (gate) | `Sched {provers = e vampire zipperposition, slices = 8, cores = 8, max_proofs = 4}`, 30 s | preserve all three full-time B anchors and add five variants; must beat B30-current on both counts |
| B10-current | exact Phase 0 B cells, 10 s each, rerun on the gate source state | fresh latency-regime baseline, run only after S30-v2 passes |
| S10-v2 | same eight-slice engine, 10 s | must beat B10-current on both counts; also compare with historical B10 8,886 / 7,575 |
| M (tuning seed) | per-slice `Prover` cells for the 8 table entries not measured by Phase 0's B (30 s) | seeds Phase 8 set-cover tuning; sampled `--sample 4` — recorded as non-gate evidence |
| K (cache witness) | re-run of a completed S30 theory subset | exit criterion "cache hit = no process spawn": zero spawns, journal manifest unchanged |

The corrected schedule order is frozen, without post-hoc tuning, as
Vampire/96, E/128, Zipperposition/128, Vampire/512, E/512,
Vampire/32, Zipperposition/512, Vampire/1024.  The first three are
baseline anchors: their effective argv and premise prefixes must equal
the corresponding B cells.  Eight slices on eight cores form one wave,
so every slice receives the full condition timeout.

Before B30-current: run a fresh `--sample 500` corrected preflight
(about 48 goals) with exact binary pins and isolated empty caches.
Selftests and the preflight must verify schedule order, one-wave budget
arithmetic, full requested timeouts, anchor argv/premise equivalence,
manifest provenance, load, journal/report reproduction, and process
cleanup.  Sample counts are sanity evidence, never tuning input.

Every corrected experiment pins one source commit, the ordered frozen
corpus, and absolute path/version/SHA-256 triples for E 3.2.5-ho,
Vampire 5.0.1, and Zipperposition 2.1.  A mismatch aborts before cells
are accepted.  Each B/S experiment uses its own initially empty cache;
only same-experiment resume may reuse it.  The original 11-slice S30
and interrupted S10, including their mixed-E recovery provenance, are
retained as diagnostic-only artifacts and never seed corrected caches.

Compute budget (worst case = every failing cell runs to
timeout; ~60 % failure rate expected from B):

| run | drivers | worst-case wall |
|---|---|---|
| B30-current | 16 one-shot workers | 24,721 × 3 × 30 s / 16 ≈ 39 h |
| S30-v2 | 2 schedule cells × 8 cores | 24,721 × 30 s / 2 ≈ 103 h |
| B10-current | 16 one-shot workers | ≈ 13 h |
| S10-v2 | 2 schedule cells × 8 cores | ≈ 35 h |
| M | 32 workers | 24,721/4 × 8 × 30 s / 32 ≈ 13 h worst |

Runs are strictly sequential: corrected preflight, B30-current,
S30-v2, and only after the S30 gate passes, B10-current then S10-v2.
The service is capped at 32 cores, `MemoryHigh=124G`, `MemoryMax=128G`,
zero swap, `TasksMax=1280`, and cgroup-wide kill.  Baseline conditions
use 16 concurrent one-shot workers; corrected schedule runs use two
eight-core cells.  Per-theory fresh HOL processes plus journal resume
bound heap growth.  Any per-theory
process still running after 10 minutes is recycled and resumed from its
durable journal/private cache, preventing accumulated ML heap from
reaching the hard cap.  The earlier 30-minute interval reached a
125.7 GiB peak, leaving too little margin under `MemoryMax=128G`;
the 15-minute one-cell validation stayed below 33 GiB, providing
headroom for the two-cell operating point.  S10 later crossed the
124 GiB high-water mark with two 15-minute workers, so the final
operating interval is 10 minutes.
Resumable worker state and transient prover problems live on the
25 GiB `/run/user/1003` tmpfs rather than the nearly full root
filesystem; these pages are still accounted against the service's
memory cap.
When root headroom fell below 10 GiB during S10, the active S10
experiment directory and supervisor log were also relocated there
behind workspace symlinks.  Final gate evidence must be copied back to
durable storage before acceptance.
After an S30 `ENOSPC` boundary on 2026-07-31, four affected theory
journals are quarantined and rerun in full; 22,120 independently
validated rows are retained.  The completed B30 run keeps its durable
journal, manifest, and summary on root while its reproducible `pb/` and
`out/` bulk artifacts are discarded for headroom.
Monitor hourly unless a resource threshold requires an immediate
safety check.

Gate interpretation guard: corrected S runs eight concurrent,
full-time slices per goal where B contains three full-time provers.
The comparison is equal-wall-time and deliberately unequal-CPU.  It is
a valid non-regression gate because the schedule contains exact copies
of all three baseline attempts at their complete timeout.  S30-v2 must
be at least B30-current on both proved and reconstructed counts; any
loss is a scheduler regression to investigate without tuning and stops
the protocol before B10/S10.  The historical Phase 0 thresholds
(B30 9,507 / 8,050; B10 8,886 / 7,575) remain separately reported and
cannot be weakened or replaced by fresh numbers.

---

## 6. Testing, CI, style

- **Selftests** (`src/holyhammer/selftest.sml`): the hermetic
  suites of §3.1–3.7.  New test-data: fixture prover scripts
  (forking sleeper, recorded-output printer, unreconstructable-
  axiom case).  Everything runs without prover binaries.
- **CI**: `hammer-smoke.yml` (Phase 0) picks up the extended
  smoke suite automatically (§3.7), now covering the scheduler
  and the cache assertion; cadence/gating unchanged.
- **Build**: `bin/build -t --seq=tools/sequences/upto-parallel`
  green after every task; `tools/h4pedant` clean; no tabs, no
  trailing whitespace, < 80 columns.

---

## 7. Work breakdown (order = dependency order)

| id | task | size | depends |
|---|---|---|---|
| T1 | `hhConfig` options layer (keys, `hh_set`/`hh_params`, snapshot, alias) + selftests | M | — |
| T2 | `hhProver` async Posix runner (`run_async`, group kill) + selftests | M | — |
| T3 | `hhSlice` (tables, rotation, `mk_schedule`, budget) + selftests | S | T1 |
| T4 | `hhCache` (SHA-1 keys, JSON values, LRU bound) + selftests | S | T1 |
| T5 | `hhSchedule` executor (pool, reconstruction thread, early stop, events, cache) + selftests | M | T2, T3, T4 |
| T6 | `holyHammer` rewiring (options, scheduler, deletions, TacticToe hook, failure path, README, release notes); delete legacy registry entries | M | T5 |
| T7 | `hhEval` schedule mode (condition/journal v2, worker, report, smoke) + selftests | M | T5 |
| T8 | Corrected preflight + B30/S30/B10/S10/M/K; `PHASE1_SCHEDULE.md` + `PHASE1_EXIT.md` | M (compute) | T6, T7 |

## 8. Exit criteria (must all hold; = parity plan Phase 1 exit)

1. The corrected FOF-only eight-slice schedule is non-regressing
   on the harness: full-corpus S30-v2 is at least the freshly
   reproduced same-commit B30-current union on both proved and
   reconstructed counts.  It is also reported against the fixed
   historical B30 threshold (9,507 / 8,050), without substituting
   the fresh row for that historical threshold.  B10/S10 are run
   only after S30-v2 passes and obey the same fresh-baseline rule.
2. Cache hit = no process spawn: run K re-executes completed
   cells with zero prover spawns; the hermetic selftest asserts
   the same via the spawn counter.
3. Early stop verified end-to-end: group kill leaves no orphan
   prover processes after `hh` returns (selftest with the
   forking fixture; spot-checked on a live run).
4. Options record live: `hh_params ()` prints every key with
   provenance; 30 s default in force; `timeout_glob`,
   `all_atps`, `premise_selection_flag`, `parallel_call`
   deleted; `set_timeout` aliased.
5. `main_hh_lemmas`/TacticToe hook works on the new API
   (existing behavior preserved; exercised by selftest).
6. Legacy registry entries (`e-legacy`, `vampire-legacy`)
   deleted; zero remaining consumers of the old race path.
7. `bin/build -t --seq=tools/sequences/upto-parallel` green;
   selftests hermetic; h4pedant clean; reports checked into
   `.agent-files/reports/`.

## 9. Risks

1. **Fork in a threaded runtime**: undefined behavior if the
   child does more than exec.  Mitigation: the fork→setpgid→
   dup2→exece window is allocation-free by construction and
   reviewed as such; the selftest hammers `run_async` from many
   threads under load; `Unix.execute` doing the same internally
   is the standing precedent.
2. **Group-kill portability**: `setpgid`/`K_GROUP` are POSIX
   and available in Poly/ML (probe, §evidence); macOS behavior
   unverified until hardware is available — recorded, as in
   Phase 0 exit criterion 2, not silently.
3. **Reconstruction serialization bottleneck**: one consumer
   thread can lag when many slices succeed at once.  Bounded:
   `max_proofs` caps useful work at 4 verifications ×
   (1 s + 1 s); duplicates are skipped; the schedule keeps
   running while the queue drains — worst case adds ~2 s to a
   *successful* run, never to a failing one.
4. **Budget-formula deviation** (§3.3): if Phase 8 tuning shows
   the requested-count formula superior once tables deepen,
   switching back is a one-function change; the deviation and
   its trigger condition are recorded here.
5. **Cache staleness**: keys include prover version and argv,
   so binary bumps and option changes miss; the residual risk
   is a changed *export* (encoding fix) with unchanged argv —
   covered because the problem *content* hash is in the key.
6. **Compute cost of corrected baselines and gates** (about 39 h
   B30 + 103 h S30 worst case under the 16-core safety cap, then
   about 13 h B10 + 34 h S10 only after an S30 pass): resumable
   journals and same-experiment caches make interruption cheap.
   Isolated initially empty caches prevent baseline warming from
   invalidating equal-wall-time measurements.
7. **Journal v2 migration**: v1 parsing is kept and tested;
   Phase 0 reports remain reproducible from their journals.

## 10. Minor plan decisions (recorded, not owner-level)

- Slice budget computed from the actual scheduled length, not
  the requested `slices` count (deviation + rationale + revert
  trigger in §3.3/§9.4).
- Initial slice tables and rotation as in §3.3; `slice_size = 1`
  throughout Phase 1.  The gate freezes the first eight identities
  and permits only command-equivalence corrections; Phase 8 tunes.
- Cache lives in its own `hhCache` module (hermetic tests);
  flat file-per-key layout; timeout results cached; prune to
  90 % of `cache_max_entries` by mtime at schedule start.
- Problem export deduplicated by distinct nfacts prefix and
  shared across provers (valid while all slices share one
  format/encoding; Phase 2 re-keys export by
  (format, type_enc, lam_trans, nfacts)).
- Export and premise ranking happen on the calling thread;
  reconstruction on a single dedicated thread (thread-safety
  invariant, §2/§3.5).
- Progress-event datatype declared in Phase 1 with a default
  printer reproducing today's log lines; Phase 7 consumes.
- `hh` interactive `max_proofs` is pinned to 1 in Phase 1
  regardless of the option (which serves the API/harness);
  Phase 7 makes the interactive path honor the option (P1-3).
- Verified-counting delta vs Sledgehammer (which counts at
  ATP-success time) recorded in P1-3; Appendix A's
  "Parallel launch, early stop, `max_proofs`" row is satisfied
  by the stricter semantics.
- `sh` appears only as selftest fixture material (simulating
  forking provers), never in the production path.
- Journal schema v2 as in §3.7; v1 stays parseable.
- Harness `Sched` cells force cache on and `debug_dir` off;
  interactive default cache off (parity §7 Phase 1).
