# Plan: Phase 1 — scheduler core (slices, parallel exec, cache, params)

Status: owner decisions recorded 2026-07-19; ready to implement.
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
  greedy-set-cover tuning).  The Phase 1 gate is a full-corpus
  schedule run at 30 s beating the Phase 0 B 30 s portfolio union
  (9,507 proved = 38.46 %, 8,050 reconstructed = 32.56 %, of
  24,721 goals) on both counts.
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
  | vampire | 96, 512, 32, 1024 (all `--mode portfolio --schedule casc`) |
  | e | 128 @ `--auto-schedule`, 512 @ `--auto-schedule`, 32 @ `--auto`, 1024 @ `--auto-schedule` |
  | zipperposition | 128, 512, 32 |

  11 slices total.  Content rationale: nfacts variation is the
  only quality lever live before Phase 2 (formats) and Phase 3
  (filters); values bracket the Phase 0 defaults the way
  Sledgehammer's tables bracket theirs (16–2048).  These are
  *starting points*: a sampled harness run (§5) may reorder or
  swap entries before the exit run; systematic tuning is
  Phase 8.  `e-legacy`/`vampire-legacy` registry entries are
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
  the request, which Phase 2/3 restore.  With 11 slices ≤
  cores, every slice gets the full 30 s concurrently — the
  schedule strictly subsumes the B-union conditions and adds
  nfacts variation, which is the portfolio-effect claim the
  exit run must demonstrate.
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
theories), chainy regime, kNN selector, cache enabled, on this
machine (32 cores).  Recorded in
`.agent-files/reports/PHASE1_SCHEDULE.md` + `PHASE1_EXIT.md`.

| run | conditions | purpose |
|---|---|---|
| S30 (gate) | `Sched {provers = e vampire zipperposition, slices = default, cores = 8, max_proofs = 4}`, 30 s | the gate row: beats B 30 s union 9,507 / 8,050 on proved *and* reconstructed |
| S10 | same engine, 10 s | latency-regime row; comparison with B 10 s union (8,886 / 7,575) |
| M (tuning seed) | per-slice `Prover` cells for the 8 table entries not measured by Phase 0's B (30 s) | seeds Phase 8 set-cover tuning; sampled `--sample 4` — recorded as non-gate evidence |
| K (cache witness) | re-run of a completed S30 theory subset | exit criterion "cache hit = no process spawn": zero spawns, journal manifest unchanged |

Before the recorded S30: one `--sample 500` preflight (≈ 48
goals × both engines) to validate the tables' sanity and the
load model; table adjustments from the preflight are recorded
in the report (systematic tuning stays Phase 8).

Compute budget (worst case = every failing cell runs to
timeout; ~60 % failure rate expected from B):

| run | drivers | worst-case wall |
|---|---|---|
| S30 | 4 workers × 8 cores | 24,721 × 30 s / 4 ≈ 51 h; realistic ≈ 30 h (successes stop early) |
| S10 | 4 × 8 | ≈ 17 h worst |
| M | 32 workers | 24,721/4 × 8 × 30 s / 32 ≈ 13 h worst |

Journal resume makes interruption cheap; the cache makes
re-runs incremental (parity §9 risk 5 mitigation starts paying
here).

Gate interpretation guard: S30 runs 8 concurrent slices per
goal where the B union effectively ran 3 concurrent provers —
the comparison is exactly the "portfolio effect realized" claim
(more, better-diversified attempts in the same 30 s wall), not
an equal-CPU comparison; the report states this.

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
| T8 | Preflight + runs S30/S10/M/K; `PHASE1_SCHEDULE.md` + `PHASE1_EXIT.md` | M (compute) | T6, T7 |

## 8. Exit criteria (must all hold; = parity plan Phase 1 exit)

1. FOF-only slice schedule beats the Phase 0 one-shot baseline
   on the harness: full-corpus S30 ≥ B 30 s portfolio union on
   both proved (9,507) and reconstructed (8,050) counts.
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
6. **Compute cost of S30** (~30–50 h wall): resumable journal,
   preflight before the recorded run, and the cache make
   interruption and re-runs cheap; only S30 is gate-critical.
7. **Journal v2 migration**: v1 parsing is kept and tested;
   Phase 0 reports remain reproducible from their journals.

## 10. Minor plan decisions (recorded, not owner-level)

- Slice budget computed from the actual scheduled length, not
  the requested `slices` count (deviation + rationale + revert
  trigger in §3.3/§9.4).
- Initial slice tables and rotation as in §3.3; `slice_size = 1`
  throughout Phase 1; preflight may adjust; Phase 8 tunes.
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
