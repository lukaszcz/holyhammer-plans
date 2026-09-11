# TASK_18 — validated review findings and Sol disposition

No commit was performed. `PROGRESS.md` was not edited.

## Seventh independent rereview — FIFO finding fixed and gates green

The finding was valid: waiting for a FIFO descriptor count did not prove that
production had attempted a read, and interrupting a thread blocked inside the
Basis readiness wait was not a deterministic cancellation boundary.

1. **A real read attempt is now authoritative.** State descriptors open with
   `O_NONBLOCK`. Regular descriptors are identified by `fstat`, have the flag
   cleared, and retain the same locked seek/read/replay/append path. Nonregular
   descriptors use libc `read`, because Poly/ML's Basis `readVec` otherwise
   waits for readiness before issuing the syscall. A retry is reported only
   after actual `EAGAIN`/`EWOULDBLOCK`; retries are bounded.
2. **The test barrier is exact.** The narrow writer observer is invoked after
   the real would-block syscall and immediately before a cancellable retry
   checkpoint. The test waits at that barrier, sets the production cancellation
   callback, then releases the barrier. It does not infer progress from
   `/proc`, thread liveness, sleeps, or scheduler timing. `strace` separately
   confirmed `read(...)= -1 EAGAIN`.
3. **Durability and cleanup are proved.** The result must be the exact empty
   cancelled pending request. Instrumented production writer operations prove
   no writes/syncs occurred and one file-lock cycle was balanced. The mutex is
   necessarily released because the same writer immediately commits again.
   FIFO closure is checked by an `O_NONBLOCK|O_WRONLY` open receiving `ENXIO`.
   After replacing the FIFO, the same writer opens a regular state journal,
   completes durably, replays cleanly at epoch/sequence zero, and balances the
   second lock cycle. Cancellation polling still ends at the original first
   irreversible write boundary.
4. **Production defects found by complete validation were fixed.** Session no
   longer reuses a full prepared batch after cancellation removes only part of
   it, and promoted queued work carries the compatible sealed destination into
   validation/materialization rather than retaining an obsolete open source.

The complete HolyHammer harness exits zero with 1982 `OK` assertions and no
`FAILED` assertion in 14549.91 seconds. The subsequently ordered
`bin/build -t --seq=tools/sequences/upto-parallel` gate exits zero, reports
`src/holyhammer/selftest.log (237m) OK`, and ends `Hol built successfully` in
14551.44 seconds. `h4pedant`, `git diff --check`, and explicit changed-source
tab/trailing-whitespace checks pass. Exact commands, hashes, cleanup, and the
single fixed pre-rerun line-length failure are recorded in `HANDOFF_18.md`.

## Sixth independent rereview — both findings fixed

1. **Complete Data callback contract.** Checked subject consistency/equality,
   goal/fact/scope identity comparison, witness sorting/deduplication, recursive
   canonical parsing and validation, revision graph reconstruction/search,
   decoder field checks, hashes and final exact codec comparisons now use the
   callback. Checked scope/fact/goal decoding uses checked constructors rather
   than the five legacy fallbacks named by the review. Compatibility/scope/
   variant application is callback-aware, evidence active filtering carries
   original and accepted counts, and Session builds named Store operations
   under the live-ticket callback. Base, Store replay, Assemble and Learn use
   the checked projection/comparison paths. Regressions cover the named worker
   boundary, Astra's multi-megabyte subject, and nested journal decode/merge.
2. **Coherent regular/FIFO journal reading.** Store uses `fstat` and only seeks
   regular state descriptors. A nonseekable FIFO reaches the real blocking
   `readVec`; the test synchronizes on its sole open descriptor plus absent
   result before interrupting. It then requires exact cancelled `NotDurable`,
   descriptor/lock cleanup, no write or sync before interruption, and normal
   writer reuse. No liveness guard masks a dead worker, and the irreversible
   first-write boundary remains truthful.

The reduced Store harness and both focused new production regressions pass.
HolyHammer compilation, `h4pedant`, and `git diff --check` pass. The complete
24GB HolyHammer run passed every reached assertion but hit its 40-minute
external timeout in the earlier Base group before Task18. It is not claimed as
passing, so the conditionally ordered broad gate was not run. Exact commands
and blocker details are in `HANDOFF_18.md`.

## Fifth independent rereview — all three findings fixed

1. **Live Session projection checkpoint.** `prepare_work` now creates one
   live-ticket checkpoint and threads it through named and anonymous human
   projection, goal/saved identity, feature capture, dependency evidence,
   witnesses, documents, proofs, observations, compatibility, and projection
   framing. Cancellation inside a 20,000-assumption projection stops before
   model construction or durable commit.
2. **No input-sized callback gaps.** JSON finalization and printing, raw-term
   fingerprints, Data identity/construction/comparison/codec work, Base
   validation, Cache key/path/encoding, Assemble identity hashing, Learn
   projection, inventory sorting, and Store replay now use checked traversal,
   comparison, concatenation, encoding, and hashing. APIs check at entry,
   bounded units, and before successful return. Final-callback-pending tests
   cover JSON and the production feature/Data/Cache projection chain.
3. **Correct Store write boundary.** A commit continues cancellation polling
   after lock acquisition through reversible read, replay, deduplication,
   transaction construction, and a final check immediately before the first
   write. Pre-write cancellation returns the exact request as cancelled
   `NotDurable`; after the first write, polling stops and write/sync completion
   is truthfully reported durable. Store tests cover both sides, and Session
   tests cover pre-model cancellation and postcommit receipt preservation.

Portable JSON and machine-learning selftests pass. Focused production-module
runs pass the bounded/final-return callback group and the live human-projection
regression. The full HolyHammer run repeatedly passed through all Store
boundary assertions, then hit the pre-existing Poly/ML `Thread does not exist`
loader failure immediately after the real abrupt-child test; a run omitting
that child-only Store group advanced for 30 minutes through 651 assertions
before its external timeout. The required broad gate reached HolyHammer and
failed at the same post-crash Poly/ML condition after 786 seconds. Formatting
and diff checks pass.

## Fourth independent rereview — remaining P1 fixed

The bounded-cancellation finding was valid. Its concrete blind intervals are
now closed:

1. **Portable JSON and Data.** `JSONParser` and `JSONPrinter` expose
   checkpoint-aware parse/build/print entry points. Data uses them at entry,
   through nested record construction, canonicalization and hashing, and while
   constructing output. Existing APIs are no-op wrappers. A callback already
   pending before malformed multi-MiB input escapes before parsing, and valid
   parsing/output can be stopped at a strict interior callback.
2. **Validated cache publication.** Cache serialization is checkpoint-aware;
   `hhPosixFS` creates directories and writes temporary files in checked chunks;
   the written artifact is checked with callback-aware probes. A final
   checkpoint occurs immediately before atomic rename. Rename/sync form the
   irreversible boundary and deliberately have no later cancellation callback,
   so success cannot lie about a completed publication.
3. **Feature, Base and inventory work.** `mlFeature` carries a fixed-quantum
   checkpoint through terms, types, binders and feature extraction. Base uses
   it and checked dependency/alias work. Runtime inventory capture is likewise
   callback-aware and is used by Base capture/load.
4. **Store, Assemble, Session and Learn.** Journal reads, frame/hash/payload
   validation, operation decode and evidence application are callback-aware.
   Callback exceptions retain identity. Assemble committed reads and identity
   construction, Session validation/materialization, and Learn's nested
   alias/witness/premise work use these checked APIs.
5. **Regressions.** Landed tests cover cancellation pending at malformed codec
   entry, strict-interior valid parsing/output, a 20,000-assumption feature
   walk, 500-frame journal replay, nested Data/Cache traversals, and the exact
   after-conversion/before-publication boundary. The pre-existing shared-load
   isolation test was made scheduler-independent by durably seeding before
   holding the actual valid/malformed shared batch.

Portable JSON, portableML, machine-learning, and generated HolyHammer focused
selftests passed. The focused HolyHammer process passed all nine new assertions
and shared-load isolation. HolyHammer compilation, `git diff --check`, and
`h4pedant` over all affected directories passed. No broad/full gate was run in
this round; exact commands and scope are in `HANDOFF_18.md`.

## Third independent rereview — four validated findings fixed

1. **Request-specific shared materialization isolation.** Newly prepared
   requests are validated sequentially against the previously accepted exact
   units. Each request owns its validation exception and only malformed work is
   failed; successful neighbors continue into the bounded shared materialized
   batch. When no new request validates, an older prepared batch is restored
   directly rather than subjected to the failing materialization boundary a
   second time. The regression holds seed materialization, queues valid and
   foreign-theory requests together, and proves two exact durable observations,
   sequence 2, two committed tickets, and only the malformed ticket failed.
2. **Genuinely bounded callback-aware corpus work.** Data construction, merge,
   validation and codecs; Base artifact/manifest I/O and extraction; Cache
   conversion, nested serialization, restore and publication; Assemble source,
   delta, key and model work; and learner list/vector/array/dictionary passes
   now use checkpoint-aware traversals. This includes stable sort/dedup,
   reverse/append/concat/zip, nested rows, vector/array initialization/copy,
   dictionary folds, and chunked file collection/materialization. Regressions
   measure complete Data construction/merge and Cache conversion/decode passes,
   cancel at a strict interior callback, and require immediate exact escape.
3. **Callback exception provenance across fallbacks.** Base, Cache and Assemble
   tag callback failures privately while crossing malformed-artifact and
   cache-rebuild handlers, then rethrow the original public exception. A
   callback can no longer be reported as a rejected artifact, trigger fallback
   extraction/rebuild, or become `CacheFailure`. The Base regression performs
   a one-shot interior cancellation and then proves the unchanged artifact is
   still a hit with no miss or re-extraction; the existing cache-restore
   regression still proves `AssembledHit` after cancellation.
4. **Materialization retry deadline in both worker branches.** The spare-capacity
   branch now gates new arrivals on `materialize_retry_at` just like the
   no-capacity branch. A controlled real journal-path failure with 30-second
   backoff produces one diagnostic that stays unchanged for three seconds;
   older prepared work remains memory-only and the arrival queued. After repair,
   explicit flush commits both tickets at exact journal sequence 2.

Focused Holmake builds, the eight new assertions, neighboring Task18 worker
regressions, `h4pedant`, explicit whitespace checks and `git diff --check` all
passed. `bin/build -t --seq=tools/sequences/upto-parallel` was attempted twice:
the first exposed a now-fixed read-only store-handle directory side effect; the
second passed all reached assertions but ended nonzero when two concurrent Base
fixture child processes exhausted Poly/ML store. Exact commands, hashes and the
resource-failure disclosure are in `HANDOFF_18.md`.

## Second independent rereview — four validated findings fixed

1. **Per-record provisional promotion.** `Recomputed` now retains exact
   unchanged relationships as well as whole-theory changed/unresolved
   diagnostics. Promotion consumes those exact relationships, so an unchanged,
   fresh provisional binding promotes even when later unrelated bindings were
   added before export. Matching remains unique and checks Task17 statement,
   dependency, owner and freshness metadata. The named-worker regression now
   saves `later_unrelated_fact` before export.
2. **Per-request preparation isolation.** Each queued request is captured under
   its own exception result. Nonretryable malformed requests fail only their
   ticket; retryable failures requeue only their immutable request and preserve
   retry timing. Deferred, failed, cancelled and successful neighbors are
   separated before bounded materialization, and latest selection ownership is
   recomputed. The mixed regression proves exact seed/good observations are
   durable and the foreign malformed observation is absent.
3. **Coherent fixed persistence ownership.** Assemble store handles and Store
   writers expose the same canonical `{root, store_id}` contract. Writer
   identity reflects an already adopted/existing journal identity. Worker
   startup rejects canonical-root, configured-ID and adopted-ID disagreement
   before allocating or launching the worker.
4. **Complete bounded callbacks.** Callback-aware checked traversals now cover
   Base validation, canonical selection, delta sanitization, witnesses, merge
   and resolver work; Assemble source/key/merge/cache/model paths; learner
   view, document, IDF, candidate, observation, reverse/reference, count and
   validation passes; Data active merge; and assembled-cache reading/decoding.
   Legacy entry points remain no-op wrappers. Assemble wraps callback failures
   distinctly, rethrowing the original cancellation instead of converting it
   to `Rejected` and rebuilding. Regressions cancel inside Base work and inside
   a measured multi-unit assembled-cache restore, prove no later callback ran,
   and verify the cache remains an `AssembledHit` rather than reporting a false
   rejection.

## Original independent review

All seven original numbered findings and the additional coverage concern in
REVIEW_18.md were valid. Their implemented disposition remains:

- **R1:** retained generations are bound to worker-run and exact selection
  ownership, with foreign restore, same-owner restore, and restart regressions.
- **R2:** callers enqueue immutable `CapturedHuman`/`Refresh` inputs; the
  worker-side projection owns canonical evidence and persistence operations.
- **R3:** retryable initial materialization I/O retains exact accepted work and
  retry timing.
- **R4:** cancellation checkpoints exist between expensive stages and now also
  inside bounded Base/Assemble/model loops (see rereview R3 below).
- **R5:** materialization starts promptly while commit timing remains tied to
  the oldest accepted request.
- **R6:** overlapping flush callers retain the shared completion they joined.
- **R7:** the impossible private empty-batch exception was removed.
- **C1:** distinct complete anonymous contributions are compared exactly in
  memory and repaired durable history; cancellation removes part of a prepared
  retry before append.

## Astra rereview — seven validated findings fixed

1. **Provisional/incomplete human input and dependency freshness**
   - Added explicit deferred ownership for a captured request that cannot yet
     produce complete canonical evidence.
   - Provisional named bindings are retained without an empty commit and are
     promoted when a compatible sealed capture supplies the Task17 promotion
     relation.
   - Anonymous captures with unresolved/provisional premises remain deferred
     outside final observations and durable `D`; cancellation removes that
     owned pending request rather than falsely committing partial evidence.
   - Named dependency resolution now requires theorem freshness via
     `Theory.uptodate_thm_in`, matching Base.
   - Regressions cover an actual open-theory theorem, later sealing/promotion,
     incomplete anonymous retention, no durable evidence/generation before
     completion, and stale dependency rejection.

2. **Truthful cancellation after durable append**
   - A successful `hhLearnStore.Durable` result immediately records exact
     ticket receipts and committed generation before post-commit reread.
   - Late cancellation cannot replace `WorkCommitted` with `WorkCancelled` or
     reduce the reported committed generation.
   - The regression blocks at `AfterCommittedRead` during the post-commit pass,
     observes journal sequence 1, cancels, and verifies ticket, diagnostics,
     flush, generation, and replay still report generation 1.

3. **Bounded in-loop cancellation**
   - Added callback-aware APIs while preserving existing wrappers:
     `hhLearnBase.load_with_checkpoint` and validation variant,
     `hhLearnAssemble.assemble_loaded_with_checkpoint`, and checkpointed
     `hhLearn` train/restore functions.
   - Checkpoints run in Base theory/row/dependency/capture loops, Assemble
     composition/index/cache/model paths, and learner train/restore loops.
   - Session callbacks recheck live batch ownership and stop changed work before
     continuing.
   - The production regression cancels from `DuringBaseLoad` in a multi-theory
     request and confirms bounded interruption before model construction.
   - `hhLearnSessionProbe.sml` was updated for callback-aware source anchors.

4. **Failed newest selection no longer poisons retention**
   - Latest inventory/selection is recomputed from usable nonfailed,
     noncancelled queued/deferred/in-flight/prepared/staged work.
   - A nonretryable newest request with another selection can fail while the
     prior compatible durable generation remains acquirable.

5. **Total batch bound and retry deadline preservation**
   - Queue selection subtracts already prepared occupancy from `max_batch`.
   - New arrivals can advance memory work only within remaining capacity.
   - Rebuilt prepared batches inherit the prior `retry_at`; arrivals cannot
     collapse failure backoff into immediate commit retry.
   - Controlled regressions hold construction to inspect queue occupancy and
     timestamp lock retries to verify preserved backoff.

6. **Exact journal digest**
   - `DurableGeneration.digest` stores the digest returned by
     `hhLearnStore.Durable`.
   - Post-commit regression compares it exactly with replay's
     `committed_digest`.

7. **Public worker-limit validation**
   - `worker_limits` rejects `max_batch <= 0`, `commit_attempts <= 0`, negative
     `commit_interval`, and negative `retry_backoff`.
   - Valid construction remains covered as a control.

## Validation result

The landed Task18 section contains 27 assertions. A fresh current-source
Holmake build succeeded, and a fresh run through `bin/hol ... run selftest`
with `--maxheap 16000` succeeded from 2026-09-09 08:59:20 to 09:07:40 UTC;
all 27 assertions printed `OK` once. The immediately prior default-heap run is
recorded as a failed environmental attempt: Poly/ML exhausted store after ten
passing assertions. `Holmake selftest.exe`, `h4pedant`, `git diff --check`, and
explicit changed-source whitespace checks all subsequently passed.

Exact commands, hashes, test names, and the remaining independent-review and
parent-gate blockers are recorded in `HANDOFF_18.md`.
