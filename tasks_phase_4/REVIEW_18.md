# TASK_18 independent review — 2026-09-08

**CHANGES REQUIRED. Source is not approved.** Reviewed after Sol's terminal
handoff, against HEAD `ebe5e8461122cb7394752c29265c0f843c4c079c`.
Read both applicable AGENTS, TASK_18, the referenced plan sections and §§1–4,
HANDOFF_18, Task17's final approval/handoff and current source contracts,
and the relevant model, assembly, store and synchronization interfaces.
Reviewed all four changed files, including the complete worker implementation.

Locations below use `S = src/holyhammer/hhLearnSession.sml`,
`T = src/holyhammer/selftest.sml`. Evidence directory:
`/tmp/task18-independent-review/`.

1. **P1 — Retained models escape service/store and selection ownership.**
   `S:1006–1009,1034–1085` checks token, epoch and ticket cancellation, but
   never checks the requesting service against the generation's tickets.
   A token's single retained memo is shared by every service restoring that
   Context. The unmodified-source ownership probe publishes A's model, starts
   B with a different store and view, restores A's source Context, and obtains
   A's witness through B as `CompatibleRetained`. Both stores have epoch 0;
   B's foreground source certification succeeds. Unique request serials do
   not prevent this: the existing-memo path requires no matching request.
   Bind retained acquisition to the owning service/selection configuration,
   including the supported restart contract. Reuse existing unique ownership
   identities where sufficient; do not add redundant identity layers. Land
   the cross-service restore regression and compatible same-owner control.

2. **P1 — Enqueue still requires the foreground to supply the worker's
   canonical learning projection and its independent persistence copy.**
   The signature requires `evidence` and `operations`; `S:1156–1178` only loads
   base data and merges supplied evidence, while `1192,1264–1272` commits only
   supplied operations. There is no request form that turns captured human
   bindings/proofs into both canonical pending evidence and journal operations
   in the worker. `T:12973–13012` demonstrates the integration gap: constructing
   the tested payload calls `load_captured` on the foreground to obtain the
   feature/dependency-bearing document and observation before enqueue.
   Empty operations can refresh a model, but cannot persist newly extracted
   human evidence; constructing those operations externally moves this task's
   acquisition work back to the caller. Also, the two supplied representations
   have no declared consistency/ownership contract: even post-commit
   rematerialization adds the supplied evidence again, so unpersisted fragments
   can remain in a generation labelled durable. Supply a captured-input request
   with one owner deriving the canonical and persistence representations in
   the worker, or an equivalent small coherent boundary. Preserve Task17's
   unresolved/provisional inputs. Test the actual enqueue path without a
   foreground feature walk, and compare pending model evidence with committed
   evidence. This requests neither Task19 controls nor speculative validation
   branches for arbitrary malformed inputs.

3. **P1 — Initial materialization I/O failure discards accepted pending work.**
   `S:1162,1359–1369` catches failures reading the journal/base/cache, marks
   tickets `WorkFailed`, and clears `inflight` without retaining the items.
   The real-filesystem probe makes the journal path a directory: the worker
   reports `SysErr ("Is a directory", SOME EISDIR)`. After removing that
   obstruction, another flush returns `FlushComplete` at generation 0 with
   empty evidence; the accepted operations are gone (`probe3.log`). An opaque
   ticket cannot recover them. Retain the exact immutable request on retryable
   materialization I/O failure, with bounded diagnostics/retry, and let repair
   plus flush retry it. Do not turn transient I/O loss into successful idle
   quiescence. Keep genuine request/materialization errors distinguishable.

4. **P2 — Cancellation is not checked during actual materialization.**
   `S:1156–1179,1323–1357` checks before entering the entire load/build, then
   runs all requested theories and the full model without another checkpoint.
   Limiting the number of queued requests does not bound the contents of one
   request. A mechanically instrumented copy of the actual source places a
   barrier after successful `load_captured`, inside `materialize`. Cancelling
   there still executes `assemble_loaded` and constructs the complete model
   (`probe2.log`). The eventual commit is correctly cancelled; that does not
   make the intervening work cancellable. Add cancellation/work checkpoints at
   meaningful bounded extraction/materialization units and before the next
   costly stage. Land a barrier inside actual work, not only the existing
   pre-materialization injected action.

5. **P2 — The commit timer delays materialization until the commit deadline.**
   `S:1413–1434` waits until `oldest.queued_at + commit_interval` before even
   taking the batch and beginning model construction. With the default 30s,
   the earliest commit attempt is therefore 30s plus the whole materialization
   time, even without lock contention or I/O failures. Memory readiness is
   unnecessarily delayed by the same interval. The landed timer assertion
   explicitly checks that the interval starts *materialization*, not commit
   scheduling. Start useful worker materialization promptly and track the
   oldest pending commit deadline independently; flush must advance commits.
   Preserve the current correct property that later arrivals do not reset the
   oldest timestamp. Test that distinction with controlled work barriers.

6. **P2 — Concurrent flush callers overwrite each other's completion.**
   `S:1549–1572` allocates a new serial for every caller but retains only one
   request/result; each waiter accepts only exact serial equality. The real
   two-thread probe registers flush 1, then flush 2 while a batch is held at a
   barrier, cancels/releases that batch, and observes flush 2 complete while
   flush 1 waits to its timeout (`probe4.log`). No work remains. These are
   Task18's flush/quiescence primitives, not later heap integration. Coalesce
   waiters onto the same drain or retain completion information sufficient for
   every registered waiter. Land the overlapping-caller regression.

7. **P3 — Remove the private impossible empty-batch exception.**
   `S:1148–1150` raises a bespoke error for an empty `last_item` input although
   its materialization callers establish nonempty work. This is the explicitly
   prohibited purely defensive branch. Carry the known candidate/nonempty
   batch through the existing control flow; no validation framework or test
   for an impossible private state is needed.

**Additional actionable, unnumbered test concern:** the landed coalescing/
retry group checks statuses and `length (#evidence replay) = 1`, rather than
asserting both exact pending contributions in memory and in the repaired
journal. Its payloads are the same observation with differently labelled
witnesses. Strengthen it with distinct accepted evidence and exact witness/
observation assertions, including cancellation of part of a prepared retry
batch. The inspected filtering code looks correct; this is a focused coverage
gap, not a demonstrated cancellation-operation leak. The numbered findings
also need authoritative selftest regressions; temporary reviewer probes are
not a substitute for landing them.

**Accepted behavior and disproven leads.**

- One thread is owned per running service. Work, feature/dependency projection,
  assembly/cache activity and journal I/O execute outside query/publication
  mutexes. `acquire_generation` actually uses `Mutex.trylock`; its foreground
  context/namespace certification precedes the publication lock. No worker
  calls namespace getters or `source_is_current`. `timed_access` is not being
  treated as evidence of nonblocking query acquisition.
- Each invocation holds an immutable generation/result. The fallback returns
  its captured source and pending status without training or taking journal
  locks. Task23 selector/slice wiring is not required here. Task17's anonymous
  input retention/promotion code is unchanged; `load_captured` rejects requested
  open theories rather than manufacturing sealed identities. No new open-source
  identity corruption is established. R2 concerns the missing worker input
  boundary, not a demand to invent sealed IDs or later fallback controls.
- Later enqueueing leaves the original oldest queue timestamp intact. A
  successful in-flight commit clears only `inflight`, not the later queue.
  Newest-candidate staging plus foreground certification fences obsolete
  inventories; the retained tests exercise actual concurrent change/restore
  and epoch retirement. Compatible old history reaches later materialization.
- Commit failures retain their prepared operations and bound retry messages
  to four. When cancellation changes the retry batch, `1317` discards the old
  pending request, and `1373–1379` rematerializes a subsequently reduced batch.
  Thus the specific reused-pending-request leak is not established. R3 is the
  separate failure path before a prepared commit exists.
- A real barrier after pre-commit model construction allows another writer
  commit first. Final rematerialization contains both witnesses and reports
  shared-journal generation 2 (`probe2.log`): the suspected missing concurrent
  history is disproven for consistently paired inputs. `assemble_loaded`
  includes canonical evidence/selection metadata in its cache key; its request
  generation and the separately reported durable generation need not be equal.
  R2 remains the ownership problem for the independently supplied inputs.
- Cancellation after actual successful `fsync`, before the writer returns,
  ends as `WorkCommitted` (`probe3.log`). The write is not reported as undone.
  Reset/retirement tests and final committed-status handling are not grounds
  for requiring Task19 public controls or Task21 heap hooks now.

**Execution evidence and source freeze.**

Sol's `/tmp/task18-sol-final.md` and completed log establish the handoff.
The final executed command, cwd `src/holyhammer`, was:

```text
timeout 240s env HOL4_HAMMER_DIR=/tmp/task18-final-focused-state \
  HOL4_SCRATCH=/tmp/task18-final-focused-scratch ./task18-focused.exe \
  > /tmp/task18-final-focused-20260908T2125.log 2>&1
```

The terminal marker is `task18_final_exit=0`; all ten groups printed OK.
The **wrapper** then exited 1 because `Chees tapessa? exit ...` encountered
`zsh:4: no matches found: tapessa?`. Tool elapsed time was **89377ms** for
that wrapper, not an independently timed HOL duration. The guessed filename
is not a wall-clock timestamp. The earlier T2114 command likewise has its
actual `task18_exit=0`, terminal success and 91174ms tool elapsed; no need to
repeat either passing run.

Normalized complete session/signature/test hunks emitted with the final
terminal result equal the current diff exactly; see
`sol-final-source-comparison.json` and `sol-final-terminal-patch.txt`.
The executed Holmakefile already contains the explicit Store dependencies;
its only extra hunk is the since-removed temporary target. The final payload
uses sealed `bool`, available in the normal selftest loader, rather than
relying on a temporary hhLearnBaseFixture import. Removing only the Task18
insertion reproduces HEAD's selftest byte-for-byte. The task-numbered source,
executable and Holmake target are absent. Final full-loader refresh was
`../../bin/Holmake selftest.exe`, exit 0 in 92ms; **not test execution**.

Reviewer commands were sequential. Each isolated loader build was
`timeout 60s <repo>/bin/Holmake selftest.exe` in the evidence directory,
redirected to `build.log`, `build2.log`, `build3.log`, `build4.log`; all exited
0. Actual execution was `timeout Ns env HOL4_HAMMER_DIR=<dir>/stateK
HOL4_SCRATCH=<dir>/scratchK ./selftest.exe`, with the unsuffixed state/scratch
for run 1. The executable invokes real `bin/hol --gcthreads=1 run
--holstate=<repo>/bin/hol.state selftest`. No SML was piped into HOL.

| Run | Bound | Actual UTC start–finish | Exit / elapsed | Evidence |
|---|---|---|---|---|
| 1 | 240s | 20:58:11.779–20:59:05.569 | 1 / 53.790s | `run1-probe.log`, `run1-result.json` |
| 2 | 240s | 20:59:59.483–21:00:40.761 | 0 / 41.279s | `probe2.log`, `result2.json` |
| 3 | 180s | 21:02:08.280–21:02:41.900 | 0 / 33.619s | `probe3.log`, `result3.json` |
| 4 | 90s | 21:05:21.642–21:05:37.125 | 0 / 15.483s | `probe4.log`, `result4.json` |

Run 1 completed its four ownership checks/quiescence, then failed because the
10s *inside-materialization* entry barrier expired. That failed log is kept;
it is not claimed as cancellation evidence. Run 2 reran only the unresolved
cancellation/race probes with a 45s barrier bound. Runs 3/4 cover new failure/
late-cancellation/flush leads. The successful reproduction assertions describe
defects, not source acceptance. Instrumentation mechanically copies the actual
source and adds observer/barrier calls; it implements no replacement worker.
Ownership and filesystem/late-cancellation probes use the production module.

All four result records report identical before/after repository source hashes.
All owned processes ended; successful probe workers explicitly quiesced.
`git diff --check` passed. Sol's accepted h4pedant check was not repeated merely
to accumulate evidence. Only this review and isolated /tmp evidence were
written: no implementation/PROGRESS changes, agents, branches/worktrees,
merges or commits. No parent broad/full gate, main commit or task completion
is claimed. Acceptance criteria 1–3 remain incomplete for the findings above.

Reviewed SHA-256 values (not approval):

```text
710fe975f39902fddfbd1635862f1b1bbff4b66f7bde6ce2e60699ecdb47294f  src/holyhammer/Holmakefile
418c47ee584f1c4497059d304ab1b14705db4bf603571607be6ec3c563207f6b  src/holyhammer/hhLearnSession.sig
2d2b64ff52348e976b85cfa4da54a95b155f5f606225af745c70fcb83a0cb5a7  src/holyhammer/hhLearnSession.sml
46f7105eafb8f22f98479329c8ed86e08c1db19d749114202068203d3f5ce5ca  src/holyhammer/selftest.sml
```

`source-before.json` additionally records the unchanged reviewed assembly,
store and Task17 probe contracts.

## Independent rereview after Sol's fixes — 2026-09-09

**CHANGES REQUIRED. The current source is not approved.** I reviewed the
complete current diff against `ebe5e8461122cb7394752c29265c0f843c4c079c`,
including all source/test hunks, the updated signature and generated probe,
the task/plan contracts, FIXES/HANDOFF, Task17's final interface, and the
Base/Store/Assemble/Data/learner and synchronization interfaces. Sol's final
hashes match the reviewed tree. Here `S` is `hhLearnSession.sml` and `T` is
`selftest.sml`, both under `src/holyhammer/`.

### Actionable findings

1. **P1 — R2 remains open for provisional and incomplete captured human
   input.** `S:1284–1287,1392–1400` silently turns every captured binding
   without a sealed `fact_id` into no contribution. The ticket nevertheless
   proceeds through an empty commit and becomes `WorkCommitted`. A production-
   module probe enqueued an actual theorem saved in the current open theory;
   it was classified `ProvisionalBinding`, then reported committed while the
   journal contained no evidence. This discards exactly the Task17 provisional
   input that FIXES_18 says to preserve. Separately, `S:1342–1381` turns an
   anonymous capture with unresolved/provisional premises directly into a
   `proof_observation`: its durable dependency `unresolved` field is hardcoded
   empty, the missing identities survive only in witness source/audit strings,
   and the partial observation/document can enter `D` even though the plan
   requires incomplete source evidence to remain outside the final observation
   projection. Supply an explicit provisional/incomplete canonical form and
   promotion/replacement ownership, or retain the immutable request pending;
   do not acknowledge empty success. Also make named dependency resolution
   match Base's freshness rule: Session's `S:427–458` resolves a dependency
   through the first DB row without Base's `Theory.uptodate_thm_in` check at
   `hhLearnBase.sml:306–311`. Land open named-binding and unresolved anonymous
   regressions, not only the two sealed bool bindings in `T:13295–13365`.

2. **P1 — Cancellation after a durable append can still falsify the receipt.**
   After `hhLearnStore.Durable`, `S:1600–1604` clears cancellation and performs
   a second materialization. If cancellation arrives during that materialization
   and removes its last item, the `Exn.Res NONE` branch at `S:1621–1624` clears
   in-flight state without recording the already durable sequence or restoring
   `WorkCommitted`. The source-authoritative checkpoint probe blocked at
   `AfterCommittedRead` in this post-commit pass, verified journal sequence 1,
   cancelled, and then observed `WorkCancelled`, diagnostics generation 0, and
   `FlushComplete {committed_generation = 0}`. Preserve truthful durable
   receipts for this later window as well as the previously tested cancellation
   before the writer returns. Add this exact regression.

3. **P1 — R4's bounded cancellation requirement is only stage-boundary
   coverage, not bounded work.** Per-input projection checkpoints were added,
   but `S:1457–1459` calls `load_captured` over the entire caller-supplied theory
   list before any check, and `S:1475–1482` runs the complete assembly/training
   pass before the next check. No checkpoint was threaded through Base loading,
   canonical composition, or model loops. The landed test at `T:13646–13669`
   blocks *after the whole captured load* and only proves that the next stage
   does not start. One request remains unbounded, so the original cancellation
   defect is not fully addressed. Thread a small cancellation callback through
   the long loops (with compatibility wrappers where needed) and test a barrier
   inside actual multi-unit loading or training.

4. **P2 — A failed newest request poisons an otherwise compatible retained
   generation.** Enqueue immediately overwrites `latest_inventory` and
   `worker_selection` (`S:1894–1907`). On a genuine nonretryable preparation
   failure, `S:1667–1688` marks the ticket failed but never recomputes those
   fields. `generation_compatible` then rejects the old generation solely
   because the failed request had a different selection (`S:1091–1097`). A
   production probe first published a durable model, then submitted a
   cross-source anonymous input with a different allowed set. Once that request
   reached `WorkFailed`, no work was pending, diagnostics still claimed memory
   readiness, but foreground acquisition returned `CapturedFallback`. Remove
   failed jobs from latest-selection ownership and restore the newest usable
   compatible generation. Land this failure/retention regression.

5. **P2 — Retry backoff and batch bounds are not preserved when new work
   arrives.** `next_worker_action` takes at most `max_batch` new items but always
   combines them with the entire prior prepared batch (`S:1790–1804,1817` and
   `S:1709–1710`), so the prepared transaction and repeated full
   materialization can grow without the configured bound during the 30-second
   window. After a failed commit, adding one request also rebuilds the batch
   with `retry_at = commit_at` (`S:1731–1739`), discarding the failure's later
   retry deadline from `S:1646–1648`; at an automatically due failure this
   causes an immediate retry and permits arrivals to defeat backoff. Keep total
   batch work bounded and carry the retry deadline independently while allowing
   prompt materialization of new work. Add controlled queue/backoff tests.

6. **P2 — `DurableGeneration.digest` is not a journal digest.** The store
   returns the actual digest in `Durable`, but `S:1600` discards it and
   `S:1607–1611` stores `#source observed`, which is Assemble's framed cache/
   store source identity. This violates the public field's contract and can
   mislead later diagnostics/cache consumers. Retain the actual durable digest
   (or expose a correctly named identity if that is what is intended) and test
   it against replay/commit output.

7. **P2 — Public worker limits admit a deterministic liveness failure.** The
   constructor at `S:78` performs no validation. With `max_batch = 0`,
   `take_at_most` removes nothing at `S:1792`, the worker repeatedly starts an
   empty batch while the queue never advances, and flush cannot drain. Validate
   positive batch/attempt counts and nonnegative timing values at the public
   configuration boundary. This is external configuration validation, not an
   impossible private-state guard.

### Prior finding disposition

- **R1 closed:** generations now carry unique worker-run ownership and exact
  selection identity; foreign/restored/restarted memo tests exercise both
  rejection and same-owner reuse.
- **R2 not closed:** the sealed named path has one worker-owned evidence/
  operation conversion, but finding 1 shows required Task17 input is still
  discarded or projected incorrectly.
- **R3 closed for retryable pre-model I/O:** exact queued work is restored with
  a retry deadline, and the real directory obstruction test repairs and commits.
- **R4 not closed:** see finding 3.
- **R5 closed for prompt materialization versus the oldest commit deadline;
  however**, finding 5 is a separate retry/batch-bound regression.
- **R6 closed:** flush callers retain their shared completion object and the
  overlapping-caller test observes both completions.
- **R7 closed:** the private empty-batch exception is gone.
- **C1 closed for the requested pre-append partial cancellation case:** the
  two complete anonymous contributions are distinct and exact pending/durable
  signatures are compared. It does not cover finding 1's incomplete inputs.

The ownership fence, nonblocking `trylock` publication path, prompt memory
publication, retryable read-I/O retention, exact pre-append cancellation, and
shared flush completion otherwise look sound. Worker extraction, assembly and
filesystem operations remain outside the query/publication and source-state
mutexes; no HolSmt/inference/serialization or later public-control scope was
added.

### Independent execution evidence

Evidence is in `/tmp/task18-astra-rereview/`. `Holmake selftest.exe` used the
HolyHammer include directory and the current source-built module object; the
actual executable ran through the standard HOL selftest loader, never by piping
SML into `bin/hol`.

```text
build2.log: exit 0
run3.log: exit 0, 90.92s, six assertions OK
```

The run reproduced findings 1, 2, and 4 and quiesced every worker. The earlier
corrected run (`run2.log`, exit 0, 53.99s) reproduced findings 1 and 2. The first
diagnostic run intentionally remains non-evidence because a probe used the
wrong `save_thm` qualifier and exited 1 after the first two checks. No review
process remains. `git diff --check` passed; no implementation, PROGRESS,
branch, worktree, or commit was changed. Sol's 302-second 20-assertion focused
success and loader/style checks are accepted as stated, but passing tests do
not cover the defects above. No broad/full gate is claimed.

Reviewed hashes (not approval):

```text
710fe975f39902fddfbd1635862f1b1bbff4b66f7bde6ce2e60699ecdb47294f  src/holyhammer/Holmakefile
317855cfa2544be0d076fb3e35cb4eccbb95b47e3c89e7e46a3f330427fbbab9  src/holyhammer/hhLearnSession.sig
60aef86f65ffd8991db9c0a6ff5715ce7bc1d8f6ff13d47a8826f848d5d02a00  src/holyhammer/hhLearnSession.sml
9974992466b8ebf49855040f9224316caa7d52f1829c022fc564f07a2884a4c5  src/holyhammer/hhLearnSessionProbe.sml
40767fde323efe28733e630f63e012d020599761bd2041744757a95f683476bb  src/holyhammer/selftest.sml
```

## Second independent rereview after Sol's latest fixes — 2026-09-09

**CHANGES REQUIRED. The current source is not approved.** I reread both
applicable AGENTS files, TASK_18, the complete Phase 4 plan (including the
specified sections), the predecessor task contracts and Task17 handoff,
REVIEW/FIXES/HANDOFF_18, and the relevant Session/Base/Store/Assemble/learner
and synchronization contracts. I inspected every current changed source,
signature, build and test hunk, including the callback-aware Base/Assemble/
learner APIs. The hashes are exactly Sol's final hashes in HANDOFF_18. Sol's
27/27 focused run and loader/style checks are accepted as reported, but the
landed assertions do not cover the failures below. Here `S`, `B`, `A`, and `L`
mean `hhLearnSession.sml`, `hhLearnBase.sml`, `hhLearnAssemble.sml`, and
`hhLearn.sml` under `src/holyhammer/`.

### Actionable findings

1. **P1 — Provisional named work is still permanently stranded by an ordinary
   later binding in the same theory.** `promote_theory` returns `Recomputed`
   whenever the provisional and sealed *whole-theory* binding sets are not
   exact (`S:877–955`). `promote_binding` accepts relationships only from
   `Promoted` and maps every `Recomputed` result to `NONE` (`S:1430–1448`).
   Thus a captured theorem which is itself unchanged and fresh cannot be
   promoted if any unrelated theorem was added before export—the normal case
   for a theorem saved before the end of a theory. The production-module probe
   saved `early_fact`, enqueued its provisional binding, saved
   `later_unrelated_fact`, exported/rescanned, and enqueued `Refresh`. Both
   flushes returned pending around the deferred work; `early_fact` remained
   `WorkQueued` while the refresh completed. Cancellation was required to
   quiesce. This leaves Astra finding 1/R2 open despite the narrower no-change
   promotion regression. Promote matching records individually through the
   existing exact statement/dependency/freshness checks, while recomputing only
   changed records, and land the added-binding case.

2. **P1 — One malformed request fails every valid new request coalesced with
   it.** Preparation maps `prepare_work` over the whole `still_live` batch
   inside one exception capture (`S:1852–1871`). Any one request exception is
   handed to `fail still_live`; for a non-I/O error that marks every attempted
   ticket `WorkFailed` (`S:1791–1813`). The production probe held a valid seed
   batch, queued one valid captured proof and one cross-source malformed proof
   into the two remaining batch slots, and released the worker. Both the bad
   ticket **and the independent valid ticket** became `WorkFailed`; only the
   earlier seed remained committable. This loses accepted complete evidence
   and does not distinguish a genuine request error from its neighbors.
   Isolate per-request projection failures (or retain unaffected requests for
   another bounded batch) and add a mixed-validity coalescing regression.

3. **P1 — The fixed store and writer handles are not checked for coherent
   ownership, allowing a false durable generation.** `start_worker` stores the
   independently supplied `store` and `writer` without even comparing
   `hhLearnAssemble.store_root store` and `hhLearnStore.writer_root writer`
   (`S:2030–2063`), although both accessors already exist. Materialization reads
   the former (`S:1551`), commit writes the latter (`S:1714–1734`), and the
   post-commit result is wrapped with the writer's durable receipt
   (`S:1625–1636,1685–1699`). The production probe supplied an empty read store
   A and writer B. B durably reached sequence 1 with the captured observation;
   A remained absent. Nevertheless the ticket became `WorkCommitted`, flush
   reported generation 1, and `acquire_generation` returned a
   `DurableGeneration` carrying B's exact digest whose assembled result—reread
   from A—contained no observation. This violates the explicit fixed-handle
   boundary and acceptance criteria 1/3. Reject incoherent handles at startup
   or replace them with one coherent owner abstraction; cover root and store-ID
   mismatches.

4. **P1 — Astra finding 3/R4 remains open: the new callback APIs do not bound
   the actual Base/Assemble/model work.** The callbacks cover selected loops,
   but substantial full-view passes remain callback-free:

   - Base calls `captured_validation` without a callback and later runs all
     delta normalization/sanitization, witness collection, merge and resolver
     construction without checkpoints (`B:752–767,908–1081`, especially
     `950–1038`).
   - Assemble performs source collection, full evidence merge/encoding,
     `training_views_of_evidence`, key construction and cache probing before a
     callback-aware train/restore loop (`A:354–390`).
   - Learner training builds the complete document table, canonical-document
     check, IDF rows/table, candidate indexes and allowed projection without a
     checkpoint (`L:717–761`); ineligible observations and the later
     observation/reverse/document/reference indexes also have no per-unit
     checkpoint (`L:790–839`). Restore similarly leaves candidate, IDF,
     sparse-frequency, reverse/reference and final validation passes outside
     its two checkpointed folds (`L:1392–1542`).

   Moreover an exception raised by the restore callback is caught as an
   assembled-cache rejection rather than propagated as cancellation
   (`A:389–405`), causing fallback work and a false cache diagnostic before a
   later checkpoint can stop it. The landed `DuringBaseLoad` test blocks at
   the second newly instrumented Base callback; it does not exercise any of
   these uncheckpointed full-view paths or an assembled-cache restore. Thread
   cancellation through every potentially large pass (or factor them into
   genuinely bounded units), and preserve callback cancellation distinctly
   from cache corruption.

### Prior seven-finding disposition

- **Finding 1:** not closed; see actionable finding 1. Fresh dependency lookup
  itself now matches Base.
- **Finding 2:** closed for cancellation after `Durable`; receipts are recorded
  before the post-commit pass and retain the store digest.
- **Finding 3:** not closed; see actionable finding 4.
- **Finding 4:** closed for the tested failed-newest selection case.
- **Finding 5:** closed for total prepared/new request occupancy and retained
  retry deadline. Finding 2 above is a distinct per-request failure-isolation
  defect.
- **Finding 6:** closed; `DurableGeneration.digest` now uses the store result.
- **Finding 7:** closed; public limit validation rejects the four invalid
  classes.

Original rereview findings R1, R3, R5–R7 and C1 remain closed as previously
recorded. I found no HolSmt, inference/serialization, public Task19 control, or
heap-lifecycle scope addition. Publication still uses `Mutex.trylock`, and the
worker's extraction/training/filesystem work remains outside the ordinary
query/publication mutexes. Those correct properties do not close the four
issues above.

### Independent execution evidence

Evidence is in `/tmp/task18-astra-second/`. Its `Holmakefile` imports the
current `src/holyhammer` objects; `selftest.sml` uses the production module and
only public deterministic seams. It was built with the repository Holmake and
run through the standard HOL selftest loader, not piped into HOL:

```text
cd /tmp/task18-astra-second
<repo>/bin/Holmake selftest.exe
# exit 0; build.log SHA-256
# dafff175b0e2aeb91915ae6c17b14d13211a91055657ba3a488f1377e7576f3f

timeout 420s env HOL4_HAMMER_DIR=... HOL4_SCRATCH=... \
  <repo>/bin/hol --maxheap 16000 --gcthreads=1 run \
  --holstate=<repo>/bin/hol.state selftest
# 2026-09-09 09:23:43–09:25:33 UTC, exit 0
# seven assertions OK; run.log SHA-256
# 5122a17c96ba657cf7fe898cb35899a6153ec25723a61288817d15934ae9b229
```

The three `REPRODUCED` assertions establish findings 1–3; all three worker
cleanup assertions also passed. Finding 4 is source-authoritative control-flow
inspection of the callback-bearing functions themselves. `git diff --check`
passed after the run. Only this review and `/tmp` evidence were written; no
implementation, PROGRESS, branch/worktree, or commit was changed. No broad/full
gate is claimed. Acceptance criteria 1–3 are not complete.


## Third independent rereview after the latest Sol fixes — 2026-09-09

**CHANGES REQUIRED. The current source is not approved.** I reread both
applicable AGENTS files, TASK_18, the complete Phase 4 plan, the referenced
predecessor task contracts, and the full REVIEW/FIXES/HANDOFF_18 history. I
inspected every changed implementation, signature, Holmakefile, probe, and
selftest hunk. The source hashes exactly match the latest hashes in
HANDOFF_18. Here `S`, `B`, `D`, `A`, `C`, and `L` denote
`hhLearnSession.sml`, `hhLearnBase.sml`, `hhLearnData.sml`,
`hhLearnAssemble.sml`, `hhLearnCache.sml`, and `hhLearn.sml` under
`src/holyhammer/`.

### Actionable findings

1. **P1 — Per-request failure isolation still ends at `prepare_work`; a
   request-specific failure in shared materialization fails an unrelated valid
   request.** The per-item captures at `S:1862–1914` correctly isolate errors
   raised while constructing canonical contributions. All successfully
   prepared new requests are then combined at `S:1915,1928–1929`. Any later
   exception is passed to `fail successful` at `S:1975`, which marks every
   successfully prepared new ticket failed at `S:1810–1818`. A production-
   module probe held a prepared seed, then coalesced a valid anonymous request
   with an anonymous request whose own theory selection named an unavailable
   theory. Both requests passed `prepare_work`; the bad selection made the
   combined `load_captured_with_validation` fail, and both the bad ticket and
   the independent valid ticket became `WorkFailed`. The seed alone could
   still be committed. Thus the narrow cross-source regression is fixed, but
   accepted good work can still be discarded by a malformed neighbor. Validate
   or materialize request-specific inputs independently before combining their
   evidence, or otherwise attribute a shared-stage failure to its owning
   request and retain unaffected work. Land this shared-materialization case.

2. **P1 — Cancellation remains input-sized rather than genuinely bounded
   across the new callback APIs.** Representative callback-free passes on the
   actual worker path include:

   - `D:1172–1184,1257–1259,1285–1289` invokes the original callback-blind
     `evidence_set` constructor. That constructor performs occurrence
     expansion, metadata checks, four sorts/deduplications, set construction,
     and reference validation at `D:1047–1101`. In particular the final active
     `evidence_set` is a complete unchecked suffix after the last merge
     checkpoint.
   - `L:555–575,600–608,673–676,700,814–816,920–921` still performs full
     sorts, uniqueness folds, set construction, vector copies/maps, array
     copies, and allowed projection without an in-pass callback. The restore
     path has analogous list zips and vector conversions at `L:1483–1544`.
     A callback before one of these passes does not bound cancellation that
     arrives during it.
   - `C:625–664` validates every assembled document, nested feature row,
     reference, candidate frequency row, and observation with no callback.
     `decode_assembled_with_checkpoint` makes its final callback at `C:705`
     and then runs that entire validator at `C:706–708`. The file reader also
     performs an unchecked whole-file `Word8Vector.concat` at `C:740`.
   - `A:196–289` still restores/converts source and delta integer caches via
     callback-blind `hhLearnCache.probe`, `ensure`, and `convert`; the callback
     is only after a whole source in `A:336–344`. Key construction also encodes
     an entire evidence set per nominal checked-map item and calls the
     callback-blind `hhLearnCache.variant_digest` (`A:106–164`).
   - Base loading still has whole manifest/artifact reads and decoding
     (`B:792,821–823`), callback-free per-theory filtering before extraction
     (`B:358–363`), and final sort/set/list-building passes
     (`B:1086,1102–1111`).

   The public-API probe first measured the callback count, then made
   cancellation pending immediately after the final callback. Both
   `decode_assembled_with_checkpoint` and
   `merge_evidence_with_checkpoint` returned successfully while executing
   their known full-view unchecked suffixes; the fixture had more than ten
   candidate rows. This is not merely a missing stage label: one source,
   evidence set, cache, vector, nested feature/frequency row, or theory can
   scale with the input. Thread checkpoints through the constructors,
   validators, source/delta cache paths, transforms, and copies themselves, or
   factor them into actually bounded units. Add tests that cancel in Data
   construction/validation and source-cache/model passes, not only midway
   through assembled decoding or an early Base callback.

3. **P1 — Base still misclassifies callback cancellation as cache corruption
   and fallback.** The checkpoint before reading an artifact and all callbacks
   reached from `validate_canonical` execute inside `B:818–834`. The handler at
   `B:835–839` rethrows only `Exn.is_interrupt`; every other exception,
   including Session's non-interrupt `MaterializationChanged` and arbitrary
   cancellation exceptions accepted by the public callback API, becomes a
   `Malformed` base miss and advances to another artifact or live extraction.
   A one-shot cancellation can therefore be swallowed entirely; Session
   cancellation does unnecessary fallback work and can report a false
   malformed-base miss/re-extraction before a later callback happens to stop
   it. Preserve callback
   failures distinctly at the Base boundary, as Assemble now does, and rethrow
   the original exception without classifying it as stored-data failure.

4. **P2 — A prepared batch bypasses the materialization retry deadline and can
   tight-loop on I/O.** Retryable shared-materialization failure records
   `materialize_retry_at` and requeues the attempted requests at
   `S:1811–1819`. That deadline is consulted only when there is no prepared
   batch (`S:2056–2063`). If an older prepared batch remains and has spare
   capacity, the prepared branch immediately consumes the requeued request at
   `S:2040–2042`, without consulting `materialize_retry_at`; repeated failure
   returns to the same path. The production probe prepared one request, made
   `state` unreadable as a directory, and enqueued a second request with a
   30-second materialization backoff. The bounded diagnostic list reached four
   entries in under eight seconds, proving repeated attempts ignored the
   deadline. After repair, both requests committed and the worker quiesced.
   This violates backed-off automatic retry and can flood CPU/filesystem work.
   Gate queued retryable materialization work by its own deadline even when a
   prepared transaction exists, while still allowing the prepared commit's
   independent deadline and explicit flush semantics.

### Disposition of the four requested findings

- **Per-record promotion is closed.** `compare_binding_sets` retains exact
  per-binding relationships, `Recomputed` carries them, and `promote_binding`
  consumes them (`S:878–956,1435–1455`). The landed regression includes
  `later_unrelated_fact` before export and exercises the ordinary added-binding
  case.
- **Per-request failure isolation is not closed.** Per-item projection errors
  are isolated, but finding 1 demonstrates loss from a request-specific error
  first detected in the shared load/model stage.
- **Store/writer identity is closed for the fixed-handle startup contract.**
  Assemble and Store canonicalize roots, expose `{root, store_id}`, the writer
  adopts an existing header identity, and `start_worker` rejects root or ID
  disagreement before allocation/launch (`A:37–44`, `hhLearnStore.sml:536–568`,
  `S:2083–2097`). The root/configured/adopted-ID regression covers the three
  relevant mismatches. Commit/replay checks remain the race-time backstop.
- **Bounded cancellation and correct exception classification are not closed.**
  Findings 2 and 3 show both unchecked input-sized work and a remaining false
  data-rejection path.

The prior durable-receipt, failed-selection retention, exact digest, total
batch occupancy, commit-retry deadline, worker-limit validation, ownership
fencing, nonblocking publication, flush-sharing, and provisional/incomplete
retention fixes remain sound on inspection. I found no new HolSmt,
inference/serialization, heap-lifecycle, or later public-control scope change.

### Independent execution evidence

Evidence is in `/tmp/task18-astra-third/`. Its Holmakefile imports the current
HolyHammer objects; the selftest uses production modules and public seams. It
was built with repository Holmake and executed through the standard HOL
selftest loader, never by piping SML into HOL:

```text
cd /tmp/task18-astra-third
<repo>/bin/Holmake selftest.exe
# exit 0; build3.log SHA-256
# dafff175b0e2aeb91915ae6c17b14d13211a91055657ba3a488f1377e7576f3f

timeout 360s env HOL4_HAMMER_DIR=... HOL4_SCRATCH=... \
  <repo>/bin/hol --maxheap 24000 --gcthreads=1 run \
  --holstate=<repo>/bin/hol.state selftest
# exit 0; three REPRODUCED assertions OK; run3.log SHA-256
# dfe898ec72860a1727fee1ecfa05b6bd771614d0bc8be8e8b871654f23694e15
```

The three assertions reproduce finding 1, finding 4, and the unchecked Data/
assembled-cache suffixes in finding 2; every started worker was repaired and
quiesced. Independent `git diff --check` and
`tools/h4pedant/h4pedant src/holyhammer` passed. No broad/full gate was run.
Only this review section and `/tmp` evidence were written; implementation,
PROGRESS, branches, worktrees, and commits were not changed. Acceptance
criteria 1–3 remain incomplete.


## Fourth independent rereview after the latest Sol fixes — 2026-09-09

**CHANGES REQUIRED. The current source is not approved.** I reread both
applicable AGENTS files, TASK_18, the complete Phase 4 plan, every referenced
predecessor contract, and the complete REVIEW/FIXES/HANDOFF_18 history. I
inspected every changed implementation, signature, Holmakefile, probe, and
selftest hunk. Every implementation/test hash listed by Sol in the latest
handoff still matches. Here `S`, `B`, `D`, `A`, `C`, and `L`
denote `hhLearnSession.sml`, `hhLearnBase.sml`, `hhLearnData.sml`,
`hhLearnAssemble.sml`, `hhLearnCache.sml`, and `hhLearn.sml` under
`src/holyhammer/`.

### Actionable finding

1. **P1 — Cancellation is still not bounded through the actual corpus and
   filesystem work.** The newly counted callbacks show that a callback can
   stop a traversal at selected interior points; they do not establish a
   bounded interval before the first callback, between callbacks that bracket
   a monolithic helper, or after the final callback. Concrete remaining paths
   include:

   - `decode_evidence_with_checkpoint` opens and parses the entire JSON input
     before its first callback (`D:1907–1915`). A 4-MiB malformed input with a
     callback that always raises completed parsing/rejection with **zero**
     callback calls. On valid input, callback-blind JSON-to-record conversion
     and the canonical re-encoding remain after earlier inspections. Encoding
     itself traverses the evidence only to count callbacks, then constructs a
     complete JSON tree and runs `JSONPrinter.valueToString` before the next
     callback (`D:1495–1507,1510–1569`). Thus cancellation arriving during the
     parser, object construction, or printer waits for an input-sized
     primitive.
   - Cache publication finishes byte conversion and then performs directory
     creation, whole-string temporary write, callback-blind validation, and
     atomic publication with no further callback (`C:1114–1140`). The focused
     probe first measured the exact callback count for an assembled artifact
     containing one 100,000-feature nested row. On a second publication it
     made cancellation pending immediately after the final observed callback;
     the complete validated cache file was nevertheless published and the API
     returned success. This is a disk operation after the last cancellation
     checkpoint, not a cosmetic missing stage label.
   - Base extraction calls `mlFeature.sfea_of_goal_in`, constructs the complete
     dependency resolution lists, and builds aliases for one theorem before
     its next callback (`B:510–575`). One theorem's term/features/dependencies
     are not a bounded unit. Runtime inventory capture also precedes the first
     callback in `load_with_validation_checkpoint` (`B:933–947`). The new
     chunked Base file reader is bounded and the independent probe confirms
     that improvement, but it does not bound these feature walks.
   - The worker reads and replays the whole committed journal through the
     callback-blind `hhLearnAssemble.read_committed` before its first bounded
     work check in both request validation and materialization
     (`S:1545–1555,1570–1583`; `A:85–105`). Assemble also inherits Data's blind
     canonical encoder through its source/key identity construction.
   - Learn still invokes input-sized nested helpers inside nominally checked
     outer passes. For example, `valid_candidate_name` linearly scans all
     aliases with `List.exists` (`L:594–600`) before the enclosing
     `checked_all` callback, while equal observation/source rows are merged by
     callback-blind Data constructors between callbacks (`L:625–658`). A
     single candidate or proof row can contain corpus-sized aliases,
     witnesses, premises, and sparse structures.

   Thread the checkpoint into the parsers/printers, nested constructors and
   merges, feature/dependency extraction, committed-journal replay, and
   chunked validated publication itself. At minimum, invoke a checkpoint before
   every potentially large operation and after it; where the operation is
   itself input-sized, replace it with a callback-aware/chunked implementation.
   Add regressions for cancellation already pending at codec entry and arriving
   after the last conversion callback but before publication. The current
   midpoint callback-count tests at `selftest.sml:13844–13929` cannot detect
   either defect.

### Disposition of the four requested prior findings

- **Request-specific materialization isolation: closed.** Each prepared request
  is now validated under its own `Exn.capture` against only the accepted prefix
  (`S:1893–1906`); preparation and validation failures are attributed to their
  own work item (`S:1915–1959`), and only accepted items enter the combined
  materialization (`S:1963–1986`). The landed production regression passed and
  established that the malformed ticket fails while both valid tickets commit
  exactly once.
- **Bounded cancellation across Data/Cache/Base/Assemble/Learn: not closed.**
  Finding 1 gives runtime reproductions in Data and Cache and
  source-authoritative worker-path examples in all five requested layers.
- **Callback exception provenance: closed where the callback is reached.**
  Data, Cache, Base, and Assemble now privately tag callback exceptions while
  crossing their malformed/rebuild/`CacheFailure` handlers and rethrow the
  original exception. The Base provenance regression passed. The malformed
  Data probe does expose a related boundedness problem—parsing can fail before
  the callback is ever called—but I found no remaining fallback that catches
  an exception actually raised by a callback and changes its provenance.
- **Materialization retry backoff in both worker branches: closed.** The
  prepared branch checks `materialize_retry_at` before taking queued work
  (`S:2097–2109`), and the no-prepared/fresh-queue branch performs the same
  check (`S:2113–2130`). `immediate` is derived only from an explicit flush.
  The landed prepared-batch 30-second-deadline regression passed; inspection
  confirms the corresponding fresh-queue branch.

The store/writer identity, durable receipt/digest, ownership fencing,
per-record promotion, exact batch occupancy, immutable generation, nonblocking
publication, flush sharing, and worker-limit fixes remain sound on inspection.
The added signatures match their implementations and preserve legacy no-op
wrappers. I found no HolSmt, inference/serialization, heap-lifecycle, or later
Task19 public-control scope expansion.

### Regression, style, and broad-gate relevance

`git diff --check` and `tools/h4pedant/h4pedant src/holyhammer` pass on the
reviewed source. Sol's first broad-gate failure was relevant and resulted in a
real read-only store-handle fix. The second `upto-parallel` attempt is not a
semantic counterexample by itself, but it is also not a pass: two Base fixture
children in the affected HolyHammer harness exhausted Poly/ML store. Because
this task changes Base/cache traversal allocation and the mandatory affected
harness, that failure cannot simply be counted as irrelevant acceptance
evidence. A clean required broad gate remains outstanding after the P1 fix.
The focused passes below do not replace it.

### Independent execution evidence

Evidence is in `/tmp/task18-astra-fourth/`. Both fixtures import the current
production HolyHammer objects, were built with repository `bin/Holmake`, and
were run via generated standard HOL selftest executables, never by piping SML
into HOL.

The authoritative focused fixture ran the four governing regressions selected
from the landed `selftest.sml`:

```text
hhLearnData construction cancellation is bounded in-view                 OK
hhLearnData merge cancellation is bounded in validation                  OK
hhLearnData codec cancellation is bounded in nested rows                 OK
hhLearnCache source conversion cancellation is bounded in-view           OK
hhLearnCache decode cancellation is bounded in nested rows               OK
hhLearnBase preserves public callback exception provenance               OK
hhLearnSession isolates request-specific shared load failures            OK
hhLearnSession prepared work respects materialization retry time         OK
```

It exited 0. `run.log` SHA-256 is
`3e272d80eb67e89f11fbf02cd2458090cc98139ea1a4c44b1ab69229369ac597`.
The additional source-authoritative boundary probe also exited 0:

```text
REPRODUCED: evidence parser processes corpus before first checkpoint     OK
base file read checkpoints before parsing                               OK
REPRODUCED: cache publishes after its final cancellation checkpoint     OK
```

Its `cancellation-run.log` SHA-256 is
`d3a3d416620a3e29f566bc62c803896cbf4961df6211a7865a18c536562492da`.
The probe source hash is
`39d8c7dde59394449cee71e4a2816f0d70dbe2c2d89e847c7092f042cf35ff84`.
Only this review section and `/tmp` evidence were written. No implementation,
`PROGRESS.md`, branch/worktree, or commit was changed. Acceptance criterion 1
and the task's bounded-cancellation scope remain incomplete.

## Fifth independent rereview after bounded-cancellation fixes — 2026-09-09

**CHANGES REQUIRED. The current source is not approved.** I reread both
applicable AGENTS files, TASK_18, the governing Phase 4 sections, predecessor
contracts, and the complete REVIEW/FIXES/HANDOFF_18 history. I inspected every
current changed implementation, signature, Holmakefile, probe, and selftest
hunk across portable JSON, `mlFeature`, Data, Cache, Base, Assemble, Learn,
Store, Session, inventory, and the POSIX filesystem helper. All 27 source
hashes remained unchanged throughout this review and are recorded in
`/tmp/task18-astra-fifth/source-hashes.txt`.

### Actionable findings

1. **P1 — The actual Session human-projection path still bypasses the new
   callback-aware feature and Data APIs.** `hhLearnSession.sml:1326–1327`
   defines `captured_goal_features` with the legacy
   `mlFeature.sfea_of_goal_in` wrapper. Both named and anonymous worker
   contributions call it (`1336`, `1392`), and anonymous work first performs
   the callback-blind `hhLearnData.goal_id_in` traversal (`1391`). They then use
   the legacy `document_of_captured`, `dependency_evidence`, `source_witness`,
   `fact_record`, `source_proof`, `proof_observation`, and `compatibility`
   constructors (`1337–1422`). The only Session callback is after the entire
   contribution (`1496–1502`); moreover, `checkpoint_action` alone is a test
   action, not the live-ticket check in `bounded_work_checkpoint`. Cancellation
   therefore cannot stop a large goal/identity/feature/dependency projection
   until all of it has completed and validation begins.

   This is not an inferred call-graph edge: the changed
   `hhLearnSessionProbe.sml:138–143` itself can instrument the worker only by
   replacing the exact legacy call. The source-authoritative probe independently
   asserted that the production Session contains that call once and contains
   no `sfea_of_goal_in_with_checkpoint` call. Thread a live-request checkpoint
   through `prepare_work`, both contribution builders, feature/goal identity
   extraction, and all nested Data construction. Land a worker regression that
   cancels strictly inside a large captured goal/dependency projection, rather
   than testing `mlFeature` directly or waiting until `AfterHumanCapture`.

2. **P1 — Even apart from the missing Session wiring, the new “checkpointed”
   APIs still contain input-sized blind intervals.** Representative intervals
   on the claimed paths are:

   - JSON string finalization performs a complete callback-free
     `List.rev`/`CharVector.fromList` in `JSONParser.sml:37`; arrays and objects
     similarly use unchecked reversals at `176` and `203`. The printer has an
     unchecked piece-list reversal at `JSONPrinter.sml:132` and constructs an
     arbitrary-size `IntInf` string before chunked output (`40,93`). A public
     API probe made cancellation pending on the parser's final callback for a
     1-MiB string; parsing and full string construction still returned
     successfully.
   - `mlFeature.sfea_of_goal_in_with_checkpoint` brackets, but does not check
     inside, the complete `feature_variant_input` fingerprint at
     `mlFeature.sml:342`. That helper uses callback-free term/type encoding,
     `Term.write_raw`, maps, reversals, and concatenations. A 20,000-assumption
     probe made cancellation pending at the callback immediately before this
     fingerprint and observed it only at the callback after the full
     fingerprint. Other nominal units still include input-sized
     `term_size`, term comparisons, and growing string concatenations.
   - Data's goal/saved identity machinery remains callback-blind
     (`hhLearnData.sml:228–488`). Checked leaf constructors exist privately,
     but the signature exposes only their no-op wrappers, so Session and Base
     cannot thread cancellation into them. Even the private bounded sort used
     there finishes splits with unchecked `rev` (`566–568`).
   - Base still calls those legacy identity/document/dependency/witness/fact/
     proof constructors (`hhLearnBase.sml:463,535–571,1032–1045,
     1136–1217`), hashes a complete artifact with callback-blind `sha1_text`
     inside checked loading (`1000`), and recomputes a whole theorem
     fingerprint through callback-blind `feature_variant_input`
     (`1096–1108`). A checkpoint on the enclosing row does not bound any one
     of those operations.
   - Assemble's supposedly checked evidence digest calls its local
     callback-blind SHA1 (`hhLearnAssemble.sml:125–126`), revision identity
     invokes callback-blind `aiLib.mk_fast_set` (`144–149`), and assembled-key
     construction hashes the full active identity without a callback (`438`).
     Cache encoding still obtains list lengths before any element callback
     (`hhLearnCache.sml:405–409`), while key canonicalization/digests and cache
     path construction remain callback-blind (`88–98,1101–1107`).
   - Learn's checked source-proof sort calls a comparator which rebuilds a
     potentially dependency-sized source key (`hhLearn.sml:652–659` via
     Data's `source_proof_compare`), and checked projection invokes the legacy
     callback-blind `source_proof_projection` (`758`). Runtime inventory's
     checked merge sort also performs unchecked whole-list reversals
     (`hhTheoryInventory.sml:585–589`). Store replay's checked observation
     search first constructs all projected observations through that same
     legacy projection (`hhLearnStore.sml:331–349`).

   These are the same first/between/final-callback defect identified in the
   fourth rereview, not a request for instruction-level polling. A single goal,
   proof, list, cache key, artifact, or journal evidence bucket can scale with
   the corpus. Replace input-sized primitives with checked/chunked forms and
   carry one coherent callback contract through nested constructors and
   comparisons. Add final-callback-pending regressions; the landed tests at
   `selftest.sml:13844–14004` cancel at early or midpoint callback counts and
   cannot detect these suffixes.

3. **P1 — Store cancellation is ignored during all reversible commit work
   after lock acquisition.** `hhLearnStore.sml:792–806` polls cancellation
   while acquiring locks. Once the external lock succeeds, `820–887` performs
   a whole-file `read_text`, callback-blind replay, exact deduplication,
   transaction encoding, and finally `write_all`/`fsync` without another poll.
   The injected production-Store probe made `cancelled` become true as the
   external `try_lock` returned success. The writer nevertheless performed
   both write and sync, returned `Durable`, and produced a clean journal. At
   Session level a `Durable` outcome immediately clears the ticket's cancelled
   flag and overwrites it with `WorkCommitted`
   (`hhLearnSession.sml:1703–1711,1764–1773`), so this cancellation is wholly
   erased.

   A commit that has begun irreversible output must indeed finish sync and be
   reported durable; polling after that boundary would falsify reality. But
   the current no-cancellation boundary is advisory-lock acquisition, long
   before the first irreversible write. Check/chunk cancellation through
   journal read/replay/deduplication/frame construction and once immediately
   before the first write. If cancelled before that point, release the locks
   and return the exact pending request as `NotDurable ... Cancelled`; after
   the first write, do not poll and preserve the current truthful durable
   receipt. Land both sides of that boundary in a worker/store regression.

### Prior findings, semantics, maintainability, and scope

The earlier ownership fencing, provisional promotion, malformed-request
isolation, coherent store/writer identity, materialization backoff, batch
occupancy, prompt memory publication, durable digest/receipt, failed-selection
retention, shared flush, limit validation, and retryable-I/O retention fixes
remain sound on inspection. Callback exceptions are preserved where callbacks
are actually reached. Cache publication and `hhPosixFS` now have the correct
shape: checked/chunked temporary construction and validation, one final check
immediately before rename, and no cancellation callback after rename while
required directory synchronization completes (`hhLearnCache.sml:1114–1125`,
`hhPosixFS.sml:118–124`). Thus no false post-rename cancellation finding is
made; findings 1–3 concern work before the irreversible boundary.

The repeated private implementations of checked map/sort/reverse/concat/hash
across modules are already diverging (checked wrappers calling old wrappers,
uninstrumented terminal reversals, and two SHA1 implementations with different
contracts). This is now a demonstrated maintainability cause of findings 1–2.
A small shared bounded-traversal layer or coherent module-level projection API
would be preferable to adding more outer callbacks. I found no unrelated
HolSmt, inference/serialization, heap-lifecycle, or Task19 control expansion.
No query/publication mutex is held by the inspected feature, training, or disk
work, and foreground publication still uses `trylock`.

### Independent execution and acceptance

Evidence is under `/tmp/task18-astra-fifth/`. A generated HOL selftest imported
current production modules, was built by repository Holmake, and ran through
the standard generated `bin/hol` executable. It exited 0 with all four
assertions:

```text
REPRODUCED: Session projection selects callback-blind feature API       OK
REPRODUCED: JSON string finalization has no cancellation checkpoint     OK
REPRODUCED: mlFeature fingerprint waits until the next checkpoint       OK
REPRODUCED: Store ignores cancellation acquired before reversible work  OK
```

`run4.log` SHA-256 is
`ebe7b5bd0d3babf51e1871cd63b6d52a3d0cd056bb860e36161fd8177333443a`.
The authoritative portable JSON selftest was rebuilt with the required early-
directory heap mode and then exited 0; all existing and three new JSON
assertions passed (`json-run2.log` SHA-256
`d8a99bbbcd87b01fdb4420b9ddfdddadb42d3d9569194e4ed31bff4161d4cbba`).
An initial execution encountered a missing dangling `HOLset.ui` build artifact;
`src/portableML` was rebuilt with `--poly_not_hol` and the unchanged test was
rerun successfully, so that attempt is not claimed as a source result.

`git diff --check` and `h4pedant` over all three affected directories passed.
No broad/full gate was run: Sol's latest round also has no passing required
broad gate, and the P1 defects make one non-dispositive. Only this review and
`/tmp` evidence were written; implementation, `PROGRESS.md`, branches,
worktrees, and commits were not changed. TASK_18 acceptance criteria 1 and 3,
and the fourth-rereview bounded-cancellation finding, remain incomplete.

## Sixth independent rereview after Sol's latest fixes — 2026-09-09

**CHANGES REQUIRED. The current source is not approved.** I reread the
applicable AGENTS files and HOL4 skill, TASK_18 and its governing plan sections,
the referenced predecessor contracts, and the complete REVIEW/FIXES/HANDOFF
history. I inspected every changed implementation, signature, build, probe and
test hunk across Session, Store, portable JSON, both Term kernels, `mlFeature`,
Data, Cache, Base, Assemble, Learn, inventory and the POSIX helper. The tree is
still based on `ebe5e8461122cb7394752c29265c0f843c4c079c` with 29 modified
source/test files and no implementation commit.

### Actionable findings

1. **P1 — The callback-aware Data boundary still contains corpus-sized blind
   work, including on the real Session and Store paths.** This is not only a
   missing outer stage callback:

   - `hhLearnData.sml:1221–1226` calls callback-blind `subject_consistent` and
     `subject_equal` from `fact_record_with_checkpoint`. Those functions rebuild
     and compare complete subject identities and statements through no-op
     wrappers (`804–813`), despite checked fact/subject comparison helpers
     already existing nearby. Session invokes this constructor for an actual
     named human contribution at `hhLearnSession.sml:1415`; Base also invokes it
     at `hhLearnBase.sml:632,1134,1248`.
   - Canonical witness sorting is nominally bounded, but its comparator is raw
     `String.compare`, and the post-sort duplicate pass compares arbitrary names
     without a checkpoint (`hhLearnData.sml:821,869–881`). One nominal witness
     is therefore not a bounded unit.
   - Checked evidence decoding falls back to the complete legacy canonical
     parser/validator. `scope_of_json_with_checkpoint` invokes callback-blind
     `descriptor_node` and `scope_of_nodes` (`2549–2552`), while checked fact and
     goal decoders invoke `historical_fact`, `validate_structural_goal`, and
     `validate_statement_scope` (`2554–2587`). Those legacy functions perform
     recursive frame parsing, whole-list reversals/maps/concatenations, string
     comparisons, graph searches and hashes with no callback (`81–176,
     2289–2345`). Store journal replay reaches this decoder at
     `hhLearnStore.sml:415,422,430`, so Store's new `poll` is not genuinely
     bounded throughout reversible replay.
   - `merge_evidence_with_checkpoint` similarly reconstructs its descriptor via
     callback-blind `compatibility`, and its checked outer filters call blind
     `variant_applies`/`scope_applies`; the latter use nested whole-scope/witness
     `List.all`/`List.exists` scans (`hhLearnData.sml:1512–1538,1888–1921`). Its
     inactive test then uses four unchecked whole-list `length` traversals
     (`1931–1938`). Assemble uses this exact merge API at
     `hhLearnAssemble.sml:526,579`.

   The public production-module probe under `/tmp/task18-sixth-data-gap/`
   constructs a fact whose structural statement is 1,932,911 bytes. It makes
   cancellation pending at the entry callback of
   `fact_record_with_checkpoint`; the constructor performs all of the blind
   subject consistency/equality work and observes cancellation only at its
   second, final callback. The exact `Stop` escaped with `calls=2`, and the
   assertion passed. Thread checked helpers through these nested validators,
   predicates and comparisons rather than calling their legacy wrappers. Add
   a named worker projection regression and a checked journal-decode/merge
   regression that make cancellation pending immediately before these actual
   inner operations. The current final-return test sets pending near the end of
   the whole evidence call, after this work has already completed, and cannot
   close the gap.

2. **P1 — The required HolyHammer harness failure is a deterministic stale
   interrupt regression, not a pre-existing abrupt-child or loader failure.**
   `hhLearnStore.sml:904–921` changed commit reads to use the already-open
   descriptor and added an unconditional `lseek`. The existing real-interrupt
   assertion still creates a FIFO and waits for *two* descriptors before
   interrupting (`selftest.sml:4045–4058`), matching the old separate
   `read_text` implementation. The new reader has only one state descriptor;
   moreover its `lseek` on the FIFO fails immediately with `PersistenceIO:
   Illegal seek`. The worker therefore terminates during the five-second wait,
   after which the unguarded `Thread.interrupt read_worker` raises Poly/ML's
   `Thread "Thread does not exist"` and aborts the harness before any interrupt
   assertion runs.

   This was reproduced in a reduced Store-only authoritative selftest and then
   isolated in `/tmp/task18-sixth-thread-diagnostic/`: immediately before the
   interrupt, `opened=false`, the result was already present, and the worker was
   inactive. `/tmp/task18-sixth-fifo-min/` independently used only the public
   production Store API and confirmed the completed inactive worker's exact
   `PersistenceIO: Illegal seek`. Replay-only, maintenance-only, their combined
   sequence, and a thread control all pass, disproving attribution to the prior
   abrupt-child test. Merely checking `Thread.isActive` would hide the lost
   assertion and remains racy. Restore a valid deterministic blocking-read
   seam (or otherwise update reader and test coherently), synchronize before
   interrupting, and require the intended `Cancelled` outcome and descriptor
   cleanup. A clean affected harness and mandatory broad gate are required.

### Fifth-review disposition

- **Live Session wiring is fixed at the outer API level:** `prepare_work`
  creates one live-ticket checkpoint and passes it through named and anonymous
  projection. It is not sufficient to bound the nested Data calls in finding
  1.
- **Entry/unit/final callback coverage is not closed:** finding 1 gives both a
  production runtime reproduction and multiple source-authoritative live call
  paths that still invoke no-op legacy helpers.
- **The direct Store write boundary is otherwise correct:** Store polls after
  lock acquisition through its own read, replay, deduplication and encoding
  calls, checks once immediately before tail preservation/first write, returns
  the exact pending request on pre-boundary cancellation, and performs no poll
  after entering the irreversible region. The prewrite/postwrite regressions
  exercise the two receipt outcomes. Its claimed bounded reversible traversal
  still inherits Data's decoder gaps from finding 1.

The prior ownership, provisional promotion, request-isolation, coherent-handle,
retry/backoff, exact-batch, durable-receipt/digest, failed-selection, flush,
limit-validation and immutable-publication fixes remain sound on inspection.
Callback exceptions retain provenance where a callback is actually reached.
No query/publication mutex surrounds the feature/training/filesystem work, and
foreground generation acquisition still uses `Mutex.trylock`. I found no
unrelated HolSmt, inference/serialization, heap-lifecycle or Task19-control
scope addition.

### Independent evidence and checks

Both new probes imported the current production objects, were built with
repository `bin/Holmake`, and ran through `bin/hol ... run
--holstate=bin/hol.state`, never by piping SML into HOL:

```text
/tmp/task18-sixth-data-gap: build 0, run 0
  statement_size=1932911 calls=2
  REPRODUCED: checked fact construction has an input-sized blind gap  OK
  run.log SHA-256 f7ee49ec16a4b888b9c85b759f261f7a011e3d179e3fd0771bb2ba6d7d2b6cd5

/tmp/task18-sixth-fifo-min: build 0, run 0
  PersistenceIO: Illegal seek
  REPRODUCED: FIFO replay worker dies before interrupt  OK
  run.log SHA-256 9642233167d1c6bdf958677ecb9cdd18d545af5d879787aaa7f6713ccc475bc5

/tmp/task18-sixth-thread-diagnostic: build 0, expected failing run 1
  error ... Thread "Thread does not exist"
  run.log SHA-256 ef2b4ee18f50b425d06cc2bd6810b807d178ada335dbca81ef4d4604f4e0727a
```

`git diff --check` and `tools/h4pedant/h4pedant` over portable JSON,
machine learning and HolyHammer pass. Current-source SHA-256 values for all 29
changed files are in `/tmp/task18-sixth-current-hashes-sorted.txt`; the key
reviewed hashes are:

```text
8a04cb386646f6d5efa9cd5f9aeb4ffef7836012bf1dc0cb27d0b0bcd860f52c  src/holyhammer/hhLearnData.sml
ef6ecc7aee985580e4932892d6637c75f4d116dee38cc918b58637fd4a306ec8  src/holyhammer/hhLearnStore.sml
70dd43a251e7098a6f1c80f233a3c70cbf4c5e194c45a90a5f23d8155dd1507e  src/holyhammer/hhLearnSession.sml
fe898a51db0d486d9512ebe7571520a91a96c122fe744bac598443721db5d384  src/holyhammer/selftest.sml
```

No implementation, `PROGRESS.md`, branch/worktree or commit was changed. Only
this review section and `/tmp` evidence were written. TASK_18 acceptance
criteria 1 and 3, the bounded-cancellation requirement, the affected
HolyHammer harness, and the required broad gate remain incomplete.

## Seventh independent rereview after the sixth-rereview fixes — 2026-09-10

**CHANGES REQUIRED. The current source is not approved.** I reread both
applicable AGENTS files and the HOL4 skill, TASK_18 and its governing plan
sections, the referenced predecessor contracts, and the complete REVIEW,
FIXES, and HANDOFF history. I inspected every current changed implementation,
signature, build, probe, and selftest hunk across both Term kernels, portable
JSON, `mlFeature`, inventory, Data, Cache, Base, Store, Assemble, Learn,
Session, the POSIX helper, and all affected tests. The implementation remains
based on `ebe5e8461122cb7394752c29265c0f843c4c079c`; no implementation commit
exists.

### Actionable finding

1. **P1 — The replacement FIFO regression is still not synchronized to the
   blocking `readVec`, and can pass without executing any read at all.**
   `selftest.sml:4069–4074` claims that one open state descriptor plus an absent
   result proves the worker is blocked in `readVec`. It does not. The descriptor
   becomes visible as soon as `open_lock` returns at
   `hhLearnStore.sml:1041`. Before `readVec` at `920–935`, the worker must still
   execute the post-open checkpoint, `fstat`, the read-loop entry checkpoint,
   and normal scheduling points. The observer interrupts immediately upon
   noticing the descriptor; there is no acknowledgement from inside the read
   and no requirement that the condition remain stable for any interval.

   This is observable, not merely theoretical. I ran the unchanged reduced
   production Store harness under `strace -ff`. The FIFO worker trace
   `/tmp/task18-seventh-strace.57825` is exactly:

   ```text
   openat(.../hhstore-interrupt/state, O_RDWR|O_CREAT, 0600) = 42
   close(42) = 0
   +++ exited with 0 +++
   ```

   There is no `read` or `lseek` syscall between open and close. Nevertheless
   the harness exited 0 and printed
   `hhLearnStore releases replay input after an actual interrupt ... OK`.
   The later `lseek`/empty `read` in the main trace is the reuse commit after
   the FIFO has been removed and recreated as a regular file. Thus the exact
   race left by the sixth rereview is now a false-positive passing test rather
   than a dead-thread failure.

   The implementation shape itself is corrected: `regular_descriptor` uses
   `fstat`, `read_all_with_checkpoint` seeks only regular descriptors, the
   nonregular path reaches production `Posix.IO.readVec`, and cleanup/reuse are
   protected. The ordinary reduced run also reaches all Store assertions and
   passes. What remains required is a deterministic seam proving entry into the
   actual blocking read before interruption (or an equivalent production-path
   synchronization), while retaining the exact `Cancelled`, no-write/no-sync,
   descriptor/lock cleanup, and writer-reuse assertions. Merely observing the
   open descriptor, sleeping, or guarding `Thread.interrupt` with
   `Thread.isActive` does not establish that property.

### Sixth-rereview disposition and prior findings

- **Data boundedness is closed.** Checked recursive parsing, canonical
  type/term/goal validation, subject consistency/equality, checked string
  comparison, scope/variant predicates, retained decoding, evidence merge,
  and the Session/Base/Store production callers retain the live callback. The
  current production-object large-subject and journal replay/merge probe exits
  0 with both assertions OK. I found no remaining input-sized legacy wrapper
  on those claimed checked paths.
- **Store implementation is corrected, but its required synchronized
  regression is not.** The finding above leaves the sixth-rereview Store item
  and acceptance criterion 1 open.
- The earlier ownership, provisional promotion, request-isolation,
  coherent-handle, retry/backoff, exact-batch, durable-receipt/digest,
  failed-selection, flush, limit-validation, immutable-publication, callback
  provenance, and pre-write cancellation fixes remain sound on inspection.
  Foreground acquisition still uses `Mutex.trylock`, and feature/training/disk
  work is not performed while holding the ordinary query/publication mutexes.
  I found no HolSmt, serialization/inference, heap-lifecycle, or Task19-control
  scope expansion.

### Execution, timeout, and source freeze

Fresh/current-source targeted evidence:

```text
/tmp/task18-sixth-data-gap: Holmake 0, run 0
  checked fact construction stops before nested large subject work       OK
  checked journal decode and merge cancel inside nested evidence         OK
  run SHA-256 de877fc813cc7aea38563a2b826ec2bffe76e11a4d2c973ada53e204e524c5f4

/tmp/task18-sixth-thread-diagnostic: Holmake 0, ordinary run 0
  all replay, maintenance, FIFO, cleanup, and reuse assertions           OK
  run SHA-256 4fbceb455aca960c697bcf9c91e5c9f81910a237e03d45ba16e0df13d8a6b5b7

same Store executable under strace -ff: exit 0
  FIFO worker opened and closed its descriptor without a read syscall
```

I also rechecked Sol's 40-minute full-HolyHammer log. It contains no reported
assertion failure and includes the complete Store groups, but ends after
`hhLearnBase generator and loader share current classification`; it is an
external timeout, not a complete harness pass. A small current-source timing
probe took about 29 seconds for each of the tiny parent and child Base captures
(60.59 seconds total), which is consistent with substantial Base runtime but
neither proves a regression nor converts the timed-out run into a pass. The
required unchanged-source HolyHammer completion and subsequent
`bin/build -t --seq=tools/sequences/upto-parallel` gate therefore remain
outstanding.

`git diff --check` passes. The pre-review hashes in
`/tmp/task18-seventh-hashes.txt` still match all implementation/test files; key
values are:

```text
02c84c6416f1c30eaafa61adf0389df5e94faab7b4fe3011ca157a93697f25c1  src/holyhammer/hhLearnData.sml
768835cbaf076828fdbda1734038fb26621989d319fc096b3900060f3eb41370  src/holyhammer/hhLearnStore.sml
b358b8ff3ec5c2bf93c427983ce2a7ff11e57a95581648297c729997605567b5  src/holyhammer/hhLearnSession.sml
593246ae83a8fdc3b4ca9e94d0a10427d67b17de7340956e922ccd14194fcaed  src/holyhammer/selftest.sml
```

Only this review section and `/tmp` evidence were written. No implementation,
`PROGRESS.md`, branch/worktree, or commit was changed; no process remains.


## Eighth and final independent rereview — 2026-09-11

**APPROVED. No actionable findings remain.** TASK_18 acceptance criteria 1–3
are satisfied by the current uncommitted source and the recorded
current-source gates. I reread both governing AGENTS files and the HOL4 skill,
TASK_18 and its cited Phase 4 plan sections, the predecessor task/handoff
contracts, and the complete TASK_18 review/fix/handoff history. I audited every
changed source, signature, Holmakefile, probe, and selftest hunk in the 30-file
diff from `ebe5e8461122cb7394752c29265c0f843c4c079c`.

### Final-fix verification

- **Acknowledged FIFO cancellation is closed.** Store opens the state file
  nonblocking, classifies the descriptor with `fstat`, restores blocking mode
  only for the unchanged regular-file seek/read path, and uses libc `read` for
  a bounded nonregular retry path. The observer at
  `hhLearnStore.sml:1009–1016` can run only after a real syscall reports
  `EAGAIN`/`EWOULDBLOCK`; cancellation is polled before another attempt. The
  landed regression requires one acknowledged attempt, the exact empty pending
  request with `Cancelled`, zero writes/syncs, balanced process/file locks,
  FIFO reader closure via `ENXIO`, and clean regular-file reuse by the same
  writer. This is not the descriptor-count/scheduler race rejected in the
  seventh review.
- **Partially cancelled prepared work is closed.** The old prepared batch is
  restored only when `active_prepared` retained every original item
  (`hhLearnSession.sml:2099–2103`). Otherwise the reduced live batch is
  rematerialized and committed; cancelled evidence cannot be resurrected. The
  exact partial-retry cancellation regression passes.
- **Promotion retargeting is closed.** Successful preparation stores
  `queued_with_source destination work` (`hhLearnSession.sml:1622`), so a
  provisional request promoted against a sealed capture is validated, loaded,
  materialized, retained, and published against that sealed destination rather
  than its obsolete open source. The provisional named-work regression,
  including the unrelated post-capture theorem, passes through durable commit.

All earlier findings remain closed: retained-generation owner/selection
fencing, immutable request ownership, per-request preparation isolation,
coherent Store/Assemble handles, retry deadlines and batch bounds,
provisional/incomplete retention, post-append receipts, exact durable digest,
failed-selection recovery, multi-waiter flush, worker-limit validation,
nonblocking publication, bounded callback propagation and provenance, nested
Data validation, and the pre-write irreversible boundary. I found no feature
walk, learner construction, or filesystem operation under an ordinary query
or publication mutex, and no HolSmt, inference/serialization, heap-lifecycle,
or Task19-control scope expansion.

### Independent evidence

I built a fresh `/tmp/task18-astra-eighth` selftest against the current
production objects with Holmake and ran it through the generated `bin/hol`
runner under `strace -ff`. It exited 0 with both focused assertions `OK`:

```text
acknowledged syscall cancellation is exact and write-free                OK
same writer is reusable on a clean regular journal                       OK
read(5, ..., 65536) = -1 EAGAIN (Resource temporarily unavailable)
openat(.../state, O_WRONLY|O_NONBLOCK) = -1 ENXIO
```

The test also observed zero pre-reuse writes/syncs, lock/unlock counts `1/1`,
exact `PendingRequest {epoch = 0, operations = []}`, clean epoch/sequence
`0/0`, and lock/unlock counts `2/2` after same-writer reuse. Its run-log
SHA-256 is
`55423be5b6ff338f5bbb0227da3ae5a448d076e537a0d403b48bc78a576cf913`.

I independently normalized and counted the supplied complete-suite log:

```text
/tmp/task18-seventh-full.log
SHA-256 53b732faaad151c5963a0c4e3929b3c9ce5eed840a96dc8c92b70973f978450a
1982 OK, 0 FAILED, process exit 0, real 14549.91s
```

It includes the corrected FIFO, partial-retry cancellation, provisional
promotion, all other Task18 assertions, and all preceding HolyHammer groups.
The negative Poly/ML type diagnostics are the expected configuration-isolation
fixtures whose owning assertions pass; there is no uncaught failure.

The subsequent broad log is also valid and is the stronger source-freeze
check: its run began after the final probe-only line split and no changed file
has a later timestamp.

```text
/tmp/task18-seventh-broad.log
SHA-256 71c3b1f6f1a646dd5f2b71bbbf406a0dac1407a713c5af9690f21e31ed16bf05
src/holyhammer/selftest.log (237m) OK
Hol built successfully.
```

Thus acceptance criterion 1 has deterministic concurrent stale-view, lock,
cancellation, retry, save/change/restore, and compatibility coverage;
criterion 2 has the audited lock separation and automatic batching tests; and
criterion 3 has one-invocation retention, exact pending-work recovery, and
separate memory/durable diagnostics and receipts.

`git diff --check`, changed-source tab/trailing-whitespace checks, and
`tools/h4pedant/h4pedant` over portable JSON, machine learning, and
HolyHammer all pass. Key current hashes match the handoff:

```text
18695e3b79a0aa9abee904d4cffdb51e60fd535c2f906a6acf262720921bb202  src/holyhammer/hhLearnStore.sml
3dac1fce9a4b8123ebcdfb08b028cf34f3952ed48dddeff6acb0a835307a8d13  src/holyhammer/hhLearnSession.sml
cf95ce5b48c2c43edce348d02efc9d9f5fb14fcf6947ddbfadc8dfcea4159c0c  src/holyhammer/hhLearnSessionProbe.sml
a1ec5bd8b4775ca872ed413103e3100a92b4686f57ecfe7fba24cd6cb25a1058  src/holyhammer/selftest.sml
```

The broad gate supplies the required standard-kernel and library integration
coverage on Linux. The changed experimental-kernel `Term.uo` target was also
rechecked with `--holstate=bin/hol.state0` and exits 0; its object postdates
the unchanged current source. No macOS runner was available; the macOS
persistence path is therefore **unverified, not claimed passed**. Source
inspection confirms that the new errno lookup deliberately supports Linux
`__errno_location` and macOS `__error` and does not introduce an unlocked
fallback.

No implementation file, `PROGRESS.md`, branch, or commit was changed during
this rereview. Only this review section and disposable `/tmp` evidence were
written.
