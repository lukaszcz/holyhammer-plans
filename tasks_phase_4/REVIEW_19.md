# TASK_19 independent review — 2026-09-11

**CHANGES REQUIRED. Source is not approved.**

Reviewed the uncommitted implementation against HEAD
`286ebd3ee4b0edbbda5a4de790fc5f5fdd9bbc`, after reading `AGENTS.md`,
TASK/HANDOFF 13, 16, 18, and 19, the Phase 4 plan's §§1–4, 9.1–9.4,
10.1, 12.1, and W7 boundary, the current Store/Assemble/Session contracts,
and `holyHammer.sig/.sml`. I reviewed every changed hunk, including the
untracked `learning-process.sml`. No implementation or `PROGRESS.md` file was
edited.

Locations below use:

- `S = src/holyhammer/hhLearnSession.sml`
- `T = src/holyhammer/selftest.sml`
- `P = src/holyhammer/learning-process.sml`

## Findings

### 1. P1 — Refreshing after another process resets the journal keeps serving an
old-epoch model and leaves both control and durability diagnostics stale

`learning_reload_captured` reads the current committed journal at
`S:2986`, but never adopts `#epoch committed` into the worker/control fence.
It builds an epoch-new generation at `S:2994–3010` and calls
`install_staged` at `S:3015`; that installation is rejected against the old
`worker_epoch`. Worse, a model already memoized in the source token remains
compatible with that same old local epoch and can still be returned by
`acquire_generation`. The refresh therefore does not implement the plan's
requirement that another process's reset is observed when the journal is
refreshed.

A source-authoritative generated HOL selftest reproduced this without editing
the repository. It started a real Session worker at epoch 0, published a
committed view, durably committed a reset through the real Store writer, then
called the production `learning_reload_captured`. The journal was at epoch 1,
but the old model was still returned and diagnostics still said epoch and
committed generation 0:

```text
prior=true after=true replay=1 diagEpoch=0 diagGen=0 modelGen=4
committed reload retains an old-epoch model and stale diagnostics ... OK
review service shuts down ... OK
```

The generated harness was built with repository `bin/Holmake selftest.exe` and
run through its generated executable, not by piping SML into `bin/hol`. It
exited 0. Evidence is under `/tmp/task19-astra-review/`:
`selftest.sml`, `reload-probe.log`, and `reload-probe.status`. The log SHA-256
is `25c465f17523d9cd7275ef5c462208e485f4f5bc78e46b50d04ba6be87a2f4eb`.

The same reload also creates a second consistency defect. The evidence,
epoch, and generation come from the first replay, but the durable digest is
obtained by a separate replay only after base loading/model construction
(`S:2998–3009`). A concurrent append/reset can therefore label the old model
with a newer transaction's digest. A durable-generation receipt must come
from one coherent replay, or the second replay must validate and retry the
whole construction.

**Required:** make refresh atomically reconcile external epoch/generation
changes, retire/cancel old local work and views, and publish a generation whose
evidence, epoch, sequence, and digest all describe one committed prefix. Add a
real two-process refresh/reset regression; the current old-writer helper's
manual `worker_set_epoch` at `P:218–219` masks this missing production path.

### 2. P1 — `Failed` and `Cancelled` are declared terminal, then resurrected
on reset retry

`hh_learning_wait` treats `Failed` and `Cancelled` as final
(`S:2688–2703`). A failed reset stores its pending transaction and sets exactly
one of those final statuses (`S:2863–2873`). On a later successful flush,
`retry_pending_reset` changes the same job back to `Queued` and runs its scan,
or changes it directly to `Completed` (`S:3129–3142`).

This is observable in the landed authoritative test itself: it requires the
same relearn handle first to return `Failed` and later to return `Completed`
(`T:15127–15143,15171–15178`). Two waiters can consequently receive different
"final" answers for one job, and diagnostics erase a previously reported
failure by moving the job between status buckets. Cancellation has the same
problem.

**Required:** define monotonic status semantics. If retained durable work means
the command is still live, keep it nonterminal and report the persistence
error/pending state separately. If an attempt is terminally failed/cancelled,
do not later mutate that handle or perform unreported continuation under it.
Preserve relearn's captured scan behind the successfully retried barrier using
truthful job ownership. Add multi-waiter failed/interrupted reset tests.

### 3. P1 — Reset enqueue and epoch fencing are not one ordered operation

The reset command is appended and `reset_fence` is set under the learning lock
at `S:2928–2941`. The lock is then released. Only afterward does the caller
reread the mutable control epoch, compute `epoch + 1`, and call
`worker_set_epoch` (`S:2942–2952`). A command worker finishing an earlier
command can dequeue and complete this reset in that gap; it does not need the
later broadcast because it can already be running. If it commits first,
`finish_durable_reset` advances the control epoch, and the enqueueing thread
then fences the worker to one epoch beyond the durable journal. Subsequent work
cannot commit.

There is a related diagnostics race. A materializer validates its old work at
`S:1915`, releases the worker lock, and records old-delta counts at
`S:1916–1919`. A reset can establish its fence and run
`reset_retired_counts` between those operations, after which the old
materializer overwrites the retired/base-only diagnostics even though its
commit will be rejected.

**Required:** assign the reset target and establish the session/worker
publication fence before the command can be dequeued, under an ordering that
cannot advance beyond the committed reset. Epoch-check diagnostics publication
as well as model publication. Add bounded barriers for both interleavings.

### 4. P1 — The control queue defeats TASK_18 coalescing and the configured
commit interval

The new command worker runs only one scan at a time. Every scan enqueues one
TASK_18 ticket and immediately calls `worker_flush` with a hard-coded 24-hour
deadline (`S:2745–2746,2778–2789`). The next command is not dequeued until that
flush returns (`S:2906–2921`). `hh_automatic_learn` uses this exact path
(`S:2972–2978`). Thus separate automatic or explicit acquisitions can never
coalesce in TASK_18, and the configured commit interval has no effect on
control-originated learning. Each command forces its own durable transaction.
The test codifies this accidental behavior by requiring two commits for two
requests that overlap at the control layer (`T:15094–15101,15159–15164`).

This conflicts with the inherited one-coalescing-worker/max-pending-interval
contract and makes automatic learning write once per event rather than batching
for at most the configured interval. Explicit `wait` can await eventual
commit; it does not require serial forced flushes.

**Required:** allow compatible learning commands to enter the coalescing worker
before awaiting their individual tickets, while retaining reset/relearn order.
Automatic work must use the configured maximum interval. Do not substitute a
24-hour internal flush for caller deadlines or graceful-shutdown control. Add
multiple automatic-command coverage showing one coalesced commit and the
configured deadline behavior.

### 5. P2 — Two validated learning options are ignored and journal
maintenance is never invoked

`start_learning` consumes automatic mode, roots, commit interval, and cache
policy, but destructures the options with `...` at `S:3064`. Neither
`compaction_journal_bytes` nor `compaction_snapshot_factor` is used anywhere in
Session, and no production code invokes `hhLearnStore.compact`. The two
Task16 options therefore have no service semantics; only Store tests use the
maintenance API. No later lifecycle/public-forwarding task owns interactive
journal compaction.

**Required:** construct the supplied strict-AND maintenance thresholds and run
bounded post-commit maintenance without falsifying command durability. Retain
and diagnose failed/interrupted maintenance exactly as required by the Task13
contract. Add configured-threshold service tests.

### 6. P1 — The graceful-exit hook does not own all running learning services

Every `initialize` overwrites the pre-existing singleton `active_service`
(`S:744`). The one `OS.Process.atExit` hook flushes only whatever service was
initialized most recently (`S:3254–3264`), whether or not that service ever
started learning. If service A has accepted pending work and service B is
later initialized, normal exit attempts shutdown on B (`LearningNotRunning`)
and silently abandons A. This is especially unsafe once explicit evaluation or
lifecycle services coexist with the interactive service.

In addition, every submitted or rejected job is retained forever in `history`
(`S:2933`), solely so diagnostics can rescan all handles
(`S:3270–3293`). Automatic learning therefore accumulates a mutex, condition
variable, and status cell per event for the life of the process.

**Required:** register/unregister actual running controls for bounded exit
flush, or enforce and validate a real singleton before acceptance. Keep only
active handles plus cumulative terminal counters; do not make diagnostics an
unbounded ownership root. Test two initialized services with pending work and
normal process exit.

### 7. P2 — The subprocess harness can orphan retrying HOL processes, and the
lifecycle acceptance probes are too weak

The generated `learning-process.exe` is a shell wrapper which launches
`bin/hol`. `bounded_wait` kills only the wrapper PID (`T:15212–15223`), not its
process group or HOL child. There is no exception/interruption cleanup around
the sequence. In the `old` action, a missing release first raises after ten
minutes (`P:15–23,200–208`), but that exception occurs inside TASK_18
materialization and can be retried, so it is not a reliable process-level
termination bound.

I found a real orphan left by the prior TASK_19 work while reviewing:

```text
PID 99305, PPID 1, elapsed 04:49:26, state Sl
/home/lukasz/.../bin/hol ... learning-process
VmRSS 412612 kB, 5 threads
HHLEARN_ACTION=old
HHLEARN_ROOT=/tmp/task19-proc-manual2
HHLEARN_CONTROL=/tmp/task19-o2
fd 6 -> /tmp/task19-proc-manual2/state.lock (deleted)
```

It was waiting in a futex after its wrapper/parent and fixture disappeared. I
terminated it; no matching TASK_19/helper process remains. The manual fixture
name shows that this orphan was not the reported broad-build child, but it
proves the helper's lifecycle defect and can consume resources in later runs.

The local interrupted-flush assertion only proves that its caller thread was
interrupted; it releases the model gate and lets both jobs complete naturally
without checking pending state at the interruption or recovering it through a
new flush (`T:15102–15123,15168–15170`). The shutdown assertion exercises only
an already idle success, with no elapsed bound, blocked operation, timeout,
failed flush, or cancellation status (`T:15151–15185`). There is no
source-authoritative cancellation transition test.

**Required:** run helpers in a killable process group (or exec HOL directly),
kill/reap the complete tree on deadline and every exceptional exit, and make
helper timeout terminal rather than retryable materialization failure. Add
adversarial bounded shutdown, interrupted-flush pending/recovery, and exact
cancel/failure status tests. Keep the real restart/reset/relearn subprocess
coverage, which is otherwise the right kind of authority.

## Broad-timeout investigation

The reported 3600-second broad run is not a completed gate. Its duration alone
is not evidence of a TASK_19 regression: TASK_18's unchanged-source full
HolyHammer harness and broad gate each took about 14,550 seconds (roughly four
hours), so a one-hour external limit is known to be insufficient. The reported
1,473 `OK` lines and no preceding failure are consistent with timing out in
the pre-TASK_19 long suite. No repository `selftest.log` remained for an
independent line-by-line check.

The orphan above is a separate real leak that must be fixed, but its manual
fixture path means it cannot truthfully be blamed for that broad timeout. A
final broad gate needs a limit above the established full-suite runtime and a
post-run process-tree check.

## Accepted portions

- `CacheDisabled` bypasses source and assembled cache reads/publication while
  still rebuilding an in-memory model. The local test also checks that no
  learning-cache directory is created.
- Automatic-off gating permits explicit learning, and read-only startup uses
  `CacheReadOnly`; no public `holyHammer` forwarding was added prematurely.
- `hh_learn`/`hh_relearn` capture their source before queue insertion, and the
  pending reset retains the captured relearn scan. The scan-order intent is
  correct apart from findings 2 and 3.
- Reset uses the Task13 durable reset operation and does not delete base data.
  The real process test correctly exercises a Store epoch rejection.
- No ATP invocation, selector retuning, HolSmt change, Phase 7 `hh_info` UX, or
  TASK_21 heap wiring was introduced.
- Build rules and clean entries for the process helper are present.

## Checks run

```text
cd src/holyhammer && timeout 300 ../../bin/Holmake selftest.exe
# exit 0; loader refresh/typecheck only

tools/h4pedant/h4pedant src/holyhammer
# exit 0

git diff --check
# exit 0

/tmp/task19-astra-review/selftest.exe
# exit 0; production external-epoch reload defect reproduced
```

The first command is not claimed as a selftest execution. The full harness and
broad gate were not rerun under another known-insufficient one-hour limit.

Reviewed source hashes:

```text
6b1d1a3042edddc7146b28a5a30180ec9efacc9c6dbdf547f87bedd0b1c44261  src/holyhammer/Holmakefile
91dbf7a49b616ed85dd9ca4862b98e6f41f254a7884bb9fe4b90aec43372d615  src/holyhammer/hhLearnAssemble.sig
3a3bc1fe0fb4f2b48357426782004b4269207e2532dc0e3b7944625e910ba7c4  src/holyhammer/hhLearnAssemble.sml
e1273fb222e6280ea292cb2176dd6c7375d29434e9edebfa4be0fcb1a4682a16  src/holyhammer/hhLearnSession.sig
dcf2c7d6e544fa72f06cb2e9d2d313098bb236934f6555c5eff41dd036ced570  src/holyhammer/hhLearnSession.sml
0f8c1d55924f0506042a588879e6000e1f4fdd0f9386658b8c6088b0624162af  src/holyhammer/selftest.sml
2de7dc2c500fef280f61bc6d8c47142c17ecaad730be5e2b08b783f926496769  src/holyhammer/learning-process.sml
```

# Definitive rereview after Sol's fixes — 2026-09-12

**CHANGES REQUIRED. TASK_19 is not approved.**

I reread `AGENTS.md`, the complete Phase 4 plan, TASK/HANDOFF 13, 16, 17,
18, and 19, `FIXES_19.md`, `HANDOFF_19.md`, `holyHammer.sig/.sml`, and the
current Store/Assemble/Session interfaces. I inspected every current changed
hunk and the complete untracked `learning-process.sml`. I did not edit the
implementation or `PROGRESS.md`.

The fixes do close the original monotonic-terminal-status defect, restore
TASK_18's natural coalescing/commit interval, consume the configured strict-AND
compaction values, replace terminal-job history with active ownership plus
counters, register both running controls for exit, and substantially strengthen
the restart/reset/relearn lifecycle coverage. The coherent committed receipt
also removes the original two-replay digest mismatch. Four actionable issues
remain.

## Rereview findings

### R19-R1 — P1 — A command already selected by the control worker can cross a
reset/reload fence and enqueue hidden post-reset work

`run_learning_command` reads the mutable control epoch and then calls
`submit_learning_scan` after releasing the learning lock
(`hhLearnSession.sml:3082–3089`). `submit_learning_scan` changes status and
enters the TASK_18 queue without rechecking the reset fence, the command's
liveness, or the worker epoch (`:2936–2945`).

Both reset paths can run in that gap. The local reset establishes the worker
fence under the learning lock (`:3117–3140`), but only retires commands still in
`queue`; it does not retire/cancel `current`. More seriously, external-epoch
reconciliation records and later cancels `current`, clears it, advances both
control and worker epochs, and releases the lock (`:3190–3227`). The old
command can then resume, observe the *new* mutable epoch, and enqueue its
pre-reset captured scan under that epoch. Its learning job is already terminal
`Cancelled`, so monotonic status hides the later side effect, while TASK_18 is
free to durably repopulate the just-reset journal.

The landed reset-cancellation test blocks after the TASK_18 ticket has already
been submitted, so it cannot exercise this interleaving. The process refresh
test likewise has no current control command at reconciliation.

**Required:** bind each non-reset command to an epoch/order while it is owned by
the control queue, atomically validate command liveness and the fence at TASK_18
submission, and make `enqueue` reject a supplied epoch inconsistent with the
worker epoch. Add bounded barriers before TASK_18 submission for both local
reset and external refresh; a cancelled command must produce no later journal
operation.

### R19-R2 — P1 — Automatic-off/read-only shutdown can rewrite the journal

`start_learning` configures maintenance even when `automatic = false` and opens
a writer unconditionally (`:3322–3367`). Every `learning_flush`, including the
idle flush performed by `learning_shutdown`, then invokes compaction
(`:3463–3498`, `:3521–3539`). Thus a read-only session with no explicit learn
request rewrites any journal currently over the configured thresholds.

A source-authoritative generated HOL executable reproduced this on the current
objects. It seeded one committed reset, started controls with
`automatic = false`, configured thresholds 0/0, submitted no learning command,
and called production `learning_shutdown`:

```text
before=1 after=2 automatic_off_shutdown_wrote=true
```

Build and run both exited 0. Evidence:
`/tmp/task19-astra-rereview/{selftest.sml,build.log,run.log}`; run-log SHA-256
`ae291b572efeae535a7de92f54cc9b3b64486a3cbd3673c7fcdb378bee4402cd`.
The existing `readonly` subprocess uses `start_learning_controls` directly
without maintenance thresholds, so its byte-equality assertion masks the
production `start_learning` path.

**Required:** automatic-off startup/shutdown must remain read-only unless an
explicit control has elected to write. Defer writer/maintenance activity or
track explicit-write ownership, and test the production `start_learning` path
with a maintenance-eligible existing journal and no explicit command.

### R19-R3 — P1 — Maintenance is neither deadline-bounded nor singly owned,
and its diagnostics have no error ownership

The worker calls post-commit maintenance with a permanently false cancellation
callback (`:2172–2177`). It has already changed its TASK_18 state to idle, so a
concurrent explicit flush can call `run_learning_maintenance` a second time.
The function snapshots pending state but has no in-progress owner or generation
check (`:1328–1383`); a late failed outcome can overwrite a newer successful
outcome's cleared state.

The shutdown deadline is not a total bound. `learning_flush` passes a deadline
predicate only after `worker_flush` succeeds (`:3477–3488`), while
`hhLearnStore.compact` performs the complete preparation/read/replay/snapshot
construction before that callback reaches publication. The worker-side call
passes no cancellation at all. A large compaction can therefore continue past
the advertised graceful deadline, and two preparations can run concurrently.
The blocked-materializer shutdown test never reaches this path.

Finally, `last_error` is shared without ownership. Any successfully committed
learning ticket clears it (`:2952–2956`), and any successful maintenance clears
it (`:1367–1378`), even if the text belongs to another still-pending reset,
commit, or maintenance operation. Structured diagnostics can consequently
report pending work without its retained persistence error.

**Required:** serialize/tag maintenance ownership, carry deadline/cancellation
through preparation or decline it while retaining truthful due/pending state,
and update only the error owned by the completing operation. Add a bounded
slow-preparation shutdown test, concurrent flush/post-commit maintenance test,
and cross-operation diagnostic-retention test.

### R19-R4 — P2 — Process-group cleanup still does not cover exceptional or
actual timeout paths

The helper now creates a dedicated process group, which fixes ordinary group
ownership. However `test_hhLearnSession_process_controls` has no exception or
interruption cleanup around the sequence after `spawn` (`selftest.sml:15521–
15590`). An exception after the `old` helper starts but before its release and
`bounded_wait` still leaves that group running. On the deadline path,
`bounded_wait` does not handle the race where `waitpid_nh` returns `NONE` and
the subsequent group kill returns `ESRCH`; that exception skips the blocking
wait/reap (`:15536–15548`).

No landed case actually reaches the 600-second kill branch. `groups_reaped`
only checks helpers that all exited normally. Therefore the claimed terminal
helper timeout and exception cleanup remain untested.

**Required:** wrap all spawned-group ownership in guaranteed cleanup, tolerate
the exit/kill race while still reaping the leader, wait for the whole group to
disappear, and add a deliberately hanging helper with a short deadline that
exercises kill and reap. Also force an exception while a helper is live and
prove cleanup.

## Seven-finding closure matrix

1. **Coherent external reset refresh:** coherent replay receipt and ordinary
   refresh test fixed; **not fully closed** because R19-R1 permits a selected
   command to enqueue after reconciliation.
2. **Monotonic statuses/reset recovery:** **closed** for the reviewed paths;
   terminal cells no longer resurrect and retryable reset failure stays live.
3. **Atomic target fence/diagnostics race:** count publication is epoch checked
   and target publication precedes reset dequeue; **not fully closed** because
   TASK_18 submission is outside that ordering (R19-R1).
4. **TASK_18 coalescing/commit timing:** **closed**; no hidden 24-hour flush,
   and the current broad selftest passes the one-transaction interval case.
5. **Configured compaction/retry:** thresholds are wired and retry state exists;
   **not fully closed** because of R19-R2/R19-R3.
6. **All-running-service exit registry/bounded job ownership:** **closed** for
   running controls; the dual-service process test and bounded terminal
   counters are sound.
7. **Process-group kill/reap and lifecycle tests:** normal process groups are
   fixed, and restart/reset/relearn tests are useful; **not fully closed** due
   to R19-R4.

## Other contract checks

- Captured relearn, real restart persistence, shared reset/production refresh,
  base preservation, explicit learning while automatic is off, interrupted
  flush recovery, terminal multi-waiter statuses, and blocked-materializer
  shutdown all pass their current tests.
- `CacheDisabled` correctly bypasses source and assembled cache use. Automatic
  off correctly suppresses `hh_automatic_learn`; R19-R2 is the remaining
  read-only write path.
- No ATP producer, selector retuning, HolSmt change, `hh_info`, TASK_21 heap
  lifecycle hook, or TASK_23 public forwarding was introduced.

## Evidence validation

The reported logs exist and their hashes match `FIXES_19.md`:

```text
0ab47ea5baa489a7d542f61ab459f6233413004cd7f4272bfe1a8b320cf6d8db  focused (17 OK)
a75b6d59c5df1980718ed4949e8157baae051733b1f58c3f24c12edf04eea6b9  complete HolyHammer
9a9ac683627d684dc6d8f4a50b6b3c2d96bdffd851c3e47e41af6dcbe145ff27  broad build
```

The final broad run started after the last source/test mtimes, exited 0, reports
HolyHammer `selftest.log (302m) OK`, and ends `Hol built successfully`. Its
retained current-source `src/holyhammer/selftest.log` has 2,251 lines, 1,998
`OK` occurrences, includes all 17 TASK_19 assertions, and has SHA-256
`bf1323235d549e17bccd56e20bb93a22a9b7b742c429acd0a573c5fcb15b7e79`.
The four compiler diagnostics in the complete log are the expected negative
configuration-isolation fixtures whose owning checks pass.

I reran `tools/h4pedant/h4pedant src/holyhammer` and `git diff --check`; both
exit 0. A final process scan found no matching `learning-process`, TASK_19
selftest, or build helper.

Current reviewed source hashes:

```text
6b1d1a3042edddc7146b28a5a30180ec9efacc9c6dbdf547f87bedd0b1c44261  src/holyhammer/Holmakefile
5cffe4ce9b928d1a5df1b9e75bddb57ca6e963604184e26127cdf66d7494419b  src/holyhammer/hhLearnAssemble.sig
d52d37b37411083c2f2ba529a3d395a5ebeb80671c2492aa5a87cc4dd69672f5  src/holyhammer/hhLearnAssemble.sml
35fb663df1d8c0a34babf21a74acba131ed39513faa01790eb1f59183482a9fd  src/holyhammer/hhLearnSession.sig
6e5604ac1ffb1472a492051f2e06fcac315939739404e6c59ef7f93617ac0b3a  src/holyhammer/hhLearnSession.sml
41bca053f96a836f5c123b2409b7cafbd01e6c65d9591c21602ae8136b1eca0f  src/holyhammer/selftest.sml
29e693afb1931c09f56028febfd8a09fc09204e4eb0e7072ce1a56351b3b9038  src/holyhammer/learning-process.sml
```


# Latest independent Astra rereview after R19-R1–R4 fixes — 2026-09-14

**CHANGES REQUIRED. TASK_19 is not approved.**

I reread `AGENTS.md`, the complete Phase 4 plan, TASK/REVIEW/FIXES/HANDOFF
13, 16, 17, 18, and 19, `PROGRESS.md`, and the current public/session/store/
assembly contracts. I inspected every current changed hunk and the complete
untracked `learning-process.sml`. No implementation or `PROGRESS.md` file was
edited.

The R19-R1 immutable command epoch/order handoff and independent TASK18 epoch
check are sound on the reviewed paths. The local-reset and external-refresh
pre-enqueue barriers exercise the intended interleavings. R19-R2's write
election keeps production automatic-off startup and idle shutdown byte-read-
only. R19-R3 now has one tagged maintenance owner, checkpointed preparation,
deadline cancellation, retained retry state, and operation-specific error
ownership. Coalescing, configured commit timing, coherent refresh receipts,
base preservation, captured relearn, multi-service exit draining, and disabled
cache behavior also remain sound. Two actionable issues remain.

## Latest findings

### R19-F1 — P1 — A terminally cancelled reset is later committed invisibly
under the same command

`retain_failed_reset` stores `pending_reset` and `pending_target` for every
`NotDurable` outcome, including `Cancelled`, but removes `pending_command` for
that terminal result and sets the job to `Cancelled`
(`hhLearnSession.sml:3218–3239`). Every later `learning_flush` nevertheless
retries any retained reset without requiring a live command
(`:3599–3625`). If that detached retry succeeds, it commits the reset and
advances the service epoch while the only command handle remains permanently
`Cancelled` (`:3621–3637`).

A generated source-authoritative HOL executable reproduced the real path with
production Session/Store code. Its injected writer blocks the first real reset
lock attempt. A bounded `learning_shutdown` invokes the command's cancellation
callback and times out; releasing the lock attempt makes Store return
`Cancelled`. The job then becomes terminal `Cancelled` at epoch 0. A subsequent
production `learning_flush` retries the retained reset, returns
`LearningFlushed`, and advances the journal to epoch 1, while the same job is
still `Cancelled`:

```text
reached=true firstTimedOut=true terminal=true beforeEpoch=0
recovered=true afterEpoch=1 finalCancelled=true
```

The fixture was built with repository `bin/Holmake selftest.exe` and executed
through its generated HOL executable, not by piping SML into `bin/hol`; both
build and run exited 0. Evidence is under
`/tmp/task19-astra-final-probe/{selftest.sml,build3.log,run3.log}`. The run-log
SHA-256 is
`e303130f873769b9e96d56fde96dc990e58639f2ae57f9c5fd4afaf95544296f`.
Exit 0 means the defect observation completed, not that the contract passed.

This leaves the original monotonic-status finding incompletely closed. A job
may represent a still-live recoverable command and remain nonterminal, or it
may terminate as failed/cancelled; after the latter it cannot silently perform
the command's durable side effect. Recovery must have new truthful ownership
and status semantics. Add a deterministic cancelled-reset/recovery regression
with multiple waiters and exact pre/post journal epochs.

### R19-F2 — P2 — The process regression does not exercise TERM-to-KILL
escalation or the outer exceptional-cleanup path

`cleanup_owned` implements TERM followed by conditional KILL and mandatory
leader reap (`selftest.sml:15746–15765`), but both helper hang actions merely
wait for a file and install no TERM resistance
(`learning-process.sml:103–105`). The assertion accepts any
`W_SIGNALED _` (`selftest.sml:15820–15827`), so it neither requires SIGKILL nor
records that the escalation branch ran.

The injected exception is caught inside `body` and directly calls
`cleanup_owned` (`selftest.sml:15829–15838`). Consequently it does not exercise
the actual `Exn.capture body (); cleanup_all (); Exn.release result` ownership
path at `:15847–15860`. A failure in that outer cleanup is also swallowed, and
the exceptional path cannot proceed to a post-cleanup group assertion.

Keep the current normal timeout/reap coverage, but add a TERM-resistant group
(or descendant) and assert the actual TERM-to-KILL escalation. Force an
exception to escape the owned body, perform unconditional cleanup, then resume
in an outer test layer and prove the leader and complete group are gone. This
is the remaining required R19-R4 exceptional/real-escalation coverage.

## Earlier-finding and acceptance disposition

- Original findings 1, 3, 4, 5, and 6 are closed by coherent refresh,
  epoch-checked atomic submission, restored TASK18 coalescing, configured
  maintenance, and the running-service registry/bounded terminal counters.
- Original finding 2 remains open specifically through R19-F1; ordinary
  retryable reset failure stays live and successful relearn remains captured,
  but cancellation can detach and later execute the command.
- Original finding 7/R19-R4 is substantially improved for process groups,
  ordinary timeout, leader reaping, and no current leak, but is not fully
  closed because of R19-F2.
- Acceptance 1 is incomplete because a terminal command handle can disagree
  with eventual committed command completion.
- Acceptance 2's restart, shared old-writer epoch rejection, external refresh,
  and captured-context relearn subprocess cases pass.
- Acceptance 3's automatic-off, explicit learn, retryable failed reset,
  interrupted learning flush, and bounded maintenance/shutdown cases pass, but
  cancelled-reset status/recovery remains untruthful.

## Validation and source freshness

The reported final logs exist and their hashes match `FIXES_19.md` and
`HANDOFF_19.md`:

```text
e419a8f0b64b4949856a3bae84a7f366d9b4194bdc4bc58c220777dbafeed7b1  focused
4bab4625ffa54fc10cd9bd51bd766aff22a157b2ca12ec6d6b1edc573c740112  full
f91a06cc881b4e8cdb51d3bcf7a707a88c69fc59c86b87299654c112618f777c  broad
3ab4152b4767fb37349f6e186eeed04a7124e2708fc354dde24f8e5ca9c0184b  retained selftest.log
```

The focused log has 21 `OK` occurrences, the full and retained broad-run logs
have 2,002 each, and none contains `FAILED`. The broad log reports
`selftest.log (304m) OK`, exits successfully as recorded, and ends
`Hol built successfully.` All implementation/test source mtimes precede the
focused run; all also precede the full and broad runs. Current `.hol` objects
and generated executable loaders postdate their corresponding sources. The
four expected negative configuration compiler diagnostics remain owned by
passing assertions.

I reran `tools/h4pedant/h4pedant src/holyhammer` and `git diff --check`; both
exit 0 with empty output. A final scan found no learning-process, TASK19
fixture, HolyHammer selftest, Holmake, or build process. My failed diagnostic
fixture's temporary state was removed; only its bounded evidence files remain
under `/tmp`.

Current reviewed source hashes:

```text
6b1d1a3042edddc7146b28a5a30180ec9efacc9c6dbdf547f87bedd0b1c44261  src/holyhammer/Holmakefile
5cffe4ce9b928d1a5df1b9e75bddb57ca6e963604184e26127cdf66d7494419b  src/holyhammer/hhLearnAssemble.sig
d52d37b37411083c2f2ba529a3d395a5ebeb80671c2492aa5a87cc4dd69672f5  src/holyhammer/hhLearnAssemble.sml
bce40fdeeaf90b7446f852a2a8328ed5ea7e6f9df67caf65e3c2f3d3d10d5615  src/holyhammer/hhLearnSession.sig
17847243d9850c84b6c5781f12ae9d040ca6dc7630ea28149b1aec3ba18b5990  src/holyhammer/hhLearnSession.sml
9338d11112d3b1492dda83ca1822a916936c42e698c5ab75be75ae77c7f6065a  src/holyhammer/hhLearnStore.sig
a561fd51555621760f698936dd6ec137f6686fe87e6d8ab570c614a456424e8b  src/holyhammer/hhLearnStore.sml
f5b91e3b656e58869dd67758f1ff3f7e0a09e6aa135b60a44137c9acdd87d125  src/holyhammer/selftest.sml
8c033b0cce6fe5c988759a49d185700bf36c745174cd9211cce4ad6b4c75158b  src/holyhammer/learning-process.sml
```

# Final independent review of F1/F2 fixes — 2026-09-15

**CHANGES REQUIRED. Source and task acceptance are not approved.**

This review inspected every current changed hunk against HEAD, the complete
new `learning-process.sml` and executable `extended-selftest`, the relevant
Store/Assemble/Session implementations and signatures, `holyHammer` forwarding
conventions, root `AGENTS.md`, TASK19 and the predecessor TASK/HANDOFF 13, 16,
17, and 18 contracts, the requested plan sections, the complete earlier
REVIEW19, and current FIXES19/HANDOFF19. Main source/test/build files were not
edited. No agent was spawned, no commit was made, and PROGRESS was not edited.

Locations below use `S = src/holyhammer/hhLearnSession.sml`,
`D = src/holyhammer/hhLearnStore.sml`, and
`P = src/holyhammer/learning-process.sml`.

## New actionable findings

### R19-V1 — P1 — Retired reset outcomes overwrite a newer reset's barrier

External reconciliation cancels `current`, adopts the committed epoch, and
clears the fence while keeping the old continuation selected (`S:3332–3362`).
A new local reset can then be accepted and install its next-epoch worker fence
(`S:3257–3272`). The cancelled old reset's eventual terminal outcome calls
`resolve_terminal_reset_status`, which unconditionally restores the worker to
the acknowledged control epoch, clears the pending reset/target/command, and
removes the reset fence (`S:3433–3448`). It never checks whether this command
still owns that barrier. Thus an already terminal old handle can undo the
fence and ownership of a newly accepted command. The new reset may commit, but
its relearn scan then fails TASK18's epoch check because the worker fence was
rolled back by the stale callback.

The same missing owner validation occurs in initial/retry durable completion
(`S:3201–3221`), retained retryable outcomes (`S:3224–3238`), retry outcome
updates, and terminal refresh-error publication (`S:3459–3465`). A delayed
durable outcome can roll the control epoch back after a newer external reset;
a delayed retryable outcome can reconstruct pending ownership for a terminally
cancelled command. The live-owner guard at retry election is insufficient:
ownership can change while Store runs.

**Required:** assign an immutable reset operation owner (job serial plus target
epoch) when accepting the barrier. Under the learning gate, validate that owner
before every durable, terminal, retryable, exception, refresh-error, and retry
handoff effect. Retirement/reconciliation/new reset must invalidate older
callbacks. Preserve truthful already-durable receipts without restoring an
obsolete epoch or clearing a newer command's fence. Add bounded barriers for
initial and retained outcomes crossed by external reset/reload and a newer
local reset, including cancelled, retryable, and durable cases.

A private source-authoritative HOL selftest uses a blocked real `try_lock`, a
real external Store-reset subprocess, production reload, and a new local
relearn accepted before releasing the old callback. Both generated executions
reach `external_reset=true` and `before_release old=Cancelled new=Queued`.
The first ordinary-heap attempt was deliberately retired with exit143 because
the terminal path refreshes its entire rich heap inventory. Its reason is
retained. The fresh `hol.state0` execution completes with exit0 and demonstrates
the defect:

```text
external_reset=true
before_release old=Cancelled new=Queued
reached=true external=true old=Cancelled
new=Failed:...work epoch differs from the worker fence...
epoch=2 diag_epoch=2
flush=complete
```

The new command's reset committed at epoch2 but its captured scan failed after
the old callback removed its worker fence. Evidence:
`/tmp/task19-final-review-race/{Holmakefile,selftest.sml,run-state0.log}`.
Run-log SHA-256:
`76e759c50fb8fbb925753d56011fa9b468490e7034db8834bd29b092c3370bda`.
The retired ordinary-heap attempt is not a completed passing probe. Both owned
groups (31920 and33974) and all their known wrapper/HOL members are gone.

### R19-V2 — P1 — Maintenance ignores cancellation after lock acquisition and
still has callback blind preparation/validation work

Session passes the deadline/owner predicate to `publish_maintenance`
(`S:1491–1496`). Store checks it while acquiring locks, but never polls it
after successful acquisition in `one_maintenance_attempt` (`D:1486–1602`).
Consequently cancellation requested during `try_lock` is ignored throughout
read/replay/validation, temporary creation/write/sync, rename, and directory
sync. This can perform a new replacement after a shutdown deadline already
requested cancellation before any irreversible work.

A fresh generated Holmake selftest using the actual Store APIs confirms this:
its injected `try_lock` performs the ordinary successful advisory lock and then
sets cancellation true. Production maintenance still commits:

```text
cancelled_before_validation=true durable=true before=1 after=2
maintenance cancellation defect observation completed ... OK
```

Build and final run exit0. Exit0 means the defect was observed. Evidence:
`/tmp/task19-final-review-maintenance/{Holmakefile,selftest.sml,run-final.log}`.
Run-log SHA-256:
`4a5f336d9ea70cd35b962d1f3745cf312fd65468f274809d7e7aaf667b499e78`.
Earlier private attempts had a reserved infix identifier and reused state;
their failures are retained and are not acceptance evidence.

Preparation also finishes with `bytes_digest = sha1 bytes` (`D:1395`), whose
wrapper supplies a no-op checkpoint (`D:29`), followed by no final poll before
return. Its read path reverses all chunks without checking and opens the
stream before its first checkpoint (`D:1313–1322`); FIFO open/input can block
despite a deadline. Under-lock validation uses callback blind
`hhPosixFS.read_text`, `replay_bytes`, `same_source` hashing, prefix comparison,
and tail extraction (`D:1423–1432,1510–1511,1560–1581`). The small slow-
preparation test does not exercise these publication paths.

**Required:** thread the cancellation/checkpoint through all reversible
maintenance preparation, source hashing, bounded reading, replay, validation,
and temporary-output work. Poll immediately after lock acquisition and at the
last reversible boundary. Use the established nonblocking/cancellable Store
read machinery where applicable. Retain the exact pending token and source
bytes on cancellation. Once irreversible publication starts, retain the Task13
truthful uncertain-publication/retry protocol. Land the after-lock regression
and cancellation inside large source hash/replay/validation, with bounded
shutdown and exact unchanged state where cancellation precedes publication.

### R19-V3 — P1 — Journal advancement makes retained maintenance unrecoverable

For `SOME pending`, Session directly republishes the old token without
repreparing (`S:1468–1470`). `MaintenanceNotDurable SourceAdvanced` stores that
same token and keeps maintenance retry true (`S:1508–1510`). Every subsequent
flush/shutdown repeats this exact source comparison. Unlike Task13's bounded
convenience path, Session never builds a replacement from the advanced prefix.

An ordinary later append is enough to advance the source. A local durable reset
also leaves maintenance pending/retry/owner state intact (`S:3207–3221`), so
an old-epoch compaction token becomes permanently advanced after reset.
`learning_flush` then reports `LearningPending` forever, preventing successful
shutdown even though the fault that originally retained maintenance is fixed.

**Required:** handle SourceAdvanced with bounded checkpoint-aware
repreparation against the coherent current history, retaining recovery ownership
until a usable replacement or truthful terminal disposition exists. Reset must
invalidate old-epoch in-progress/pending maintenance and preserve only work
appropriate to the new epoch; stale outcomes must not restore it. Add failed
maintenance followed by a later append, and failed/in-flight maintenance
followed by reset, then prove exact history/base preservation and successful
bounded recovery without publishing an old-epoch snapshot.

### R19-V4 — P2 — The exact user-theory restart acceptance test is missing

Every real helper learning request contains `bindings=[]` and an anonymous
Boolean reflexivity capture (`P:69–79`). The learn action calls only
`hh_learn_captured` (`P:200–210`). Relearn creates a scratch theory and constant
after that same anonymous capture (`P:223–249`); it saves/exports no user-theory
theorem. Inspect/restart asserts anonymous observation counts, not a user
theory's revision-qualified fact or named human proof. Existing Store/Base
subprocesses do not provide the missing production Session contract.

TASK19 acceptance2 explicitly requires learned user-theory evidence surviving
restart. Anonymous bool evidence proves useful journal restart behavior but
does not establish named user-theory extraction, durable fact/proof records,
or compatible recovery through production `hh_learn`.

**Required:** add a sealed kernel-checked user-theory fixture containing a named
human dependency proof. Exclude generated base rows for that user fixture,
learn it through actual `hh_learn`, restart/reimport in a fresh process, and
assert the exact named fact/source-proof identities, revisions, evidence/counts,
and compatible read-only recovered model. Keep the current anonymous,
shared-reset, and originally captured relearn subprocess cases.

### R19-V5 — P2 — Retained reset ownership is missing from job diagnostics

The diagnostics snapshot includes queue/current/active only (`S:3882–3890`).
After a retryable reset failure stores `pending_command`, the loop releases
`current`; the job remains Running behind the fence but is absent from
`running_jobs`. During a retained retry-to-scan handoff it is likewise omitted.
A brief current-to-active overlap can count the identical handle twice.

**Required:** include the retained pending owner and deduplicate handles by
serial in one coherent diagnostic snapshot. Add assertions for one live failed
reset, its durable-to-scan handoff, and terminal retirement, comparing both
waiters' status with exact queued/running/terminal counts.

### R19-V6 — P2 — Delayed maintenance receipts can roll committed generation back

Maintenance success unconditionally assigns `committed_generation := sequence`
(`S:1501–1506`), unlike the monotonic ordinary commit-receipt updates
(`S:2249–2253,2268–2271`). Publication releases the Store lock before this
Session update. A reset can therefore commit and record generation N+1 after
maintenance has published N but before its delayed Session receipt resumes;
the late maintenance receipt replaces N+1 with N. Maintenance's phase-generation
tag does not validate/reset the worker generation assignment.

**Required:** record durable receipts under coherent store/epoch/operation
ownership and monotonically retain the newest acknowledged generation. Add a
bounded receipt barrier crossed by reset/later commit and require diagnostics
never regress or mix a newer epoch with an older operation's receipt.

## Earlier-finding dispositions

1. Original coherent refresh/two-replay defect: coherent receipts are fixed;
   complete external-reset handling remains open through V1.
2. Original status resurrection/F1: the specific initial/retained terminal
   cancellation now detaches write ownership before read-only refresh, and
   both waiters remain terminal even if refresh fails. The four focused
   assertions pass. General stale reset outcome ownership remains open in V1.
3. Original enqueue-target/count race and R19-R1: target establishment,
   immutable non-reset command epoch, atomic TASK18 handoff, and count
   publication checks are fixed. Stale reset outcomes still break that fence
   through V1.
4. Original coalescing/commit interval: source closed; compatible commands no
   longer force serial 24-hour flushes. Automatic and explicit controls share
   the configured TASK18 worker path.
5. Original ignored maintenance options/R19-R2/R19-R3: strict-AND thresholds,
   explicit write election, single maintenance phase owner, and separately
   tagged errors are present. Automatic-off idle startup/shutdown has a
   production-path byte-preservation fixture. R19-R3 remains open through V2,
   V3, and V6; complete bounded maintenance/recovery is not proven.
6. Original service registry/unbounded terminal history: source closed;
   running services are registered separately from the foreground hook target,
   and terminal history is cumulative counters. Exact pending diagnostics need
   V5.
7. Original helper orphaning/R19-R4/F2: source and focused evidence closed for
   the requested normal timeout, real TERM-resistant owned leader, observable
   SIGKILL, mandatory reap, and outer escaping exception. The same
   `ownership_finalizer` encloses both bodies; cleanup errors are asserted
   absent. The focused log reports all ten predicates true. The runner retains
   and revalidates Linux process start ticks, freezes the final descendant
   scan, and preserves resistant orphan ownership through KILL. Its adversarial
   cleanup and identity-mismatch probes both exit0. No unresolved F2 defect was
   found; full frozen-source extended execution is still required.

## Acceptance and gate audit

- Acceptance1 is incomplete through V1, V5, and V6. Ordinary Queued/Running/
  memory-materialized/committed transitions and terminal multi-waiter semantics
  have meaningful fixtures, but not all reset/receipt ownership paths are sound.
- Acceptance2 has real anonymous restart, shared old-writer rejection,
  external refresh, and originally captured relearn fixtures. Exact named
  user-theory restart evidence is missing (V4).
- Acceptance3 has automatic-off/explicit learn, interrupted-flush recovery,
  initial/retained cancelled reset, failed terminal refresh, retryable live
  reset, and blocked shutdown fixtures. Bounded maintenance cancellation and
  recoverable advanced maintenance are defective (V2/V3).
- Every original named test function retains a reference beyond its definition
  in the combined routine/extended source. An independent whole-source audit
  found 100 predecessor `test_*` function names, including nested helpers, and
  zero missing references. Each changed call was checked against the partition
  routing. Existing assertion predicates were preserved apart from shared-base
  generation reuse: the shared base is genuinely generated once, its completion
  checked before reuse, and the standalone Base fixture tests remain. The target
  thmdata fixture now owns its nonempty theory. Completion counters are useful
  evidence, but all three partition executions must reach them and exit0.
- At the final review observation (2026-09-15 19:35:54 UTC), broad had genuinely
  completed: `broad.exit=0`, `elapsed=522.92 exit=0`, directory selftest495s OK,
  final line `Hol built successfully`. Broad-log SHA-256:
  `74f3299efc383a9be6867cdf5529c2803c752cb2b48bca1cae01e80bdd465b33`.
  Extended had started its phase4 partition, printing the grammar guard OK;
  extended/pipeline terminal certificates were absent, so those gates remain
  pending, not failed. The earlier live owner/build/HOL observation was real.
  Extended is deliberately
  sequential after broad to avoid sigobj refresh races. No gate was restarted,
  waived, or consumed by this reviewer. The inaccessible cross-agent tool
  handle is observation scope, not a terminal gate failure. Root owns OS/log
  monitoring and any orderly retirement before further source edits.
- Root then deliberately retired the extended runner after independently
  validating these six source findings, preserving Linux start-tick identity
  evidence in `/tmp/task19-final-fixes/review-retirement.json`. Actual
  `extended.exit=143` and `gate-pipeline.exit=143` are deliberate review
  retirement outcomes, not an unexplained gate failure or a pass. Owner26033,
  runner33549, and known children33593/33596 are gone. Broad exit0 remains valid
  evidence for the reviewed snapshot; further fixes require fresh complete
  gates. Source hashes remain unchanged at reviewer completion.
- The frozen snapshot needs fresh affected harnesses, broad success, and all
  three extended completion assertions/pipeline exit0 after fixes. Identify or
  run applicable pinned-prover smoke evidence under plan12.3. Linux adapter
  evidence is available; macOS remains unverified and must be reported so.
  TASK19 introduces no new kernel API, so its dual-kernel trigger does not
  independently apply. Later readiness/evaluation, heap TASK20/21, and public
  TASK23 integration are outside this task's acceptance.
- No ATP producer, selector tuning, HolSmt, inference/serialization change,
  Phase7 info UX, heap lifecycle, or public forwarding was introduced. HEAD
  has origin/develop as an ancestor; the existing authorized checkout branch
  was preserved. Landing remains root-owned: main implementation commit first,
  then a separate agent-files completion/log update after all requirements pass.

## Independent checks and source freshness

`git diff --check`, `tools/h4pedant/h4pedant src/holyhammer`, and
`bash -n src/holyhammer/extended-selftest` all exit0. The script is executable
(mode755). All eleven source hashes independently match the frozen manifest.
All eight passing-log hashes match when checking from the evidence directory;
the five focused/probe exit certificates are0. The inflight log has four actual
passing assertions; handoff has one; process cleanup has its single assertion
plus all ten printed predicates. These are supplemental evidence, not a
substitute for the pending final whole-directory gates. Earlier pre-F1/F2
full/broad success cannot validate the current source snapshot.

Reviewed SHA-256 values:

```text
6b1d1a3042edddc7146b28a5a30180ec9efacc9c6dbdf547f87bedd0b1c44261  src/holyhammer/Holmakefile
c76d1afe45d2c6bb1491ee2576ef7baefa65a733a34f2a73a32bf9be1e0141c6  src/holyhammer/README
5cffe4ce9b928d1a5df1b9e75bddb57ca6e963604184e26127cdf66d7494419b  src/holyhammer/hhLearnAssemble.sig
d52d37b37411083c2f2ba529a3d395a5ebeb80671c2492aa5a87cc4dd69672f5  src/holyhammer/hhLearnAssemble.sml
408cfeb1028b77e6d74e7c2c855f35d317ba7c852ea9c6c475f53c2cdb2372f1  src/holyhammer/hhLearnSession.sig
af12c46ec1b87d51d405c6ab15727a89e75daf6c5b03c7e25be87ab45cde92ed  src/holyhammer/hhLearnSession.sml
9338d11112d3b1492dda83ca1822a916936c42e698c5ab75be75ae77c7f6065a  src/holyhammer/hhLearnStore.sig
a561fd51555621760f698936dd6ec137f6686fe87e6d8ab570c614a456424e8b  src/holyhammer/hhLearnStore.sml
27538ac7b516ac89db943b625ed036575b77b09671a0b9918a9b94da4390fd89  src/holyhammer/selftest.sml
e91f20bbb0079bce55b162b65851aac610d462f6351b43f8d885506dc792a58a  src/holyhammer/learning-process.sml
d035e116f438a65df3de505102b125bb9de579317d2a8d7e282687e926ff1677  src/holyhammer/extended-selftest
```

# Independent review after V1–V6 implementation — 2026-09-15 20:20 UTC

**CHANGES REQUIRED. Neither source nor TASK19 acceptance is approved.**

This separate review followed the completed implementation turn. It inspected
every changed hunk against HEAD and all fourteen changed/new source, signature,
build and script files, including the complete learning-process and extended
runner. It checked callers, root AGENTS, TASK19, the requested plan sections,
TASK13/16/17/18 contracts, current HANDOFF/FIXES19 and the complete prior review.
No main source/test/build file was changed; no subagent, commit or PROGRESS edit
was made. References S, D and P retain their meanings from the preceding review.

## Actionable findings

### R19-W1 — P1 — Recovery parent synchronization follows state replacement

D1635–1642 renames each recovery artifact and synchronizes its child directory,
then renames the primary state, and only afterward synchronizes the state root.
The root contains the learning-recovery directory entry. If that directory was
newly created, a crash can lose its entry while losing the original state too.
An injected root-sync failure already changes the original state before
returning PersistenceIO, contrary to TASK13's explicit recovery contract.

This is an existing acceptance regression, not a new desired policy:
HANDOFF13's recovery paragraph requires root sync before original-state
truncate/rename. selftest3348–3351 injects RecoveryParentFailure at that root;
3380–3383 requires original bytes unchanged for that case.

The independent bounded Store probe confirms it on current source:
`parent-failure durable=false changed=true retained=true cancelled=false
replaced_before_root=true`. The original source was a real committed reset
journal plus an incomplete TX tail; the first root synchronization failed.

Synchronize all published recovery artifacts and their parent/root before
primary replacement. Failure must preserve original state and the exact token;
already published recovery files must remain safe. Preserve the subsequent
post-state-rename root synchronization and uncertain-publication retry contract.
Run the original RecoveryParentFailure case and schema-1 migration ordering.

### R19-W2 — P1 — Cancellation during recovery publication still replaces state

D1630's last poll precedes all recovery rename/directory-sync operations. Those
operations can block. D1640 then replaces the primary state without polling
again. Publishing additional recovery artifacts is safe while the original
state remains intact; the primary replacement is still reversible at this
point. Thus the advertised last reversible boundary is too early.

The second independent Store scenario requests cancellation from the actual
recovery-directory synchronization operation. It observes:
`recovery-cancel durable=true changed=true retained=false cancelled=true
replaced_before_root=true`. Cancellation is already true before primary rename,
yet replacement advances the snapshot and acknowledges durability.

After recovery child/root synchronization, poll cancellation and operation
ownership immediately before primary rename. Return exact Cancelled/pending
with original bytes unchanged when that boundary stops. Once primary rename
starts, finish its truthful synchronized acknowledgment protocol. Add a real
operation barrier covering cancellation/reset while recovery sync is blocked.

### R19-W3 — P1 — Reset settlement and terminal job installation are separate

S3297–3304 clears a durable reset's owner/fence and pending slots under the
learning gate. S3624 installs a non-relearn Completed status after that gate
has been released. A successor reset can acquire the gate in between, see the
old command still current/Running, and cancel it in S3352–3372. The old reset
is already durably acknowledged but becomes permanently Cancelled, because the
monotonic status helper correctly refuses the later Completed overwrite.

Similarly, S3563–3571 detaches terminal reset settlement and clears counts and
the fence under the gate; S3575–3577 installs Failed/Cancelled after unlock.
A successor can retire the still-Running current command first, turning the
determined Failed result into Cancelled. Diagnostics can also see the settled
barrier with the old terminal result/totals not yet installed. The comment at
S3573 claiming retirement together is contradicted by these two critical
sections. This finding is a source-proven admissible scheduling interleaving;
the current outcome barriers stop before settlement and do not cover this gap.

Install owner settlement, terminal status, slot retirement, counters and
notifications in one learning-gate-held action using the existing locked job
helper. Non-relearn durability must become Completed before releasing its
barrier. Relearn remains Running until its guarded scan handoff/commit; obsolete
already-terminal handles stay monotonic. Add deterministic successor-reset and
diagnostic tests at both durable and terminal settlement boundaries, for initial
and retained execution. Keep read-only refresh outside the gate and revision
guarded, with its resource owner retained until it returns.

### R19-W4 — P1 — Successor reset drops the retained scan's only job slot

S3352–3356 collects queue/current jobs only, then S3362 unconditionally clears
pending_command. A retained relearn can have current=NONE and its sole live
job slot in pending_command after successful retry releases the reset barrier.
Hold that retry at inject_learning_submit_action, as the existing retained
handoff regression does. A successor hh_unlearn is now permitted and clears
that slot without installing Cancelled on the old handle.

Its waiters remain blocked on Running while diagnostics reports neither that
live job nor a terminal counter. Cancellation occurs only when the old blocked
callback eventually returns. Its retry resource root correctly remains alive,
but that resource root is not a replacement for truthful logical job ownership.
The existing handoff test checks two flushes, not this successor-reset case.

Collect and serial-deduplicate every live logical slot (queue/current/
pending_command/active) before changing them. Retire old-epoch handles atomically
with reset establishment. Reuse one gate-held live-job helper in retirement,
reconciliation, diagnostics and commit-error ownership to prevent copied-list
omissions. Preserve tagged thread/resource roots until callbacks finish; stale
callbacks must not erase successor slots. Add two-waiter/exact-counter coverage
with an accepted successor reset while the retained scan barrier stays closed.

### R19-W5 — P2 — Routine cancellation test expects an obsolete flush result

selftest15543–15544 calls learning_flush with deadline=Time.now(), but
15579–15582 requires LearningPending. The new retry_pending_reset launches a
background resource owner and waits with that already expired deadline; its
timeout maps to exact LearningTimedOut. Even a retry finishing before the wait
cannot produce the required result: learning_flush's final deadline check
returns LearningTimedOut. This assertion is in both ordinary and task19 flows.
The current focused probe runs review-regressions and named restart helpers;
it does not execute this routine regression.

Update only the exact typed expectation to LearningTimedOut. Preserve the
existing two-waiter Cancelled results, permanent terminal handle, no hidden
retry, unchanged original epoch/state, fresh owner and successful later
flush/shutdown checks. Run the actual routine harness before the broad gate.

### R19-W6 — P2 — Review harness cleanup raises after all children pass

selftest16096–16107 defines recursive remove with an unparenthesized if/let
expression followed by `handle OS.SysErr _ => ()`. The handler binds only to
the else branch. OS.FileSys.isDir on an absent path raises from the condition
and escapes. The base directory is intentionally absent in this named fixture,
so final parent cleanup fails after every child acceptance assertion passes.
An exception during recursive traversal also bypasses directory-stream close.

The actual focused-probe6 aggregate is exit1, after its review-regressions,
production user-learn and fresh user-readonly outer assertions all pass. Its
ENOENT finalizer exception is a real landed test defect, not a passing run.
A second independently copied exact-definition private selftest confirms
`nonexistent_cleanup_escaped=true`, actual exit0 as a defect observation.

Parenthesize the complete recursive expression before handling expected
ENOENT; retain other I/O errors truthfully. Close the directory stream even
when recursive traversal fails. Keep every child assertion, owned group
finalizer/reap and original exception behavior. Run the complete landed wrapper
including parent finalization, and require aggregate exit0. Audit other added
cleanup expressions for the same binding; none additional was found here.

## Prior-finding closure matrix

| Finding | Current source disposition |
|---|---|
| Original 1: coherent external reset/two replays | Coherent receipt and guarded reconciliation closed; W3/W4 affect atomic retirement. |
| Original 2/F1: terminal status resurrection | Monotonic cells and terminal no-retry closed; W3 affects which truthful terminal result wins. |
| Original 3/R1: enqueue/immutable epoch/count fence | Immutable epoch and atomic worker handoff closed; W3/W4 remain settlement/retirement gaps. |
| Original 4: hidden 24-hour flush/coalescing | Source closed; queue submits to the independent TASK18 commit interval. |
| Original 5/R2: ignored options/read-only writes | CacheDisabled, strict-AND thresholds and explicit write election source closed. |
| Original 6: singleton exit/history retention | All-running-service registry and cumulative terminal totals source closed. |
| Original 7/R4/F2: orphan/exception/TERM resistance | Source closed; prior actual direct-leader SIGKILL and runner identity probes remain supplemental evidence. |
| R3/V2: maintenance deadline/ownership/callbacks | Service-owned tagged thread, complete checked reversible traversal and deadline joins closed; W1/W2 publication boundary remains. |
| V1: stale reset outcomes | Immutable serial/target owner and persistent revision guard all outcome effects; W3/W4 prevent full closure. |
| V3: SourceAdvanced/old-epoch maintenance trap | Bounded reprepare, exact most recent usable token and reset/reconciliation invalidation source closed. |
| V4: named user-theory restart | Real named production learn and fresh readonly identities/provenance/full vectors pass; parent cleanup still fails W6. |
| V5: retained/deduplicated diagnostics | Included pending slot and serial dedup closed for ordinary handoff; W3/W4 prevent full closure. |
| V6: receipt rollback/incoherent cutoff | Monotonic same-store receipts, owner/epoch gates and final jointly locked flush cutoff source closed. |

Retry election revalidates serial/target/live command before fork. At most one
retry and one maintenance resource thread are registered. Deadline callers do
not wait for blocking file-lock/fsync/read-only refresh completion or close its
resources unsafely. Old maintenance callbacks cannot reinstall invalidated
tokens or clear successor errors/receipts. Recovery allocation has unique
counter/suffix targets; read/staged descriptors set CLOEXEC. Maintenance adopts
identity from independently replayed current state before rejecting a foreign
pending-source identity. These portions have no additional finding.

The user restart fixture meets the literal named user-theory requirement:
its exported revision owns qualified premise/dependent fact IDs, and SYM's
kernel dependency is retained as HumanProof. The bootstrap chooses a genuine
sealed Context before nonlogical library imports, without redeclaring dropped
names or manipulating allocation clocks. P681–708 serializes every document,
reference, candidate and observation vector and compares it exactly in a fresh
process; this is a full vector comparison. Its bool-variable equalities are
pure logic, so their premise contribution is correctly projected away. A
user-owned uninterpreted constant would strengthen non-pure training coverage
but is not required for this task's literal persistence acceptance. Existing
non-pure model tests and anonymous/shared-reset/captured-context relearn tests
are retained and still required in the final full gates.

The split harness preserves callable references for every predecessor test
definition (independent HEAD comparison: 100 definitions, no missing reference).
Changed fixture assertions retain their contracts; shared base generation has
an asserted complete result before reuse. The three partition completion counts
make full execution reviewable. No ATP producer, selector tuning, heap-lifecycle
implementation or TASK23 public forwarding was added. Branch/predecessors are
preserved under the existing checkout override.

## Independent evidence and cleanup

Private source-authoritative harness:
`/tmp/task19-second-review-recovery/{Holmakefile,selftest.sml,run-proof.log}`.
Holmake selftest.exe exits0; actual hol.state0 selftest exits0 with both defect
observations above. Its .uo loader references the current production Store SML.
Source hash: 83a7a4481452396f76036f8060e0432f4399fc4353c4e02ea61d651e98e4be4c.
Log hash: f36c20a092b6560db3d18ffbee09103647cd9765ca29d81ae6ee11e3c4454d3f.
The owned leader/group49558 ended naturally and was reaped; independently
checked absent leader and group ESRCH. The run had a 45-second outer deadline
with owned TERM/KILL/reap cleanup, which was not needed.

Two setup attempts are retained transparently as actual exit1, not passing
evidence: run.log reused the seeded registry writer's ordinary operations;
run-final.log used an incorrect initial epoch and could not prepare. The final
probe installs injected operations on the first registered writer, seeds at
epoch0, then arms the failpoint. Earlier groups48750 and49298 were naturally
reaped and independently checked absent/ESRCH. All three tool sessions completed.
No overlapping global build or sigobj mutation was performed.

Independent git diff --check, bash -n extended-selftest and current HolyHammer
h4pedant all exit0. Every one of the fourteen hashes below independently matches
the frozen manifest; manifest SHA256 is
b7d3f0d4601ffa4d6e7c2bb3b323f367dffa7b6d09b015298f14f27993baf557.

## Acceptance and live-gate disposition

Acceptance 1 is not approved because of W3/W4. Acceptance 2 has passing current
named fresh-process evidence,
but full shared-reset/relearn gates and aggregate parent cleanup remain
unapproved. Acceptance 3 has substantially improved source coverage and
passing bounded review regressions, but W1/W2/W5/W6 and full gate evidence remain.

At the final evidence boundary, focused-probe6.log records all six reset
outcome races, bounded retained retry, exact handoff diagnostics, large-source
cancellation, SourceAdvanced recovery and delayed receipts passing. All three
actual child outer assertions pass: review-regressions, production user-learn,
and fresh user-readonly exact IDs/provenance/full model/state-byte comparison.
Final focused log SHA256 is
5d77f972f3f3c8a6858e79ebdc116f01434af4b551184f387ad1690ee6530414.
The aggregate focused-probe6.exit is actual1 because parent cleanup raises
ENOENT (W6); it is not passing aggregate evidence. All owners45620/45664 and
named helpers46074/49566 are absent. Sources remain frozen and unchanged.

Root deliberately retired the waiting gate owner46896/start197765459 after W1
was confirmed. gate-pipeline.exit is actual143, owner absent, with reason and
identity in root-vreview-gate-retirement.json. No broad/smoke/extended phase on
this snapshot started. The earlier broad exit0 validates an obsolete source
snapshot only. All required gates must run freshly after the valid fixes and
another independent review: affected routine selftest; mandatory explicit
upto-parallel broad; pinned portfolio smoke; all phase4/task18/task19 extended
partitions with counted completions; final style/diff/hash certificates.
Installed pinned version/hash certificates alone do not prove smoke. macOS
adapter coverage remains explicitly unverified under plan12.3/TASK30; no new
kernel API requires a new standard/experimental shared-signature change.

Additional cleanup proof: /tmp/task19-second-review-cleanup uses the exact
landed remove definition copied into its own selftest.sml, Holmake exit0 and
actual hol.state0 run.exit0. Source SHA256 is
c2ae7687738a521d7031139a72ad8f3460041507519f224894e8a5164c524c57;
log SHA256 is
bb8def6bad9dc1b31a4422c6edf631719b3b7c7766daa42b69131b4753709c41.
Its owned leader/group50836 ended naturally,
was reaped and independently checked absent/ESRCH; a 15-second owned deadline
was not needed. These are defect observations, not product acceptance passes.

Reviewed SHA-256 values follow (paths relative to src/holyhammer):

```text
b69a677a778f0af8e47058e418493b2eb7f6c39b570c39c070d509e2bbeb6191  Holmakefile
c76d1afe45d2c6bb1491ee2576ef7baefa65a733a34f2a73a32bf9be1e0141c6  README
6a402a4c7896607a4ae855275fc1857d21919364ae0848165b7993765f449bca  hhLearnSession.sml
e49791519bb2acbc06bbdb7f05c796de42d46cb7f031d645264c1c12b3c7f4c8  hhLearnSession.sig
1ca4e8f89886ec0c53ff757623e89e8cdd11b2ee7b99a6e6541b12cb1e3f01de  hhLearnStore.sml
68217edcbb5f96a8d313ae1cdfb31dffe1c1bf0080614f176162b03d1cd41282  hhLearnStore.sig
d52d37b37411083c2f2ba529a3d395a5ebeb80671c2492aa5a87cc4dd69672f5  hhLearnAssemble.sml
5cffe4ce9b928d1a5df1b9e75bddb57ca6e963604184e26127cdf66d7494419b  hhLearnAssemble.sig
fc598d335e97483628518534fd8b7ed7dd9789ca2384a4a348976005a10c1a28  selftest.sml
a110b7f6d0755fb6787f38ad0f4398164725c4adb5359cd9cca3e618eb638803  learning-process.sml
d035e116f438a65df3de505102b125bb9de579317d2a8d7e282687e926ff1677  extended-selftest
7ff03e7a0c474bade026f5fcff3d28eacd67ea313a6a1fa0161361aa1923700d  learning-fixtures/Holmakefile
37aab7cbce6646eb0832bbc242844dfb1c3eed976940076695fedb7d7fb3cef8  learning-fixtures/hhLearnUserRestartFixtureScript.sml
c39637a2a66f7b8e259e619a56657e031a9b255ffb4d868f12a6e2c7c9e64f32  learning-user-bootstrap.sml
```

# Independent rereview after W1–W6 implementation — 2026-09-15 20:33 UTC

**CHANGES REQUIRED: one remaining test compile defect. TASK19 acceptance
remains unapproved.** The production ownership/publication fixes have no new
finding; the fourteen-file change as a whole cannot receive source approval
until H1 is corrected and the affected harness really executes successfully.

This is the mandatory separate review after the implementer's completed turn.
It checked current changes against HEAD, the entire fourteen-file scope,
signatures/callers, applicable root AGENTS, TASK19, predecessor13/16/17/18
contracts, requested plan sections, all prior REVIEW19 dispositions and current
W HANDOFF/FIXES19. Unchanged files/regions retain the previously inspected
contents and independently verified hashes. New settlement/boundary regressions
and the complete learning-process/extended runner were checked. No main source,
script, test or build file was edited; no agent, commit or PROGRESS edit occurred.

## Actionable finding

### R19-H1 — P1 — The W5 test applies an argument to a nullary constructor

Current selftest.sml15579–15582 matches
`LearningFlushFailed (LearningTimedOut _)`. LearningTimedOut has no argument in
both hhLearnSession.sig and hhLearnSession.sml. The wildcard left behind from
the old LearningPending pattern makes this a static type error. This routine
function is also executed in the extended TASK19 flow. It prevents the actual
routine and full harness from loading, despite successful Holmake loader
construction and successful review-only preflight.

Independent exact-pattern proof imports the production hhLearnSession and
constructs its real LearningFlushFailed LearningTimedOut value. Holmake exits0;
the actual hol.state0 selftest exits1 with:
`Can't unify hhLearnSession.learning_failure to 'a -> 'b (Incompatible types)`
and `Found near hhLearnSession.LearningTimedOut _`.
The complete proof/log are in /tmp/task19-third-review-nullary. There is exactly
one such wildcard occurrence in the current source tree.

Remove the wildcard and match exact `hhLearnSession.LearningTimedOut`. Preserve
all original two-waiter, permanent cancellation, no hidden retry, unchanged
state/epoch, fresh-owner and later flush/shutdown assertions. Run the actual
routine harness to terminal0 before the mandatory fresh broad/full gates;
loader generation0 and the preflight subset are not sufficient validation.

## W1–W6 closure and regression audit

| Finding | Independent disposition |
|---|---|
| W1 recovery parent durability | Source closed. D1629–1640 publishes/syncs every recovery child, then root before primary rename. Failure retains original bytes and exact token. Independent real-root-sync failpoint passes. Original RecoveryParentFailure and schema1 migration ordering assertions remain intact. |
| W2 last reversible cancellation boundary | Source closed. Poll follows all recovery/root sync immediately before primary rename; irreversible replacement/sync and uncertain-target acknowledgment remain protected. Independent cancellation from actual recovery sync preserves bytes/token, zero replacement. Landed cancel/reset barriers exercise ownership loss while recovery sync blocks. |
| W3 atomic reset terminal settlement | Source closed. finish_durable_reset installs non-relearn Completed with barrier/pending/count effects under one learning gate. resolve_terminal_reset_status likewise installs Failed/Cancelled with settlement under that gate. Relearn remains Running until guarded scan commit. Six initial/retained durable/cancelled/real-EpochChanged cases use two waiters, successor reset and exact counters after the post-settlement barrier. |
| W4 omitted retained scan retirement | Source closed. learning_jobs_locked uses Binaryset IntInf serial dedup over queue/current/pending_command/active; all four required callers reuse it. Successor retirement cancels every old handle under gate, while tagged resource threads remain until their callbacks return. Landed paused retained-scan test proves both waiters and successor-only live counts before releasing the old callback. |
| W5 exact timeout expectation | Not closed: intended timeout behavior is correct, but H1 prevents the revised pattern from compiling. All original truthful-cancellation assertions are otherwise preserved. |
| W6 recursive cleanup binding | Source closed. Entire conditional is parenthesized, only ENOENT is suppressed, and traversal is captured so directory close occurs before propagation. Exact copied-definition absent-path probe now passes. Full three-child named wrapper including aggregate parent cleanup is still required freshly. |

The new regressions are behavioral: real Store operations and barriers establish
publication/settlement schedules; they do not merely assert private flags or
thread liveness. Failed settlement uses an actual committed epoch advance and
real EpochChanged. Both waiters are checked before successor recovery. Recovery
barriers count primary renames and require exact unchanged bytes/token. The
short preflight uses the current landed parent wrapper with review-only action,
so it proves W3/W4 schedules and W6 absent-base finalization but does not execute
W5 or the complete named-learning wrapper.

## Every earlier finding

| Earlier finding | Current source status |
|---|---|
| Original1 external-reset coherent refresh/two-replay | Closed: one committed construction receipt, second validation and guarded epoch reconciliation; immutable installation cutoff. |
| Original2 terminal resurrection/F1 hidden retry | Closed: monotonic terminal cell, terminal detach before read-only refresh, no later reset retry owned by terminal handle. Initial and retained cancellation coverage retained. |
| Original3 target fence/count ordering and R1 selected enqueue | Closed: immutable command epoch, learning-to-worker atomic handoff and independently checked worker fence; counts epoch/candidate guarded. |
| Original4 forced 24-hour flush/coalescing | Closed: compatible scans feed TASK18 coalescing/commit interval without hidden synchronous command flush. |
| Original5 ignored options/R2 read-only maintenance | Closed: separately captured options, CacheDisabled and read/write policies, strict-AND thresholds and explicit write election. |
| Original6 singleton exit/unbounded terminal history | Closed: all-running-service registry, monotonic counters and live slots only; no historical job root. |
| Original7/R4/F2 helper cleanup/weak TERM proof | Closed in source and prior supplemental probes: actual TERM-resistant exec leader, observed KILL status, mandatory reap, outer exception finalizer; runner identities revalidated for each signal. Full current process gate remains required. |
| R3/V2 maintenance deadline/callback/resource ownership | Closed: complete checked reversible read/replay/hash/encode/staging passes, after-lock and final polls, one tagged background owner and bounded deadline joins without unsafe resource close. |
| V1 stale reset outcome/error/refresh callbacks | Closed: immutable serial/target owner gates initial and retained outcomes, persistent reset revision guards later refresh; W3/W4 settlement retirement completed. |
| V3 stale retained maintenance after append/reset | Closed: bounded coherent SourceAdvanced reprepare, exact newest usable token retention, local/external reset invalidation and stale-callback rejection. |
| V4 actual named user restart | Source closed: genuine sealed Context bootstrap, production hh_learn, named revision IDs/human dependency, no fixture base rows, exact full document/reference/candidate/observation vectors and readonly state-byte comparison. Prior all-three child passes are supplemental, obsolete aggregate1 is preserved. Fresh aggregate0 remains required. |
| V5 exact retained/deduplicated diagnostics | Closed: centralized complete live slots, serial dedup, atomically installed statuses/counters and retained callback resource roots. |
| V6 monotonic/coherent receipts | Closed: same-store monotonic max generation, maintenance owner/epoch guards, revision-guarded reload, final jointly locked epoch/generation/worker-idle cutoff after resource joins. |

Reset retry election is revalidated under learning lock immediately before fork.
Thread tags prevent stale finalizers from clearing successors; at most one retry
and one maintenance resource thread remain registered. Blocking lock/fsync/read
refresh stays owned outside the small learning gate and caller deadline join.
Store current identity is independently replayed/adopted before pending-source
identity rejection. Recovery/staged reads set CLOEXEC; published recovery targets
remain unique and safe on root-sync failure or cancellation. TASK13 lock inode,
source validation and uncertain-publication acknowledgments remain intact.

Independent HEAD call-reference comparison finds all100 predecessor top-level
test definitions still callable, none omitted. Original meaningful assertions
and shared complete-base setup remain; each of the phase4/task18/task19
partitions still requires its counted completion. The accepted pure logical
user fixture and bootstrap are unchanged; no optional fixture change is needed.
No selector tuning, ATP producer, new inference/serialization rule, HolSmt,
TASK20/21 heap integration or TASK23 public forwarding was added. Existing
origin/develop-derived branch and predecessors are preserved.

## Independent bounded probes and terminal cleanup

All probes were private selftest.sml harnesses built through Holmake; none piped
SML to bin/hol or overlapped a global build/sigobj mutation. Each actual run had
an owned30-second process group, TERM/KILL/reap timeout finalizer, unused because
it ended naturally. Every group was reaped and independently checked absent
leader plus group ESRCH; tool96744 and7792 completed.

| Probe | Actual result | Owned leader/group |
|---|---|---|
| /tmp/task19-third-review-store | build0/run0: parent-failure durable=false changed=false retained=true replaced_before_root=false; recovery-cancel durable=false changed=false retained=true cancelled=true replaced_before_root=false | 54681, absent/ESRCH |
| /tmp/task19-third-review-cleanup | build0/run0: nonexistent_cleanup_escaped=false, exact landed definition | 54689, absent/ESRCH |
| /tmp/task19-third-review-nullary | build0/run1: exact landed pattern fails against production nullary constructor (H1 evidence) | 55125, absent/ESRCH |

Probe source/log SHA256:

```text
843b1026c7ec0594cd1f86312f8772d7f8880ecd20961d60c861f097d962bece  third-review-store/selftest.sml
0236f90aab175c087aff90afd0f37e232ce0acb7bc25372897f47dd4ff9db7b0  third-review-store/run.log
add0665c9fe10750cf1cc3bcfeb5cae9d5e0b394e65fe81bfae7035b67b1b47f  third-review-cleanup/selftest.sml
7a9b1cc8d475ce13820d67fcb4a824896af39f8229b5210e61021d472bafe19c  third-review-cleanup/run.log
b5526d480352546188c14aeff1cabc0a50491160941fadb7cd65f14026775e6b  third-review-nullary/selftest.sml
4faaca962c78f8fb536284e62c59fa0e124c60d6b0e4723a668e5b4292af95ba  third-review-nullary/run.log
```

## Acceptance/gate evidence boundary

Acceptance1 production status semantics is source-sound; acceptance2 named
restart/shared reset/original-context relearn source coverage is retained;
acceptance3 automatic-off/explicit learn/shutdown/interruption/failed reset
coverage is retained. None is approved complete because H1 blocks the actual
routine source load and final whole-directory gate evidence is unfinished.

Independently verified current preflight probe1.exit0/log hash
863aff7a8d19c7c6f06660260e885ca31272df43852af6362770b2ec0be61dac
contains every six settlement case and new retained/recovery boundary result,
all prior V regressions and parent finalization (37.86s). Preflight and final
fourteen source hashes are identical. This is passing supplemental evidence,
not current routine/named/full acceptance. routine-build.exit0 proves loader
construction only. The actual routine was genuinely live when H1 was found.

Root retired identity-validated owner53039/start197855847/group53039 after
confirming H1. gate-pipeline.exit is actual143; owner and captured routine
reader53108 are absent/ESRCH. root-hreview-retirement.json records identities
and reason. routine.exit was not written before group retirement; there is no
routine pass. No focused originals/broad/smoke/extended phase on this snapshot
began. This is intentional retirement of invalidated readers, not an unexplained
live-gate timeout or a passing acceptance result.

After H1 and independent rereview, require fresh actual routine aggregate0;
complete selected original Store maintenance/interrupts and every TASK19/F1
fixture including all three named children plus parent finalization; explicit
upto-parallel broad0; pinned three-prover smoke0; all three extended partitions
with exact counted completions; final h4pedant/diff/shell/hash certificates.
Current independent h4pedant, git diff --check and bash -n extended runner all
exit0. All14 main hashes match frozen manifest SHA256
ca9a8eb444b4025762832008bc3a7fe2be9a5c145f6fb5d0c7810c172a9acfd6.
macOS adapter remains unavailable/unverified under plan12.3/TASK30; no new kernel
API triggers a new shared-signature dual-kernel change. Plan-wide readiness and
heap/public integration remain assigned to their later tasks, not TASK19 gates.

Reviewed SHA256 values (relative to src/holyhammer):

```text
b69a677a778f0af8e47058e418493b2eb7f6c39b570c39c070d509e2bbeb6191  Holmakefile
c76d1afe45d2c6bb1491ee2576ef7baefa65a733a34f2a73a32bf9be1e0141c6  README
dcf059275eaa82d13099285a7c4f86b9d6b6842bfe51bcb164f68da8f57c0120  hhLearnSession.sml
f9ee3dd508a1eca5b5ae014560eeee9ed5448365378c45eeffa46cda927c96fe  hhLearnSession.sig
03b41581788108e42c8074aec457a8ccd782e6aa1dd02d11c9b4f337ce56e83f  hhLearnStore.sml
68217edcbb5f96a8d313ae1cdfb31dffe1c1bf0080614f176162b03d1cd41282  hhLearnStore.sig
d52d37b37411083c2f2ba529a3d395a5ebeb80671c2492aa5a87cc4dd69672f5  hhLearnAssemble.sml
5cffe4ce9b928d1a5df1b9e75bddb57ca6e963604184e26127cdf66d7494419b  hhLearnAssemble.sig
2fe26b0523234f06c5e2d84399d87f5f16334771a083b745e8bfcb437933ba72  selftest.sml
ff54056315fbf65e2b002fb50d1fbe50a5f67b4398140ddc7a796cc104f4256b  learning-process.sml
d035e116f438a65df3de505102b125bb9de579317d2a8d7e282687e926ff1677  extended-selftest
7ff03e7a0c474bade026f5fcff3d28eacd67ea313a6a1fa0161361aa1923700d  learning-fixtures/Holmakefile
37aab7cbce6646eb0832bbc242844dfb1c3eed976940076695fedb7d7fb3cef8  learning-fixtures/hhLearnUserRestartFixtureScript.sml
c39637a2a66f7b8e259e619a56657e031a9b255ffb4d868f12a6e2c7c9e64f32  learning-user-bootstrap.sml
```

# Independent H1 correction rereview — 2026-09-15 20:37 UTC

**SOURCE APPROVED for the current fourteen-file change. No actionable finding
remains. TASK19 acceptance is still pending and is not approved complete.**

This mandatory separate rereview follows the completed H1 implementation turn.
It validates the only change since the exhaustive W rereview, all fourteen
current source hashes, the actual signature, original assertion parity,
predecessor contracts/applicable AGENTS/TASK19/requested plan sections, complete
review history and the current H HANDOFF/FIXES/driver/run-state evidence. No
main source/test/build file was edited; no subagent, commit or PROGRESS edit was
made. The prior source findings stay closed for independently unchanged files
and regions; no new scope was introduced.

## Exact H1 closure and source continuity

selftest15581 now matches nullary hhLearnSession.LearningTimedOut, as declared
in both production signature and implementation. It correctly tests the
expired-deadline LearningFlushFailed outcome. This is the sole source change:
independently restore the previous parenthesized constructor-plus-wildcard in
this exact cancelled_flush case and hash the ENTIRE selftest.sml. The result is
2fe26b0523234f06c5e2d84399d87f5f16334771a083b745e8bfcb437933ba72,
exactly the previously reviewed W source hash. Thus every other byte, original
assertion, helper, named child action, partition count and test call is unchanged.
All thirteen other main files match both current H and previous W manifests.

H1/W5 is source closed. The exact original test function, including all
cancellation/two-waiter/permanent-handle/no-hidden-retry/state-epoch/fresh-owner/
later-flush/shutdown assertions, is verified as a literal copy in the current
selected-original definition driver. That driver compiles actual original
Store maintenance/interrupts and TASK19 function declarations, not a toy case.
It runs no long test bodies, so its zero is compile evidence only.

## Every prior finding disposition

| Finding | Source disposition |
|---|---|
| Original1 coherent external reset/two replay | Closed: coherent construction/validation receipt and guarded reconciliation/installation. |
| Original2/F1 terminal resurrection/hidden reset retry | Closed: monotonic terminal cells, atomic settlement, terminal detach before revision-guarded readonly refresh, no terminal write retry. |
| Original3/R1 target/count fence/selected enqueue | Closed: immutable command epochs, atomic learning-to-worker handoff, worker fence and guarded counts. |
| Original4 hidden forced flush/coalescing | Closed: independent TASK18 batching and configured interval retained. |
| Original5/R2 options/read-only maintenance | Closed: CacheDisabled/access policies, strict-AND thresholds, explicit write election. |
| Original6 singleton exit/unbounded history | Closed: all-running-service registry and only live job slots plus cumulative terminal counters. |
| Original7/R4/F2 process ownership/TERM coverage | Closed: direct TERM-resistant owned leader, observed KILL/reap, outer finalizer and identity-safe runner cleanup. Full current process runtime gate remains required. |
| R3/V2 complete maintenance callbacks/bounded joins | Closed: checked reversible pipeline with after-lock/final poll, tagged background resource owner, deadline joins and no unsafe close. |
| V1 stale reset outcomes | Closed: immutable serial/target owner gates all initial/retry outcomes, persistent revision and atomic status/barrier/counter settlement. |
| V3 stale maintenance token after append/reset | Closed: bounded coherent SourceAdvanced reprepare and reset/reconciliation invalidation prevent obsolete callbacks restoring pending work. |
| V4 named user restart | Source closed: genuine sealed fixture Context, production hh_learn, named revision/proof/human dependency and full model-vector/state-byte fresh readonly comparison. Current full parent aggregate0 is still required. |
| V5 retained/deduplicated diagnostics | Closed: centralized queue/current/pending/active serial-dedup helper and atomic retirement/counters, tagged resource roots retained until return. |
| V6 receipt rollback/incoherent cutoff | Closed: monotonic same-store receipts with owner/epoch/revision guards; jointly locked final idle epoch/generation cutoff. |
| W1 recovery parent durability | Closed: recovery child/root sync before primary replacement; independent original-byte/exact-token failure proof retained. |
| W2 cancellation after recovery sync | Closed: final poll after root sync immediately before primary rename; irreversible/uncertain acknowledgment retained. |
| W3 terminal settlement gap | Closed: terminal cell, barrier/pending/count effects and notification in one learning-gate action; relearn remains Running until guarded scan commit. |
| W4 omitted retained scan retirement | Closed: centralized complete serial-dedup logical roots reused by all required callers; successor immediately retires old handles without dropping callback resource roots. |
| W5/H1 exact typed timeout | Closed: exact nullary pattern now compiles; whole-file reverse-edit hash proves every other assertion unchanged. |
| W6 recursive cleanup binding | Closed: parenthesized whole condition, ENOENT-only handler and directory close after captured traversal; full current named parent aggregate remains required. |

The exhaustive W source review's ownership, polling, same-store identity,
CLOEXEC/recovery uniqueness, retry election, monotonic receipts and bounded
resource-join findings remain unchanged. Its passing behavioral probes and
landed six settlement/retained successor/recovery barriers remain valid
supplemental evidence for unchanged production code. The accepted pure logical
named fixture/bootstrap/full-vector assertions are unchanged. All100 predecessor
top-level test definitions retain callable references; none is omitted. The
three counted extended completion partitions are byte-identical. No ATP
producer, selector tuning, inference/serialization/HolSmt or later-task heap/
public integration change was added; existing branch/predecessors are preserved.

## Independent original-definition compile and cleanup

A private /tmp/task19-h-independent-original-definitions/selftest.sml copies the
current declarations-only driver, after literal comparison of the actual
original affected function to the production selftest source. It includes all
selected original Store/TASK19 declarations and adds a distinct successful
independent compile marker. Holmake selftest.exe exits0. The actual hol.state0
selftest exits0 with both original and independent markers, using production
modules through the normal selftest loader. This is compile evidence, not
execution of the long behavioral test bodies.

Owned leader/group57401 ended naturally, was reaped and independently checked
absent leader plus group ESRCH. Its30-second TERM/KILL/reap deadline finalizer
was not needed. Tool12360 is terminal0. No global Holmake/build/sigobj mutation
was overlapped and no SML was piped into bin/hol.

```text
bd5a2c310490978170781dbeaed6994be23fe5093be83abcaf504ee39c73858d  independent-original-definitions/selftest.sml
145af272c9f7aba36b5ec6d10cf11764102572bfedfd36bf9ca896c64ac13fa8  independent-original-definitions/run.log
```

The parent's independent current-definition typecheck is also independently
verified actual0/4.18s with log SHA256
70cb43322b26a84571e72178d022f70d61ce67cd7ccd516c6805f30d82eb2ae3
and declaration-driver SHA256
3f64506c32c6d397417843fc4a07900c5f466f5156fdaff5539e1835fefba105.
The complete runtime focused-driver hash is
2711416f19c8eb239e079bc1d2d0ae5918d9ebed064a7b3e031e0da61c1d3084;
it includes all three named children and parent finalization. Current
h4pedant, git diff --check and bash -n extended runner independently exit0.

## Acceptance evidence boundary and remaining concrete gates

At20:37:40 UTC, the authoritative parent-owned pipeline55981/start197898613
remains in actual routine execution. routine-build.exit0 is loader evidence;
no routine.exit or pipeline.exit exists. The live routine has passing ordinary
assertions through the captured-runtime-inventory section. This is confirmed
pending execution, not a failure and not a completed gate. Source hashes are
frozen; no reader was restarted or its tool handle consumed by this review.

Require fresh actual routine aggregate0; complete selected original Store/
TASK19/F1 runtime tests, including actual named production learn + fresh
readonly exact identities/provenance/full vectors + successful parent cleanup;
mandatory explicit upto-parallel broad0; pinned three-prover smoke0; all three
extended partitions and their exact counted completion assertions; final
style/diff/shell/current-source-hash certificates and pipeline0. Acceptance1
status transitions, acceptance2 real restart/shared reset/captured relearn and
acceptance3 automatic-off/explicit learn/shutdown/interruption/reset recovery
are source-covered, but none is yet approved COMPLETE without those terminals.
Typecheck0 does not replace them.

Previous W gate143 was intentional identity-validated retirement. Its routine
terminal certificate is absent; no routine pass or focused/broad/smoke/extended
phase is claimed. Obsolete V child passes/aggregate1 and earlier broad passes
remain preserved supplemental history only. macOS lock/rename adapter is still
unverified while parent collects runner information; no platform pass is assumed
and no new kernel API triggers additional shared-signature dual-kernel work.
Plan-wide performance, heap lifecycle and public integration stay assigned to
their later tasks. This source review ends now; parent owns the sustained gates.

All14 current source hashes independently match manifest SHA256
d876668234aa067c6185818830f293361a9e67cd8768164fc87f511da7a3e96a.
Reviewed hashes follow (relative to src/holyhammer):

```text
b69a677a778f0af8e47058e418493b2eb7f6c39b570c39c070d509e2bbeb6191  Holmakefile
c76d1afe45d2c6bb1491ee2576ef7baefa65a733a34f2a73a32bf9be1e0141c6  README
dcf059275eaa82d13099285a7c4f86b9d6b6842bfe51bcb164f68da8f57c0120  hhLearnSession.sml
f9ee3dd508a1eca5b5ae014560eeee9ed5448365378c45eeffa46cda927c96fe  hhLearnSession.sig
03b41581788108e42c8074aec457a8ccd782e6aa1dd02d11c9b4f337ce56e83f  hhLearnStore.sml
68217edcbb5f96a8d313ae1cdfb31dffe1c1bf0080614f176162b03d1cd41282  hhLearnStore.sig
d52d37b37411083c2f2ba529a3d395a5ebeb80671c2492aa5a87cc4dd69672f5  hhLearnAssemble.sml
5cffe4ce9b928d1a5df1b9e75bddb57ca6e963604184e26127cdf66d7494419b  hhLearnAssemble.sig
8ba5f550e496b9d553eb3c7fa2882826725fe4ecc6d5f992227d16fc372fe6d6  selftest.sml
ff54056315fbf65e2b002fb50d1fbe50a5f67b4398140ddc7a796cc104f4256b  learning-process.sml
d035e116f438a65df3de505102b125bb9de579317d2a8d7e282687e926ff1677  extended-selftest
7ff03e7a0c474bade026f5fcff3d28eacd67ea313a6a1fa0161361aa1923700d  learning-fixtures/Holmakefile
37aab7cbce6646eb0832bbc242844dfb1c3eed976940076695fedb7d7fb3cef8  learning-fixtures/hhLearnUserRestartFixtureScript.sml
c39637a2a66f7b8e259e619a56657e031a9b255ffb4d868f12a6e2c7c9e64f32  learning-user-bootstrap.sml
```


## Independent private focused setup review — 2026-09-15

**Disposition: private setup and dormant continuation APPROVED; prior source
approval at line1393 remains valid. TASK19 acceptance remains PENDING.** No
new actionable source, setup, dependency or certificate issue was found.
This is a separate bounded review after the setup implementation finished;
no main source/build/test/script file was changed and no long gate was started.

### Setup and dependency evidence

Read both current private wrappers, private Holmakefile, complete continuation
scripts/guards/manifest/run-state, setup provenance/receipt, actual preflight
selftest/log and focused original calls, current HANDOFF19/FIXES19 setup sections
and the previous source approval/closure matrix. The only cwd-relative helper
execs in the selected current definitions are Store's store-process.exe and
TASK19's learning-process.exe. Each executable wrapper changes to the absolute
repository src/holyhammer directory and execs the actual production helper with
unchanged arguments and environment; exec preserves the owned PID/group.
The named bootstrap branch already changes to the absolute repository cwd and
uses the absolute HOL path. Private Holmake prerequisites include both private
wrappers and actual Store, learning and sealed-bootstrap loaders. Thus the
setup addresses both missing executable and incorrect helper module cwd;
no substitute helper or weakened test path was introduced.

All14 frozen main files independently match the H manifest and the continuation
manifest's main-files map is exactly equal to it. Their complete SHA list is
unchanged from the source approval at1393. The unchanged H manifest SHA is
`d876668234aa067c6185818830f293361a9e67cd8768164fc87f511da7a3e96a`.
The full focused definitions/calls SHA remains
`2711416f19c8eb239e079bc1d2d0ae5918d9ebed064a7b3e031e0da61c1d3084`;
no original assertion, callable, named child or parent aggregate was removed.
All earlier Original/R/F/V/W/H source findings remain closed with exactly the
same source bytes and closure matrix as1393. The100 predecessor callable
references and all3 counted extended partitions remain unchanged.

Independently verified every private wrapper/Holmake and actual helper artifact
hash against the receipt. Private setup SHA256 values:

- Holmakefile: `6839721e973c414a6f010386c2dc202f3bb79331b1c9dc888e011c66525e7d2e`
- store-process.exe: `bd60cb9f9371bb26620efc038bc22d1124693d42d889a30404ccd644b3364f85`
- learning-process.exe: `df848cb465719c34433e2ed1cfc6485f50f5f89192303c8ce1c61a3e4df80fb6`

### Actual evidence and cleanup

The H routine certificate is actual exit0 with434 ANSI-stripped OK tokens,
completion assertion and511.99s; independently hashed routine.log equals
`552afa742d6ae8ebec3199863c19722371f7515f2a35e15fd4f3bade513b85b7`.
It can be reused because main source and test bytes are identical. The old
focused attempt has no passing terminal certificate: helper execENOENT occurred,
then root deliberately retired its pipeline, actual gate-pipeline.exit143.
Retirement proof captures55981/58297/58298/58300/58342/58625; all six are
independently absent from /proc. The old failed log/exit remain preserved.

Setup preflight actual exit0/8.91s and log SHA
`aae9afd4874fb823f3672ce45a29033bf3d75fba05427b84af1b1294da5e449d`
were independently verified. Its actual code commits a fresh Store INIT through
ready/go, then real learning and genuine sealed fixture bootstrap inspect
exact epoch0/sequence1/observations1; journal bytes remain unchanged. It waits
for actual exit0 and group disappearance, with captured outer cleanup for all
owned children. Reported PIDs59565/59570/59598 are independently absent. This is
startup proof only; no full named learner/restart acceptance is inferred.

The independent bounded verification command exited0: compared manifests and
all14 source/full driver/private setup/helper/log hashes, checked actual
routine0/434 and preflight0, all nine retired/preflight PIDs absent and new
continuation dormant. bash -n of pipeline, focused runner and both wrappers
also exited0. This review spawned no additional helper or build process, so
there is no new owned group to reap. Existing aggregate/helper build0 receipts
were inspected rather than redundantly rebuilt.

### Continuation and acceptance audit

Continuation validates all14 sources, full focused driver and private setup
before every phase. Routine reuse additionally validates exact prior log SHA,
actual exit0,434OK and its completion assertion. Fresh focused-build and full
original Store/TASK19 selection retain all3 named children and parent cleanup;
actual focused exit0 plus landed child/final completion markers is required.
It then requires explicit upto-parallel broad build, pinned3 version/SHA checks
and real smoke, all3 extended completion markers/assertions (runner retains
exact partition counts), pedant, diff/shell syntax and final source guard.
Every phase has separate fresh log/exit/timestamps and pipeline EXIT records
actual status; old failed143 evidence is not overwritten or relabelled passing.

Continuation hashes at review:

- gate-pipeline.sh: `bbdd931848ad5915e0cd6537676b631686e4cede3c2bb294eac80ba12e001816`
- check-frozen.py: `015e3236fd3d32f2253b4e1645175c2835f17eb693979d2cbba9ab9a399ea25f`
- reuse-routine.py: `19a972931cfe7e7dcbd513d63d723daf855db2cb39b4c56744e0a8addbcbbc7a`
- run-focused.sh: `3429babf4b3a247a461b784f3d0b6eba3dbae536dbaafcc00b2d469dbd627c9a`
- check-pinned.py: `dc6fb7af038294f4496e8a530b2d009dfb9c8835c0b82ab4b5c880b74e2ae0fd`
- final-source-manifest.json: `a81bac0e36b8dbacc26716c936c6ea74ce020d2b84305de6e87f5a1ddc44548e`

At review completion the new continuation is dormant with no started/exit
certificate or live owner. Root may now start it under a fresh owned group and
record PID/start identity/session. Acceptance requires actual fresh passing
focused parent aggregate, broad, pinned smoke, all3 extended partitions and
final static/hash certificates plus pipeline0. Routine0 is proven; these later
gates are not. macOS remains unverified as recorded under plan12.3/TASK30;
no platform waiver or inferred pass is introduced. No commit/PROGRESS edit.


## Independent J retained retry rereview — 2026-09-15

**SOURCE APPROVED; no remaining actionable issue found. Acceptance PENDING.**
This is the separate bounded review after the J implementation FINAL. Reviewed
current retry election/join/launch/unwind, service fields and initialization,
internal seam signatures/callers and every new retained-retry fixture, previous
closure matrix, final HANDOFF/FIXES/run-state/provenance/manifest and dormant
continuation. No product file or gate was changed/started by this review.

### J correction and interruption ownership

The source now distinguishes a new election from an existing election/resource.
A follower waits via the learning ConditionVar until its deadline across both
election-to-launch and durable-to-scan phases. It returns exact timeout without
cancelling the elected owner's resource. When a joined retry leaves retryable
pending work it reports the coherent pending error; it does not elect a further
attempt. Owner replacement is rechecked under the learning gate. A caller whose
old launch became obsolete joins the current service resource without launching
or cancelling the successor; the tagged cancel action cannot touch another job.

The local immutable serial/target election claim is installed atomically with
reset_retrying before interruption attributes are restored. Whole run/election
Exn.capture includes snapshot restoration and the unregistered launch gap. Its
recovery first clears its own local claim once, then changes service election
state only if the same immutable reset owner still owns the barrier and no
registered retry thread exists. A delayed old exception cannot retire a newer
election. Fork, tagged thread/cancel publication and local claim release share
a small interrupt mask under the learning gate; attribute-restoration interruption
is caught by the enclosing gate helper. Registered writers remain rooted when
caller join is interrupted, and interrupts propagate truthfully. Gate acquisition,
launch test barrier, ConditionVar wait and writer I/O are outside these masks.
New threads use deferred interrupts and cooperative tagged cancellation.

New fixtures meaningfully force two followers into an unlaunched election and
an actual blocked registered retry, assert exact two timeout results/no extra
lock attempts/no owner cancellation, exercise obsolete launch against a new
owner, synchronize two followers before one shared retryable failure, assert
launch Interrupt preserves exact bytes/counters/pending then recovers once,
and use actual Thread.interrupt against a registered caller while its writer
continues. No substituted original assertion is used. The added gate-held join
observer is explicitly nonblocking in the signature and used only for a bounded
Synchronized counter; the launch observer blocks outside the gate.

### Earlier closures and source parity

Original1–7, R1–4, F1/F2, V1–6, W1–6 and H1 retain their previous closed source
dispositions. In particular immutable outcome ownership/persistent revision,
atomic terminal settlement, centralized serial-deduplicated job roots, bounded
service-owned resource lifetime, exact maintenance token/coherent receipts,
recovery child/root fsync before primary rename plus final cancellation poll,
original exact timeout assertion and whole recursive ENOENT cleanup are intact.
J addresses the newly demonstrated original retained-handoff join failure; no
previous finding was reopened or waived.

Independently verified all14 current SHA256s against both the final manifest and
final-preflight manifest. Only three files differ from the approved H snapshot:

- hhLearnSession.sml: `0ab433d2bca954e4da14a034d5108693555c1d657fd5b086461c6def50c7d12a`
- hhLearnSession.sig: `f1b2e5a1da102b90d47a4524133d8e0accc8e3812bbefd1524a1556e401865e3`
- learning-process.sml: `248213cf2f373466b91c48c280b6030a1bc22e8d8ded676dee0ae91b43e25a18`

The other11 hashes remain exactly as listed at1393. Final manifest SHA is
`0e49d279be27cece529572390d5dc544f61d006de80b5910cda31539f5374a7a`.
Original selftest SHA remains
`8ba5f550e496b9d553eb3c7fa2882826725fe4ecc6d5f992227d16fc372fe6d6`;
complete focused definitions/calls SHA remains
`2711416f19c8eb239e079bc1d2d0ae5918d9ebed064a7b3e031e0da61c1d3084`.
Thus all original16 retained-handoff predicates, all other original assertions,
all3 named children/parent aggregate and exact counted extended partitions are
preserved. Independently counted100 HEAD predecessor test definitions and
verified all retain callable references; parameterized tests were included.
All private helper/Holmake hashes match the reviewed repo-cwd setup.

### Independent evidence and truthful remaining gates

Final preflight actual exit0/47.17s/log SHA
`bf150891bed01ae7ac5d540d3653e5c32583eeb31484a3ff5d17d0142c5c2d40`
and driver SHA
`8eb2ff269852d21b347e4853271c6c2accbbaf52b7d3fa1d363b6dc570ba989f`
were independently checked against the actual files. All16 original diagnostic
predicates are true including both exact timed_out predicates; the unchanged
original expect passes. Every six initial/retry owner and six atomic settlement
case, successor retirement, new election/supersession/shared failure/interruption
case and earlier bounded maintenance regression appears passing, followed by
review-regressions child and parent completion. This bounded runtime evidence
is source-hashed; it does not execute the other two full named actions.

An independent read-only verification command exited0 after checking all14
final/preflight source hashes, unchanged focused/private setup parity, actual
preflight0/16 exact predicates/new cases, old owner60607/HOL60680 absent and
continuation dormant. bash -n of the new pipeline/focused/routine runners,
h4pedant and git diff --check also exited0. An initial callable audit wrongly
required every test to take unit; its assertion failed for18 parameterized
predecessor tests before any mutation/process spawn. Corrected callable-reference
audit includes them and passes100. This was a review-script assumption, not a
product/test defect. No new helper/build/group was spawned in this review;
final preflight ownership/reaped status and old terminal pipeline1 are inspected
certificates, not independently rerun long bodies.

The earlier H-setup focused attempt is actual1/31OK/142.38s, not passing; its
pipeline/monitor actual1 and terminal owner absence remain recorded. Earlier
preflight47.65s0 is a distinct obsolete intermediate snapshot. Previous H
ordinary434OK0 is historical and correctly invalidated for changed J source.
No previous failure or old-source pass is reused for current J acceptance.

Dormant continuation correctly reruns fresh ordinary build/runtime, unchanged
complete focused original Store/TASK19 selection with all3 named children and
parent aggregate, explicit upto-parallel broad, pinned3 version/SHA and real
smoke, all3 counted extended partitions, static and final hash checks. Guards
validate all14 sources/full focused/private setup before each phase; fresh phase
log/exit/timestamps and pipeline actual status retain old evidence. No new
continuation owner/session or long gate was live at review completion. Root may
start the reviewed pipeline with a fresh owned PID/group/start identity.

Current acceptance requires actual passing fresh ordinary, complete focused
parent aggregate including all3 named actions, broad, pinned smoke, all3 extended
partition completions and final static/hash certificates plus pipeline0. These
remain pending. macOS remains unverified per recorded plan12.3/TASK30 handling;
no unstated waiver, inferred platform pass, commit or PROGRESS edit.


## Independent K source-only review — 2026-09-15

**SOURCE NOT APPROVED: K1–K2 require fixes. Acceptance remains PENDING.**
Separate bounded review after implementation FINAL. Reviewed all seven K
source differences and signed output owner, affected main/helper lifecycle,
current focused-driver diff versus J, original callable/count/predicate parity,
private continuation/repair/monitor scripts and current HANDOFF19/FIXES19,
manifest/provenance and actual settled logs/certificates. Authorized kernel
repair85710/start198666200/PG85710 was live throughout this review. No runtime
probe, Holmake/build/prover, source write or SIGOBJ reader was launched; only
source/private text/log reads and this review document write were performed.

### Actionable issues

1. **K1 — private continuation monitor observes the wrong owner and state schema.**
   `/tmp/task19-k-fix/continuation/snapshot.py:13` hardcodes old J owner65389,
   instead of the fresh K launch receipt. Line50 unconditionally opens focused.log
   even in dormant/ordinary phases where it does not exist. Lines60–62 assume
   `data['pipeline']` in both state files; current continuation state has owner/
   canonical_state/status, and canonical K state uses acceptance_pipeline plus
   prerequisite_repair, with no pipeline key. The script therefore cannot monitor
   this continuation: it either raises FileNotFoundError/KeyError or reports an
   empty/wrong old-owner tree. Its one-time ancestry scan also drops helper-owned
   external groups after reparenting, precisely the groups required for safe
   invalidated-reader cleanup. This is source-proven without executing it.

   Fix this private observer against the actual current schema: dormant owner=null
   must be a truthful supported state, read fresh launch owner/start/PG, validate
   its birth identity before recursively observing descendants, retain persistent
   birth-tagged descendant and named helper-group registry so orphan members
   remain auditable, and revalidate identities before reporting/cleanup. Handle
   not-started logs without failure; include inventory-coherence phase and exact
   current state keys. Do not dump sensitive environment values. Run bounded
   dormant/live/completed/schema/orphan identity checks after the prerequisite
   builder is terminal and all readers gone. snapshot.py is in frozen
   private_setup_files and repair check-frozen guards it before every target:
   **do not edit it or its manifest while repair is live.** Root independently
   validated the stale owner/schema findings during this review.

2. **K2 — deliberately killed/exec-replaced helpers leak their output-owner trees.**
   `hhSelftestDirectory.sml:30–32` creates an arbitrary tmpName-derived output
   directory known only to its finish closure. Cleanup relies on explicit finish
   or ML OS.Process.atExit (lines34–57). `learning-process.sml:1401–1402` creates
   that owner before choosing ANY run action. Its unchanged hang action never
   returns until the parent terminates it (1210–1212); hang-resistant invokes
   POSIX exec (1213–1214, term_resistant_group at24–31), replacing the ML process
   before the original TERM-resistant/SIGKILL test. POSIX exec and SIGKILL do not
   run the ML exit callbacks. Parent process-controls deliberately spawn/kill
   these actions at selftest16422–16457 and remove journal/control roots at
   16478–16484, but never know/remove the unrelated owner output path. Thus at
   least these two original process fixtures deterministically leave new owned
   directories behind. A timed-out theory-producing base/learning child has the
   same lifecycle problem. PID-tagging correctly prevents a fork child deleting
   the parent's tree, but does not give the parent ownership of killed child
   output. Current cheap normal/exception tests cannot detect this path.

   Give every theory-producing child a parent-owned output root or explicit
   immutable output ownership receipt that the parent registers before readiness,
   and remove only its exact owned tree after its leader and complete group have
   been reaped/verified gone, including outer exception/TERM/KILL/exec paths.
   Avoid creating an output owner for actions that cannot export theories,
   especially direct hang-resistant exec; that preserves actual leader/SIGKILL
   semantics. It is still necessary to cover killed exporting children, rather
   than fixing only the two hang branches. Add bounded actual SIGKILL and exec
   cleanup regressions plus truthful exact path-absence assertions after parent
   finalization; preserve every original ready/status/counter/group assertion.
   Do not mutate sources while the current repair readers remain live.

### Source and acceptance audit

The signed owner keeps main declarations at top level, restoring Context/cwd
and removing ordinary/error trees without following symlinks. It closes traversal
streams after recursion exceptions, catches ENOENT only and preserves action
errors. Explicit main finish precedes final success/count assertions. Repository
helper exec/cwd and added repository shell quoting are correctly explicit; the
new cwd prefix escapes single quotes. No strict inventory relaxation, clock/
context forgery, ATP producer, selector tuning, heap or public integration scope
was added. The normal lifecycle and isolation approach is sound subject to K2.

All prior Original/R/F/V/W/H/J production findings remain closed; J Session/
Store/Assemble source/signatures and strict hhTheoryInventory are unchanged.
The K focused-driver diff against J contains ONLY top-level owner start/finish,
actual repository helper paths and child cwd establishment. Every original
predicate/call remains byte-identical in that selection, including all3 named
child completions and parent aggregate. Independently audited100 predecessor
HEAD test definitions retain callable references. Genuine sealed user fixture/
bootstrap and exact extended count script are byte-identical to J. Routine
adds two cheap lifecycle/export assertions and preserves exact4 Phase4 count;
extended10/1/1 completion counts remain. K2 is additional fixture lifetime scope,
not a reopening of the preserved J process leader/reaping source contract.

Independently verified all17 main source hashes, every private frozen setup file,
current focused hash and actual recorded exit/log hashes against final manifest
and canonical run-state. Final manifest SHA256 is
`70d47e2dfa28bbf55664dfba2b0595023a70a276149f69e4e7f491ab2ae62d1f`.
Seven K file hashes (remaining ten unchanged from J review1644):

- Holmakefile: `d67979d19979985677c12da02427d57ed0a00630be68dc70876b3206975a4217`
- README: `e3b22055bcb36827ce6aa3113a30027aaa4100f4599de76da00736e8995c3689`
- selftest.sml: `7080f12c8655cf26de4802d4104d690bc9bd6232ca05ce01049d803be0cc7358`
- learning-process.sml: `aa62b7304ce8db9daac3adfda4508d3c59f2b3998f365304c893036b61698ae9`
- base-process.sml: `3d8b93698435296ff0e38c82d989d34912ff7caa686a327b80dc61b2a461dca7`
- hhSelftestDirectory.sig: `9191ac096773f5131f229073f8e8ed3537e85f86ba81918f18346a4805b2a566`
- hhSelftestDirectory.sml: `28f7ff9cadf817282666996b7ca988fc2917b0942283031878a7cefc231590e9`

Focused SHA256 is
`bd36a4919acd7fdf22d7b29e34e47556a9edcfaf3c5a378203f596216dfb1691`.
Independent read-only hash/parity/certificate/callable verification command was
actual0; no runtime helper/build process or group was spawned by this review.
Source-derived K1/K2 proofs have no invented runtime exit/cleanup certificate.

Inspected actual settled typecheck0/4.22s, preflight0/24.44s and bounded parent0;
preflight tests original open-runtime/freshness and new ordinary cleanup/isolation
with successful output absence. Logs match source/canonical SHA receipts. These
prove normal cleanup, not uncatchable K2 termination. Existing20 repository
output hashes remain equal per receipt. Initial failed probes1/2 and obsolete
probe3/earlier certificates remain distinct. J routine4340/full focused830/broad0
and named full-vector restart are historical prior-source evidence, not K gate
passes. K pinned-smoke actual1 before ATP on stale sorting/hol parent revision
is accurately recorded; production inventory remains strict. The authorized
130-target parent-first kernel regeneration/publication plan uses real scripts,
correct later heap band, sanctioned linkToSigobj, actual dat/SML TDB and resolved
publication hash receipts, then whole-parent coherent audit. Its terminal result
was pending, not inferred from live progress or restarted.

Mandatory next evidence: fix K1/K2 after current repair is terminal/reaped and
obtain a separate independent review, bounded actual termination/export cleanup
proof, prerequisite repair0/post-parent-audit0 and exact owner/group absence.
Then run all fresh K ordinary/full focused(all3 named+parent)/broad/pinned3 smoke/
all3 counted extended/static/hash gates and require actual pipeline0 before TASK19
acceptance or either landing commit. Dormant K acceptance pipeline has not run.
macOS remains explicitly unverified per plan12.3/TASK30; no unstated waiver,
commit or PROGRESS completion edit.


## Independent L K1/K2 rereview — 2026-09-15

**SOURCE NOT APPROVED: L1–L2 remain. Acceptance PENDING.** Separate bounded
rereview after implementation FINAL. Read all current signed owner declarations,
allocation/borrow/fork/registration/release paths and every main/base/named/
process-control/killed/nested caller, dynamic observer plus actual synthetic/
real tests, driver construction/provenance, continuation, current HANDOFF/FIXES/
run-state/manifest and settled terminal evidence. No main/private guard edit,
runtime probe, long gate, Holmake/build/prover, commit or PROGRESS action was
performed. Source/certificate/style checks were bounded actual0.

### Actionable findings

1. **L1 — irreversible child reap and receipt installation are not atomic in
   all main helper callers.** Source selftest11770–11771 (base blocking retire),
   11833–11840 (base polling),16249–16250 (named blocking cleanup),16298–16299
   (named polling),16421–16422 (process poll_leader),16429–16431 (process blocking
   fallback),16698–16699 (killed helper blocking retire) and16804–16805 (exec
   failure polling) call waitpid/waitpid_nh before saving status/reaped state
   without interruption protection. An actual asynchronous caller interrupt
   between the OS reap and the following ref assignment leaves no child to reap
   and no saved receipt. Existing process reap_leader ECHILD handling explicitly
   fails if its status is NONE. Named/base/killed fallback similarly cannot
   distinguish an already-reaped owned leader and release its exact output token.
   The nested helper correctly masks nonblocking waitpid plus registered clearing;
   the other call sites do not apply that same contract. Outer Exn.capture catches
   the interrupt but cannot reconstruct an irreversibly discarded exit status.

   Add one signed test-only nonblocking poll helper with a tiny no_interrupts
   scope around waitpid_nh and ONLY the raw status/ref receipt stamp. Use it in
   every base/named/process/killed/nested path. Replace blocking return-before-
   stamp fallbacks with interruptible polling/drain preserving each existing
   deadline and cleanup policy. Do not mask blocking waits, sleep, termination,
   group waits, registry I/O or output deletion. Preserve all original status,
   waiter, exact timeout, history and group predicates. Test actual pending caller
   interruption at the reap/receipt transition and subsequent exact receipt/full
   cleanup/idempotence; do not rely on a mirror-only state test.

2. **L2 — named cleanup abandons surviving group members after leader reap.**
   Source selftest16245–16251: cleanup takes `if !reaped then require_group_gone`
   rather than terminating surviving group members. Normal wait16298–16299 marks
   the leader reaped before calling cleanup. If the leader exits while a nested
   external-reset member still owns the shared group, require_group_gone raises;
   cleanup_all and atExit repeat the same branch, without TERM/KILL. The exact
   output token remains live and full parent finish fails. Group leader reap is
   not evidence that the complete owned group is gone. The new nested borrowed
   output/PG ownership makes these tails explicit resources that must be driven
   to completion by the root parent, including outer exceptional termination.

   Separate installed leader receipt from full group retirement. Named cleanup
   must always drive remaining group members through the existing TERM grace/
   SIGKILL policy, regardless of whether leader status is already installed;
   reap only an unrecorded leader via L1's safe poll/drain, then verify complete
   group disappearance before releasing the exact token. Keep all original
   predicates/history rather than removing retired records to make checks vacuous.
   Add a bounded actual already-reaped leader plus live native group-member test,
   verify TERM/KILL cleanup, mandatory exact leader receipt, path absence and
   repeated finalization without further signals. Root independently validated
   both L1 and L2 from these exact source locations during the review.

### K and earlier finding closure matrix

K1 is CLOSED: dynamic launch birth-tagged ownership, dormant owner=null/missing
logs, actual canonical acceptance schema and inventory phase, persistent owned
birth identities, explicit helper receipts/ancestor retirement and narrow action/
control environment reporting replace the stale monitor. Synthetic and actual
external orphan/reparent/SIGKILL/reap/terminal/reuse/schema/no-secret tests pass
actual0 and are meaningful. Previously certified-gone groups cannot be revived
by numeric reuse alone; a new validated declared owned birth can reopen them.

K2 is CLOSED for its reported uncatchable-exit tree ownership: opaque child tokens
allocate exact subtrees under the parent's owned tree BEFORE fork, raw process
roots are registered in the small fork mask before interruption restoration,
actual repo loaders run before borrowed child Context/cwd adoption. Parent guards
prevent a fork child deleting the parent's output; native shell exit1 avoids
copied Poly/ML exit hooks/threads on child exec failure. All base/named/process/
export/exec-resistant callers declare outputs, and nested external resets borrow
within the outer token/shared PG until outer complete retirement. Real saved
Theory dat/sig/sml before forced SIGKILL, killed base, exec replacement and native
exec failure6-check proof passes. L1/L2 are remaining retirement transitions,
not hidden waivers of the K2 lifecycle contract.

The proactive process-output side-table hardening is CLOSED: exact original
(pid,status-ref) lookup avoids token aliasing if numeric PID is reused. Every
successful root helper wait/run retires before a later parent-created successor
fork; old history records are retired and repeated cleanup skips their signals.
No separate normal-path stale PID finding is warranted. Nested shared-group
children stay within the outer token. Preserve this closed behavior during fixes.

Original1–7/R1–4/F1/F2/V1–6/W1–6/H1/J remain CLOSED with unchanged Session/Store/
Assemble production bytes. Strict inventory, genuine sealed named bootstrap/
fixture and exact extended script/counts are unchanged. J named full-model vector
restart and original anonymous/shared-reset/context-relearn coverage remain in
required full acceptance, not substituted by the bounded named-review selector.
Independently audited100 predecessor HEAD callable definitions all retain calls;
main declarations remain top-level. Routine4 and extended10/1/1 exact counts remain.

### Source hashes and independently checked actual certificates

All17 current main source hashes and EVERY frozen private setup file match
`/tmp/task19-l-fix/source-manifest-final.json`, SHA256
`5d03ff005bd4b12028b0dec24a04213bfa9ae79f909e8961fa0edb9beef89642`.
Five changed hashes since K (remaining12 exactly as recorded in K/J review):

- selftest.sml: `2fff2f7b77bc812f5998b0018cc7c9f8b61c0c07a16d8f34ed57cdcebe6d57d8`
- learning-process.sml: `31ba5e73e4c7ff15fac0d4e6b14a6949aa13bf7445a2151ec8f9b4abe754bc2a`
- base-process.sml: `83134fc1a45dd47d4c5dca2641f159fcf62e731ed0698a0c762a722ed6da3bc8`
- hhSelftestDirectory.sig: `96ef930d1a464e7bc06ece5dffc7d85e71ce3f131a01168bca54a3ab84420b4a`
- hhSelftestDirectory.sml: `3b5e107d97cbd287ca96b3daa970f60d31b7d97e1a16b069bdd145f57d5fe8e5`

Full current focused SHA is
`dbe3e8b32a70fa23f85acc1a95012086e610f6f2aeafb08c158e9e63ffc70ac0`.
Independent source/private/certificate/callable/state hash audit actual0, bash -n
of all continuation runners actual0, h4pedant0 and git diff --check0. No helper
process/group was spawned by this review, so no new runtime cleanup certificate
is invented. L1/L2 are concrete source interleaving proofs; final bounded owner
113952/start198890625 actual0/reaped/absent was independently checked against
final-reaping.json and /proc, with existing helper/group closure certificate.

Inspected and independently hashed actual typecheck0/4.09s, killed6checks0/14.12s,
nested review-regressions plus parent0/47.68s, original runtime ownership/export/
Context/freshness0/24.82s, observer-current0 and final style0. Settled log SHA256s:

- typecheck: `c126893455112da8aa0d129b75c0d2fb1167ebb2e7ad04df8fd243e575e33e1f`
- killed: `bea479c2082baddce42195168f4233fc6411678a8bfc0ba81c05edf030d617a3`
- nested: `395e08953ea546861d7dd3b98c050d3e92fe0d8fa8cff7b3fc687518d5b56bde`
- runtime: `2b31b9833b9920946c18fb77d61dad270f98baccfd377e4bbdec8836b9e53a7a`
- observer: `8a145ebf73014292e952ac5ec573a1a0180abecbb3b3588102a1a39c7c264b32`

Actual pinned3 natural smoke0/169.79s log SHA
`2a03c2f0dd2999b8233896b65940814e780f8afc7a1d37e9d44d73d7a16d4e84`
proves16 reconstructed/cache/soundness cases for unchanged production at that
short snapshot; final later selftest side-table hardening was separately checked.
Fresh current pipeline smoke remains required. Read-only default-state EROFS
failures and earlier copied-runtime/typing/path/style failures remain separate
truthful certificates; isolated ownedrw scratch changes no production behavior.
24 HH output immutability certificate is inspected. Independently checked130
numbered actual target and sanctioned publication terminals all0, actual repair
exit0 and279-entry post-parent audit with zero stale/missing edges. No loader-only
success substitutes for those real kernel builds; no live builder remains.

### Acceptance disposition

Full acceptance pipeline is DORMANT with owner=null; no ordinary/current complete
original focused/broad/pinned smoke/all3 extended/static/hash terminal is inferred.
Source fixes L1/L2 require a separate implementation then independent rereview
and bounded actual interruption/live-tail regressions. Then root must run all
fresh full gates and obtain exact counted completions/final source hashes/cleanup
plus actual pipeline0 before acceptance or either landing commit. Earlier J/K
passes remain historical. macOS remains explicitly unverified per plan12.3/
TASK30; no unstated waiver, new kernel API trigger, commit or PROGRESS mutation.


## Independent M atomic reap/group retirement rereview — 2026-09-15

**SOURCE APPROVED. No remaining actionable issue found. Acceptance PENDING.**
Separate bounded review after M implementation FINAL. Reviewed shared signed
poll/drain/group cleanup and all affected base/named/process/killed/nested
callers, actual strong regressions and extraction/calls, current HANDOFF/FIXES/
canonical/private state, full frozen inputs, dynamic observer/launch/guards and
actual terminal evidence. No main/private guard edits, runtime helper, global
build, prover, long gate, commit or PROGRESS mutation was performed.

### L and root regression issue closure

L1 CLOSED: poll_child defers interruptions only across NONBLOCKING waitpid_nh
and raw receipt callback. The callback installs the irreversible reap receipt
before attributes restore; drain_child sleeps/deadline polls outside that mask.
Every previously listed main base/named/process/killed and nested return-before-
stamp path now uses the shared API. Blocking exceptional fallbacks have bounded
interruptible drains; no blocking wait, registry I/O, signal, group wait or output
removal was introduced into the receipt mask. Named callers now preserve exact
exit status in their receipt cell, so an interrupted caller can finish cleanup
without reconstructing an ECHILD status. Existing original deadlines/predicates
remain intact.

L2 CLOSED: named cleanup uses common retire_group regardless of whether the
leader receipt is already installed. It drives surviving group members through
original100ms TERM grace, actual KILL when needed, bounded mandatory leader
drain and complete group disappearance, then releases exact output. Leader
receipt and full group retirement are independent. Its member poll is outside
the receipt mask. Original process-control TERM-resistant leader/SIGKILL receipts,
history/idempotence, exact(pid,status-ref) output mapping and early retirement
before successor forks remain preserved. No speculative extra PID issue remains.

Root's weak-regression finding CLOSED: the final pending-reap regression enables
public interrupts in the caller; this is NOT an enclosing interruption mask.
Inside poll_child's callback AFTER a real OS reap, it verifies that the helper's
own attributes are no_interrupts, queues Thread.interrupt(self) BEFORE the raw
receipt assignment, then proves caller interruption and exact EXIT9 preserved.
Cleanup runs twice and exact output disappears. Removing only the helper mask
would expose interruption before the stamp, so the regression targets the actual
ownership protection. Earlier outer-masked reap1/initial proof is explicitly
historical weak evidence, not final closure.

The live-tail regression uses a real native EXIT7 leader whose status is already
reaped, plus a direct same-PG TERM-resistant native child member. It verifies the
member is live before cleanup, calls the SAME common retire_group used by named
cleanup, reaps that member while driving the group, and asserts actual member
SIGKILL, original leader EXIT7, TERM survival/escalation, full tree absence and
idempotent finalization. This is an actual resource/barrier proof, not a mirrored
state assertion.

K1/K2 remain CLOSED: dynamic birth-tagged observer and persistent external orphan
registry/schema/missing-log support are unchanged apart from M paths; signed
parent-owned child outputs allocate beforefork, borrow only after actual repo
loaders, survive exec/uncatchable death and are removed after full group reap.
Native child exec-failure exit1 and parent PID guards remain. Original1–7/R1–4/
F1/F2/V1–6/W1–6/H1/J all remain CLOSED with unchanged production source. All100
predecessor callables retain references; main declarations remain top-level,
original predicates and full original focused baseline83 remain plus meaningful
new assertions. Genuine named learn/restart/full-vector identity proof and all3
child completion markers/parent aggregate are required in the complete driver;
bounded review-only selector does not substitute for those two other named bodies.
Routine4 and all3 extended10/1/1 exact completion counters remain.

### Source/certificate evidence

Independently compared all17 source hashes, EVERY frozen private setup file and
full focused SHA with `/tmp/task19-m-fix/source-manifest-final.json`, SHA256
`9ebb8263ed73a1386efb7499836e2b3302db8b6e8ff43c189b38c71e9c126e1f`.
Only four files changed since L (remaining13 exactly match the previous matrix):

- selftest.sml: `1284c221971b439142d22b7a2c7e5df851b564b6e5aabca6e66e47b0c455454f`
- learning-process.sml: `faddffc6fb886accb382d66aa4d815465c7c63a30232a118e8662d235719b5ba`
- hhSelftestDirectory.sig: `652b8b65b89a73499094b98bab06921a7ba8592901609d55918e616e3c3400bb`
- hhSelftestDirectory.sml: `9ed80760d992cdac221823fa3d67a2fd948d6ea35b911f34f24114686e2d018d`

Full current focused SHA256:
`3f87216390dcdc47833b36fd42eb6d359c8220ab163bf7f248986d405a34f974`.
Session/Store/Assemble J runtime signatures/sources, strict inventory, genuine
sealed fixture/bootstrap and extended script are independently unchanged.
Current source/private/certificate/callable/state audit actual0; bash -n of all
continuation scripts0, h4pedant0 and git diff --check0. No broad/global build
artifact writes occurred during these checks.

Independently read and hashed actual settled typecheck0/4.09s, STRONG reap0/4.32s/
5 checks, killed0/14.08s/6 checks, nested0/47.55s and parent, original runtime0/
24.67s and cleanup, observer0 plus short aggregate/static0. Settled log hashes:

- typecheck: `5ba4c6785e8b76b083c30f2e89fa12790b3fed7dfd5d0a5973b107d48b9eccfb`
- strong reap: `6ad65ecbfddc836d2f803960a21a64bcd04b57ddb5daca10719290f3aa0bda2d`
- killed: `61a3f629fa726e588fbfa2a94f9058875e78ceb40ce6470e55fa2f106630a68f`
- nested: `e3955ecd2d65f02f109c8239c22878da170c8dece97d77dfbfea0ac47bccc63a`
- runtime: `38ceb38d004094d5864f0cdc0f635b36c6bb7e3604b13635e5ec795a8481bbe8`
- observer: `8a145ebf73014292e952ac5ec573a1a0180abecbb3b3588102a1a39c7c264b32`

Final-reaping.json actual0 owner118063/start198993360/session30668 was checked
against /proc. Independent read-only terminal checks prove owner absent, ALL35
declared child output paths absent, every original registered helper birth absent,
and ALL17 distinct final/registered PGs empty. Those checks exited0. No extra
runtime helper/group was spawned by this review; inspected parent runtime proofs
are not misreported as newly independently rerun probes.

Prior real pinned L smoke natural0/169.79s,16 kernel reconstructions/cache/soundness,
and130 real kernel prerequisite target/publication terminals0 plus279-theory
parent audit0 remain preserved certificate evidence. Final current full smoke
still must repeat; old successes are not silently promoted to M gates. Earlier
failed/weak/intermediate receipts retain truthful source/scope dispositions.

### Pending acceptance and root launch

Private launch is dormant by default; explicit --start checks frozen inputs,
creates fresh owned session/group/log and records exact birth/PG. Dynamic observer
supports current canonical schema and dormant/not-started logs, persistent
birth-tagged descendants/helper groups, narrow action/control selectors and
terminal interrupted-without-exit phase truth. Full pipeline uses guard checks
before every stage, unique fresh phase logs/status/timestamps and actual pipeline
EXIT certificate. Owned writable state/scratch preserves all real smoke predicates.

At review completion M acceptance is DORMANT, owner=null; root may start the
approved continuation with `launch.py --start` and own its live monitoring/waits.
Acceptance still requires ALL fresh ordinary, COMPLETE original focused including
all3 named children/parent aggregate, explicit upto-parallel broad, pinned3 hash/
version/real smoke, all3 counted extended partitions, final static/source hashes/
complete cleanup and actual pipeline0. Source approval alone does not prove those
unrun gates. macOS remains explicitly unverified per plan12.3/TASK30, without an
unstated waiver or new kernel API trigger. No commit/PROGRESS completion edit.


Postscript: bounded source glance at root's newly prepared unfrozen
root-gate-monitor.py (not launched during review) found no acceptance or cleanup
issue. It samples the reviewed observer, records phase/readers, rejects observer
failure, absent pipeline terminal or remaining group/readers, then hashes actual
phase logs and exits with actual pipeline status. It neither signals/restarts
nor treats launcher0 as pipeline0. Optional reader CPU telemetry uses get() and
may be null if snapshot lacks that field; this has no acceptance implication.
Monitor source SHA256: `a07b9b5a51472b32514de16c8f49d2c73d137f7cc0d533f7b89774bf8714e1e3`.
Its preparation/compile0 is not a runtime certificate. Main/frozen private
manifest is unchanged and full gate acceptance remains pending.


## Independent N immutable fixture input rereview — 2026-09-16

**SOURCE APPROVED. No remaining actionable issue found. Acceptance PENDING.**
Separate bounded review after N implementation FINAL. Reviewed every fixture-root
edit, affected entire original declarations, full driver/guard/observer/launch
and writable HH wrapper parity, current HANDOFF/FIXES/run-state/manifest, actual
ordinary/typecheck/static/output and terminal receipts. No runtime probe, global
Holmake/build/SIGOBJ mutation, source/private guard edit, commit or PROGRESS action
was performed; all read-only/source/style verification commands exited0.

Only selftest.sml differs from the approved M17 map. New top-level fixture root
binds the real repository test-data BEFORE the output cwd changes. All14 original
fixture sites retain the same filenames and parser/executable/golden/journal/
anchor behavior, now rooted absolutely. runner-print-e.sh resolves recordings
beside its absolute executable, and runner-forking-sleeper.sh has no fixture read.
HOLDIR inputs remain absolute and .hol/objs exports intentionally remain output-
relative. No copied fixture, symlink, fabricated output or predicate waiver.

Independent EXACT whole-file parity proof: removing the new root declaration,
restoring only the seven fixture-containing declarations' path expressions and
schedule_fixture_dir from their original source reconstructs the entire M
selftest SHA256 `1284c221971b439142d22b7a2c7e5df851b564b6e5aabca6e66e47b0c455454f`.
The inspected declaration diffs contain ONLY fixture path roots/formatting;
every original assertion and the complete remaining source are unchanged.
Removing only the root prefix from N's FULL focused driver reproduces M's exact
focused SHA256 `3f87216390dcdc47833b36fd42eb6d359c8220ab163bf7f248986d405a34f974`.
Thus original83 focused baseline, all M additions/strong reap/native tail/KILL
assertions, all3 genuine named child bodies/markers and parent cleanup are intact.
Independently counted100 predecessor callables retain references. Exact ordinary4
and extended10/1/1 completion counts remain. Original/R/F/V/W/H/J/K/L/M source
findings remain CLOSED, including L1/L2 and root's strong-proof requirement;
production runtime/strict inventory/genuine sealed user fixture/bootstrap unchanged.

All17 source and EVERY frozen private setup hash independently match current
manifest `/tmp/task19-n-fix/source-manifest-final.json`, SHA256
`211c4a6907456f2165103e77da5540722e73d0ffdc53691b7eaae5b54cdd0cf7`.
Only changed source SHA256:
selftest.sml `448dafd076337be9c336193c69563d0bc87e6f75a906791a4f9af907843646f9`;
remaining16 hashes are exactly the approved M map. Current focused SHA256:
`28dff89a0782e417130fb68c4b45a9cce4c9a3358ada0e3a16f1759f057e4e87`.

Independently read/hash-verified actual selected original declarations typecheck0/
3.33s and FULL original ordinary0/511.33s/436 ANSI-stripped green OK markers,
including both original terminal cancellation/fresh-owner checks and completion4.
Routine log SHA256 `3c42614e6ff50134e178f6d18e4a06b1dd1cebb1b46ea3e1c7c9f8ec3b2a98e5`.
Current strict inventory terminal0 reports279 built theories/zero stale or missing
parent edges. All24 HH output map entries before/after are exactly equal.
Pedant/diff/shell actual0 certificates and independent fresh style/shell checks
pass. These are actual ordinary evidence, not substitutes for current full
focused/smoke/extended bodies. Prior M pipeline actual1/fixture ENOENT remains
truthful historical evidence; no later gate had begun and all readers retired.

Final-reaping.json actual0 owner120857/start199063845 was independently checked:
owner absent, complete PG120857 empty, declared short/continuation helper/output
receipts contain no surviving path. No new runtime helper/group was spawned by
this review; inspected ordinary runtime is not claimed as an independent rerun.
Short launcher0 is correctly distinguished from actual short-pipeline0 disk
certificate. Kernel prerequisite130 real target/publication0/279-parent audit0
and earlier real pinned L16/16 reconstruction/cache/soundness0 remain historical
certificates; fresh current smoke still must run.

New N root monitor is exactly the approved M monitor with ONLY static base M→N;
SHA256 `4ef926fcc51ef7eea641d7cdcdec4e90c13a58e57e6119beca7f5b702f7de950`.
It records actual pipeline/phase receipts and hashes, rejects missing terminal/
remaining groups, does not signal/restart or infer pipeline0 from launcher0;
optional CPU may be null. It is unfrozen preparation, not a live gate certificate.
Dynamic frozen observer/schema/orphan identity handling and owned writable HH
state/scratch wrappers remain sound.

Current acceptance pipeline is DORMANT with owner=null; root may now launch the
approved N continuation and own its monitoring. ALL fresh full ordinary/complete
original focused(all3 named children+parent)/explicit upto-parallel broad/pinned3
hash+version+real smoke/all3 counted extended/static/final hashes/complete cleanup
and actual pipeline0 remain required before acceptance and either landing commit.
No pending gate is labelled passed. macOS remains explicitly unverified under
plan12.3/TASK30; no waiver, new kernel API trigger or PROGRESS completion edit.


## Independent O inventory shim and focused reuse review — 2026-09-16

**SOURCE APPROVED; narrowly scoped N focused-certificate reuse APPROVED.
No actionable issue found. Full acceptance PENDING.** Separate bounded source
review after implementation FINAL/all readers gone. Reviewed complete inventory
delta, signed owner/unchanged runtime contract, exact approved N source archive,
reused focused declaration/call/fixture/private closure and immutable terminal
receipt, actual audit implementation, current HANDOFF/FIXES/run-state/manifest,
shim short proof, continuation/observer/guards/writable wrappers. No build/test
reader, main/private source write, long gate, commit or PROGRESS action occurred.

### Source scope and correctness

Independent whole-file equality: replace ONLY current test_hhTheoryInventory
span with its archived approved N declaration and the entire resulting file is
exactly the approved N source, SHA256
`448dafd076337be9c336193c69563d0bc87e6f75a906791a4f9af907843646f9`.
The sole delta creates a genuine executable shim in the existing fixture root,
safely quotes actual repository and HOL paths, cd's the child to real HH modules
then execs actual bin/hol with unchanged double-quoted "$@" and native exit.
All certification calls share it. Argv chmod is explicit; parent retains output
isolation and every original positive/negative artifact/probe predicate/time limit.
No production inventory relaxation, fabricated status/import/revision, test
omission or namespace hiding. Other16 sources remain exactly approved N/M/J.
All Original/R/F/V/W/H/J/K/L/M/N source findings remain CLOSED, including strong
real-reap/no-caller-mask and real already-reaped-leader/live-PG-member cleanup.
Independently audited100 predecessor callable references; count4/10/1/1 retained.

### Independent focused reuse audit

Executed ONLY the read-only Python certificate audit, actual exit0; no new HOL
runtime/test reader was launched. Independently verified baseline17 against N
manifest, current other16 hashes, N private setup/selected driver and genuine
fixture revision, exact46 shared function declarations against current source,
and that inventory declaration is absent from that complete focused driver.
Whole-file reconstruction also proves no other main declaration/call changed.
Thus the actual executed focused closure is unchanged, including original83
baseline plus additional checks, all3 genuine named bodies/markers, full model/
identity restart, original7 process predicates, native SIGKILL, strong atomic reap
and entire parent cleanup. This justifies ONLY this certificate reuse; any changed
selected/dependency/fixture source invalidates it.

Reused runtime is the ACTUAL N focused0/3462.24s/98 cleaned OK checks (73 colored
parent and25 plain child), selected driver SHA256
`28dff89a0782e417130fb68c4b45a9cce4c9a3358ada0e3a16f1759f057e4e87`,
immutable log SHA256
`735bd256825cdab14f5038a569a4a2def8a14b73b25509210221c1ed5549cc16`.
Its immutable N terminal certificate records focused actual0 while overall N
pipeline is actual1 from later broad inventory setup; this is not conflated.
O audit0 links that receipt and labels itself NOT new runtime execution. No O
focused.exit/runtime log is manufactured. Fresh extended TASK19 still executes
its whole current main-source partition again as required.

Observer's absent local O focused.log produces focused_OK=null, which truthfully
means no new local focused runtime; it must not be interpreted as failed/missing
approved proof. Canonical focused_certificate_reuse preserves the linked N98/0
receipt separately; actual O focused-certificate-audit phase log/exit will persist
that distinction in terminal metadata. No misleading state defect found.

### Actual evidence and pending gates

All17 current and EVERY frozen private/archive/certificate file match current
manifest SHA256 `abecf277bc72cab66bee62182c52d14252edc2e28893eb982e3663fcbeece8ad`.
Only changed source selftest.sml SHA256
`2750f79dbe850e4ab09e2b441b35ca57509612c6309dd1fd5a576743dbf04ee7`;
other16 hashes exactly as approved N. Independent source/hash/certificate/callable/
whole-file/audit/terminal/state command actual0. Independent bash -n of continuation,
h4pedant and git diff --check0. No runtime helper/group was spawned by this review;
read-only audit0 is not a fresh focused pass.

Inspected/hash-verified attempt2 genuine typecheck0/4.99s and exact12 original
inventory predicates+isolated parent cleanup0/39.03s, log SHA256
`f4e0bd98b6fdb7c26d88f252f53b0d6f6baf771550bcb7625ed7bb792ef8ffd1`.
Current actual partial condition independently exists: SIGOBJ hhTheoryInventory.ui
absent, real local HH loader present. Short typecheck log SHA256
`272c846e5934450a1f114d461036977514d9616a32544f5ca7437ceee218540f`.
Attempt1 private missing genuine listTheory1 remains failed separate evidence;
it is not product failure or substituted final success. Exact failed-tree
archive/cleanup and24 unchanged HH outputs are retained in final certificates.
Final owner136614/start199585601/session8841 actual0/reaped/absent and whole
PG136614 empty were independently checked against /proc and final-reaping.json.
No source/test reader remains; none was launched by this reviewer.

O acceptance remains DORMANT owner=null. Root may start the reviewed continuation:
fresh inventory/full ordinary -> EXPLICIT focused-certificate-audit referencing
approved actual N runtime -> mandatory explicit upto-parallel broad -> current
pinned3 hash/version/real smoke -> ALL3 exact10/1/1 extended partitions -> static/
final source hashes/full ownership cleanup/actual pipeline0. Every remaining gate
must be actual/fresh; the scoped unchanged runtime receipt is the sole approved
reuse. Source approval/audit0 does not claim ordinary/broad/smoke/extended pass.
Prior130 kernel/publication0/279 coherent audit0 and prior L real16/16 pinned smoke
remain historical receipts, not replacements for required current gates. macOS
explicitly unverified per plan12.3/TASK30; no waiver or PROGRESS completion edit.

## 2026-09-16 P independent review: approved source and scoped certificates; acceptance pending

Current authority: `/tmp/task19-p-fix/run-state.json`; remaining continuation is
DORMANT, owner=null, actual_exit=null, no launch receipt. No actionable issue
found. P changes only private orchestration. All17 main files match approved O
exactly, including mtimes in the manifest; genuine generated fixture3 and EVERY
96 frozen private/archive/certificate/binary input match their recorded hashes.
Manifest SHA256 `c0075b361de57006047528f9b87b556245c882515d11d52f81ddfb6bfd300e0f`.

Reviewed launcher, prepare_registry, preflight SML/Holmakefile, short/remaining
pipelines, frozen guard, prior-certificate audit, observer/canonical state and
final-reaping. Launcher validates telemetry before spawning; pipeline repeats
setup and actual signed allocate/publish/release/parent-finish before corpus.
Owned real directory is checked with lstat, UID/private mode and unique writable
probe; existing receipts are retained. Actual current directory is real owned0700.
Early preflight uses the real signed utility and verifies its actual published
receipt, retired receipt, child path removal and parent output removal. No runtime
ownership weakening, fabricated child receipt, timeout/predicate/count relaxation
or production change. Native failed allocation already removes its output before
any fork; original O failure is correctly classified as absent private telemetry.

Scoped reuse APPROVED: exact current O17/source/private/genuine dependency closure
and pinned binary+pin-table identities match original certificates. Independently
read/hash-checked O terminal certificate overall1/allgroupsgone and actual disk
exits/logs: ordinary0/515.07s, explicit upto-parallel broad0/521.53s, pinned
versions/build0, actual16/16 reconstructed pinned smoke0/170.33s. Log SHA256s:
ordinary `a832920d12a0d622902b88a1d6a61381e10031f057bc67f9e198f0b747a2cd61`,
broad `1f9203162cf2cc7c3e8d4d89a867c8ad9fcb31a01c5b477adb2ad83ef83c1894`,
smoke `7dc738db9cf232575a10e9e25910b4ffdff22021ea3b33ea6bed34889122e7bb`.
Approved exact N focused actual0/3462.24s/98 remains linked via the prior reviewed
whole-file/46-shared-declaration reconstruction and selected driver hash
`28dff89a0782e417130fb68c4b45a9cce4c9a3358ada0e3a16f1759f057e4e87`;
its log hash remains `735bd256825cdab14f5038a569a4a2def8a14b73b25509210221c1ed5549cc16`.
Read-only audit-prior-certificates independently returned actual0, never a fresh
runtime proof. No .exit/pass fabricated for reused gates. O overall1/extended1
and exact ENOENT log remain immutable failed evidence; no incomplete partition
receives credit. Canonical state separately retains real prior runtime receipts
and pending current phases; observer local focused_OK=null is truthful.

Prior closure matrix: original F1/F2/V1–V6/W1–W6/H1, setup, J election/join/cleanup,
K1 observer/K2 output ownership, L1 receipt/L2 full-group retirement and stronger M
reap regression, N absolute fixtures and O inventory loader remain CLOSED by
unchanged approved source and exact executed proof closure. All100 predecessor
callables, original83 selected baseline plus added assertions, all3 genuine named
children+parent, original routine4 and extended10/1/1 counters remain unchanged.
No Task20/21 heaps, Task23 integration, producer/tuning or kernel scope added.

Actual bounded certificates inspected: build0, real preflight0/0.14s/2 checks
(log `ef600f4908eaa76e43cb2ec02588e68c30be94ebd9d10943c92248319e28cc95`),
prior audit0 and short pipeline/session0. Owner191777/start199947445 absent;
complete PG191777 and old O PG138677 empty independently scanned. Retired signed
receipt191833/start199947487 records child output removed; actual child AND
parent `/tmp/MLTEMPDMWtKg-hh-selftest-output` are absent. Final-reaping records all
24 HH built artifacts hash-identical and no owned processes; no helper/test/build
reader was spawned by this review. Read-only certificate/hash audits, frozen
guard, bash -n, h4pedant and git diff --check actual0. Initial auxiliary reads
corrected fixture .hol/objs path and certificate key assumptions; their own
KeyError/ENOENT were not runtime failures or passing evidence. Monitor equals
reviewed O exactly except baseP, SHA256
`97aac5497fc4bee28fbc23a6ee7215eaea2a2eaf895c9c8b4aefa76fa52b0562`; dormant.

Acceptance STILL PENDING. Root may launch reviewed remaining continuation:
telemetry setup/build/preflight -> explicit unchanged prior-certificate audit ->
FRESH ENTIRE maintained extended-selftest ALL3 partitions with exact10/1/1 and
actual completion/exit0 -> strict inventory/style/diff/syntax/final guard ->
actual pipeline0 and full birth/PG/output cleanup. O failed Phase4 partition is
not reused. Source approval and audited completed receipts do not approve TASK19
completion. macOS remains explicitly unverified under plan12.3/TASK30; no waiver,
commit or PROGRESS completion edit.

Current17 source SHA256s (identical approved O):

```
d67979d19979985677c12da02427d57ed0a00630be68dc70876b3206975a4217  Holmakefile
e3b22055bcb36827ce6aa3113a30027aaa4100f4599de76da00736e8995c3689  README
0ab433d2bca954e4da14a034d5108693555c1d657fd5b086461c6def50c7d12a  hhLearnSession.sml
f1b2e5a1da102b90d47a4524133d8e0accc8e3812bbefd1524a1556e401865e3  hhLearnSession.sig
03b41581788108e42c8074aec457a8ccd782e6aa1dd02d11c9b4f337ce56e83f  hhLearnStore.sml
68217edcbb5f96a8d313ae1cdfb31dffe1c1bf0080614f176162b03d1cd41282  hhLearnStore.sig
d52d37b37411083c2f2ba529a3d395a5ebeb80671c2492aa5a87cc4dd69672f5  hhLearnAssemble.sml
5cffe4ce9b928d1a5df1b9e75bddb57ca6e963604184e26127cdf66d7494419b  hhLearnAssemble.sig
2750f79dbe850e4ab09e2b441b35ca57509612c6309dd1fd5a576743dbf04ee7  selftest.sml
faddffc6fb886accb382d66aa4d815465c7c63a30232a118e8662d235719b5ba  learning-process.sml
d035e116f438a65df3de505102b125bb9de579317d2a8d7e282687e926ff1677  extended-selftest
7ff03e7a0c474bade026f5fcff3d28eacd67ea313a6a1fa0161361aa1923700d  learning-fixtures/Holmakefile
37aab7cbce6646eb0832bbc242844dfb1c3eed976940076695fedb7d7fb3cef8  learning-fixtures/hhLearnUserRestartFixtureScript.sml
c39637a2a66f7b8e259e619a56657e031a9b255ffb4d868f12a6e2c7c9e64f32  learning-user-bootstrap.sml
83134fc1a45dd47d4c5dca2641f159fcf62e731ed0698a0c762a722ed6da3bc8  base-process.sml
652b8b65b89a73499094b98bab06921a7ba8592901609d55918e616e3c3400bb  hhSelftestDirectory.sig
9ed80760d992cdac221823fa3d67a2fd948d6ea35b911f34f24114686e2d018d  hhSelftestDirectory.sml
```

## 2026-09-16 final acceptance record

The independently approved P implementation and scoped prior certificates were
followed by the required fresh whole maintained harness. Owner
193399/start 199978025 exited 0. The extended log has one completion marker for
each of phase4, task18, and task19 and 721 `OK` assertions; SHA256
`67e261abd4e4db1ee9eac0abc0f5fc2609833bd657e4da810792182c9e8bcd78`.
Inventory coherence, h4pedant, whitespace, shell syntax, and the final frozen
source guard also exited 0. Root independently verified all 17 source hashes,
every TASK19 acceptance assertion, the linked focused/ordinary/broad/kernel
smoke certificates, and complete process-group retirement. The terminal
certificate SHA256 is
`eac5efd58ae5b6ab9f46d07442ad2ad3ee4df721609a641939f6fc4d93fa4afd`.

No valid review issue remains. TASK19 is approved complete and landed as main
commit `a12e95072`.
