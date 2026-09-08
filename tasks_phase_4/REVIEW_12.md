# TASK_12 independent review

Initial disposition: **NOT APPROVED — two blocking findings.**

Reviewed the shared checkout against approved Task11 HEAD
`0d937a6a73ee2caa336e14842a02fa5cd1bf2a49`. This review covers the entire
actual diff in `Holmakefile`, `hhLearnStore.sig`, `hhLearnStore.sml`, and
`selftest.sml`, plus the untracked 111-line `store-process.sml` helper.
Read root and HolyHammer `AGENTS.md`, TASK_12, HANDOFF_12, the referenced
plan sections (including §§1–4), TASK_11, and the Task09 filesystem adapter.
No FIXES_12.md was present.

No agents, branches, worktrees, baseline merges, implementation edits, or
commits were made. Additional reproduction code lives only in `/tmp`.
PROGRESS and fix dispatch remain with the parent.

## R1 — P2: interrupted replay leaks its separately opened input descriptor

Location: `src/holyhammer/hhLearnStore.sml:630`, called with restored
interrupt attributes at line 711; `src/holyhammer/hhPosixFS.sml:16–36`.
The recovery path at `hhLearnStore.sml:561–566` uses the same unsafe
stream helpers.

Trigger: interrupt the committing thread after `hhPosixFS.read_text` has
opened the journal and before `TextIO.inputAll` returns. That function
has no exception cleanup around its input stream. The new writer's
handler closes `state_fd`, but the reader opened a second descriptor
which that handler does not own. Recovery's `write_text` likewise leaves
its output stream open if output/flush is interrupted or fails;
`sync_path` also opens its descriptor before installing its handler while
the caller is interruptible.

Reproduced through an isolated Holmake `selftest.sml` harness against the
current source. A FIFO supplies an observable blocking-read failpoint:
wait until the writer has opened both state descriptors, deliver an
actual `Thread.interrupt`, and inspect `/proc/self/fd` after the request
finishes. The result is `PersistenceIO Interrupt`, with **one journal
descriptor still open**. The writer's own descriptor and locks are
released, and another commit through the same writer succeeds. Both
descriptors had close-on-exec set before interruption; inheritance is
not the failure observed here. The FIFO is test synchronization, not a
request to support FIFO journals: an exception during a regular-file
read follows the same missing-cleanup path.

Impact: cancelled/failed replay and recovery can retain OS resources;
repetition can exhaust descriptors. The implementation does not satisfy
the required exception/interrupt-safe resource ownership contract.

Required fix: make the I/O used by replay and preservation bracket its
own descriptors/streams, masking acquisition-to-cleanup installation and
release transitions, while keeping the actual I/O interruptible. Add a
deterministic interruption regression which checks descriptor release
and subsequent writer reuse. Do not mask the whole replay or repair.

Basis: TASK_12's cancellable writer and I/O-failure scope, acceptance 3,
plan §§9.2–9.3 and 12.1, and the review instruction that cleanup must
exist before interruptible work. This is a gap in newly introduced use
of the shared adapter, despite that helper predating this diff.

## R2 — P2: actual interrupt cancellation is converted into a retryable I/O error

Location: `src/holyhammer/hhLearnStore.sml:716–740`, particularly the
catch-all handlers at 716–721 and retry dispatch at 731–740.

Trigger: a caller uses `Thread.interrupt` to cancel a commit with more
than one attempt while it is waiting locally, waiting on an external
lock, or performing interruptible commit work. The handlers turn
`Interrupt` into `PersistenceIO`; `run_attempts` treats that as transient
and starts another attempt. Only the explicit `Cancelled` result stops
the retry loop. With the usual one-shot interrupt attributes, the
interruption has already been consumed.

Reproduced with actual threads and bounded barriers: one thread owns the
writer's local mutex; a second has demonstrably failed `Mutex.trylock`
and reached its next cancellation poll. Interrupt the waiter, observe
it start another attempt, then release the holder. The interrupted
waiter returns **`Durable`**. A separate reproduction interrupts at an
injected synchronization barrier: the sync callback is subsequently
called again and the request returns `Durable`. That latter result did
perform a successful fsync; the defect is lost cancellation, not a false
claim about an unsynchronized frame.

Impact: interrupting a waiting request does not cancel it; the request
can resume and commit after the user has cancelled the worker. Existing
tests only toggle the `cancelled` callback and therefore miss this path.

Required fix: preserve interrupt cancellation through cleanup and return
the typed cancelled/pending outcome without automatic retry. Cover an
actual interrupted waiter with a bounded barrier and verify that it
finishes before lock release and does not subsequently write. Keep
ordinary transient I/O retry behavior.

Basis: TASK_12 cancellable acquisition and acceptance 3, plan §§9.2 and
12.1, and the explicit interrupt-safe/cancellation review requirements.

## Criteria and remaining source assessment

| Contract | Assessment |
|---|---|
| Real concurrent processes and alias paths | Covered by real exec'd children using real/symlink/`..` paths, with readiness barriers and bounded waits. The first-creation race uses different identity hints; the separate-process exact retry checks unchanged generation. |
| Canonical service, stable inode/descriptor, local exclusion | Source canonicalizes before registry lookup, retains the lock descriptor, and never unlinks or renames `state.lock`. Local mutex and nonblocking POSIX lock are both used. Existing tests exercise actual local and interprocess contention, though same-process alias handles and retained inode identity are not directly asserted. |
| Latest replay, identity and epoch | Replay occurs under both locks. Existing complete-header identity is adopted on first acquisition; subsequent identity and epoch mismatches are rejected. Initial snapshot sequence and post-reset metadata are handled. The mismatch branches lack direct writer regressions; no separate behavioral defect was established in them. |
| Deduplication and durability | Deduplication compares exact canonical evidence after applying each operation. Short writes loop over remaining bytes. Sync is unconditional even for a no-op retry, so a complete frame after failed sync alone does not cause acknowledgement. Two injected failed syncs and a successful exact retry exercise this requirement. |
| Pending and bounded retry | Ordinary error paths return the original pending request; retries and waits are bounded and backed off. Actual interrupt handling fails as R2 describes. No unlocked fallback was found. |
| Tail repair and preservation | Partial header/frame tails are preserved before truncate. Recovery names use a counter plus PID and check existing artifacts. Tests verify distinct artifacts, failed preservation leaving the original tail, and later recovery. Interrupt-safe helper cleanup fails as R1 describes. |
| Corruption and newer schemas | Typed rejection precedes mutation; tests compare original bytes and the specific rejection variants. |
| Abrupt exit | The helper uses `Posix.Process.exit 0w99` immediately after a real partial write. It bypasses ML exit hooks. The harness checks an incomplete tail and successful recovery after the child exits. |
| Lock scope and task boundaries | No model construction/publication is introduced inside filesystem locks. Compaction, migration, durable reset maintenance API, session queues, and heap/service lifecycle remain outside this task's required implementation. |

Acceptance 1 has Linux evidence. The normal short-write/sync/crash paths
of acceptance 2 have evidence, but interrupted recovery needs R1 fixed.
Acceptance 3 is incomplete because actual interruption fails R1/R2.

## Validation evidence and freshness

- Inspected `/tmp/task12-final-broad.log`: the requested
  `bin/build -t --seq=tools/sequences/upto-parallel` run uses `--stdknl`,
  reports HolyHammer `selftest.log` OK after 427 seconds, and ends
  `Hol built successfully.`
- Inspected `/tmp/task12-final-holyhammer-selftest.log`: all new journal
  cases appear and report OK. The focused log
  `/tmp/holyhammer-phase4-task12-focused-final2.log` also contains those
  cases; it is not used here as evidence of a completed full harness.
- Latest changed source mtime is 03:59:14 UTC on 2026-09-08. The current
  store/selftest/helper `.uo` loader files and executable wrappers were
  regenerated at 04:01:59; the broad build completed at 04:10:16.
  Inspected the wrappers and `.uo` dependencies: they load the checkout's
  current `hhLearnStore`, `hhLearnData`, and `store-process.sml`, rather
  than an unrelated frozen helper. The helper is an explicit dependency
  of `selftest.exe` in Holmakefile.
- Independently reran `git diff --check` and
  `tools/h4pedant/h4pedant src/holyhammer`; both exited 0.
- Additional bounded reproduction: `/tmp/task12-review-astra/selftest.sml`
  and its Holmakefile, built using repository `bin/Holmake selftest.exe`,
  then `timeout 25 ./selftest.exe` (exit 0). Output is preserved in
  `/tmp/task12-review-astra/review.log`; its explicit observations include
  `LEAKED_STATE_DESCRIPTORS=1`, `SYNC_CALLS_AFTER_INTERRUPT=2`, and
  `INTERRUPTED_LOCAL_WAITER=Durable`. Its OK lines confirm reaching the
  failpoint barriers; they do not assert that the implementation passed
  the cancellation/resource contract.
- Confirmed Linux `7.0.0-1011-aws aarch64`, ext4 for both checkout and
  `/tmp`. macOS is unverified. No new kernel APIs are changed here; no
  experimental-kernel or new physical power-loss claim is made.

The expensive broad build was not repeated. Parent validation and fixes
for R1 and R2 are required before approval.

## Independent rereview after Sol fixes — 2026-09-08

Disposition: **NOT APPROVED. R1 is resolved; R2 remains blocking in
the secondary unlock-error path. Test issues and requested supplementary
regressions also remain.** The original findings above are preserved.

Read REVIEW_12, FIXES_12, HANDOFF_12, TASK_12, TASK_11, both AGENTS files,
the referenced plan sections and `/tmp/holyhammer-phase4-task12-review-dispatch.md`.
Reviewed the complete current diff against `0d937a6a73ee2caa336e14842a02fa5cd1bf2a49`,
including the newly changed `hhPosixFS.sml` and `hhLearnData.sml` and the
111-line untracked process helper. No implementation edits, agents,
branches, worktrees, commits, or PROGRESS changes were made in this rereview.

### R1 — resolved

`hhPosixFS.sml:16–52` now brackets each helper's own resource. Acquisition,
handler installation, and cleanup run with interrupts masked; `inputAll`,
output/flush, and `fsync` restore the caller's interrupt attributes.
Exceptional cleanup catches secondary close errors and rethrows the
original exception. The committing writer does the same for its separate
state descriptor at `hhLearnStore.sml:716–719`. Replay/repair as a whole
remains interruptible; no FIFO or file-type defenses were added.

The final Linux harness reports both the two-open-descriptor interruption
regression and subsequent writer reuse OK. The existing isolated review
reproduction, rerun by Sol, also records `LEAKED_STATE_DESCRIPTORS=0`.
Independently exercised preservation output failing with ENOSPC through
`write_validated_temp`: the installed Poly/ML released the output descriptor
(`LEAKED_OUTPUT_DESCRIPTORS=0`). `/dev/full` and its temporary symlink are
isolated test failpoints, not production requirements.

Also independently delivered a real `Thread.interrupt` at a sync barrier,
wrapped the caught exception in `IO.Io`, and closed the state descriptor
before reraising it so writer cleanup encountered a secondary close error.
The result stayed `Cancelled`, with one sync invocation; explicit later
reuse succeeded. This verifies the requested original-interruption priority
over a secondary state close error.

### R2 — P2 remains: unlock cleanup can erase cancellation and restart work

Location: `hhLearnStore.sml:627–628`, `722–724`, and `740–744`;
`release` at `600–602` propagates the secondary exception.

Trigger: interrupt actual commit work with multiple attempts enabled, then
have the lock adapter's `unlock` report an I/O error during cleanup.
The inner handler correctly produces a pending `Cancelled` result, but
`finish result` discards that result if `release` raises. The outer handler
classifies the unlock error as `PersistenceIO`, and `run_attempts` retries.

Independently reproduced with the public injectable `writer_ops`: deliver
an actual thread interrupt at the first sync barrier; the first unlock
performs the real unlock and then raises an injected `OS.SysErr`. The
request performs a second sync and returns `Durable`:

```text
INTERRUPT_PLUS_UNLOCK_ERROR_DURABLE=true
SYNC_CALLS_AFTER_INTERRUPT_AND_UNLOCK_ERROR=2
```

Impact: the original lost-cancellation behavior survives when cleanup also
fails. The second synchronization really succeeds; this is cancellation
loss, not an unsynchronized durability claim. The trigger uses the existing
adapter's failure interface and requires no new defensive filesystem checks.
Preserve the cancelled/pending outcome through lock-release cleanup so this
secondary failure cannot cause an automatic retry. Basis: original R2,
TASK_12 acceptance 3, and the explicit no-retry-after-interrupt requirement.

The other R2 fixes are correct on inspection: `failed` uses the repository's
recursive `Exn.is_interrupt` (including `IO.Io`); acquisition and work
handlers use it; inter-attempt sleep has an enclosing handler returning the
original pending request, rather than restarting the loop. The evidence
decoder at `hhLearnData.sml:1728–1732` reraises direct/wrapped interrupts;
journal replay catches only `HOL_ERR`, so those interrupts no longer become
corruption. Ordinary transient sync failure still retries automatically,
as independently verified. Backoff classification was checked in source;
the landed regressions do not directly interrupt inter-attempt backoff.

### Remaining regression-test issues

- **P2 — local-waiter assertion has a scheduling race.**
  `selftest.sml:1614–1615` samples `local_checks` before issuing the
  interrupt; line 1631 requires that sample to remain unchanged. If the
  test thread is descheduled between those statements, the correctly
  running waiter can poll again before cancellation is sent. The test
  then fails despite a prompt `Cancelled` result and no automatic retry.
  The isolated harness allowed exactly that scheduling interleaving with
  a bounded predicate barrier: cancellation completed before holder release,
  the waiter never reached the external lock or wrote the journal, and
  `ORIGINAL_LOCAL_COUNTER_ASSERTION=false`. Gate the waiter at an observed
  contention barrier, or assert effects/completion that distinguish a
  post-interrupt retry from a permissible pre-interrupt poll. Basis:
  acceptance 3 and the plan's requirement for bounded barriers rather than
  timing-sensitive concurrency assertions.
- **P2 — the Linux leak test is only partially gated.**
  At `selftest.sml:1534–1560`, missing `/proc/self/fd` makes `state_fds`
  always return `[]`, but the FIFO worker still runs. The opening barrier
  necessarily times out after five seconds; `released` is trivially true,
  and line 1621 waives the missing opening observation. The test can report
  descriptor-release success without observing either acquisition or release.
  Gate the whole Linux-specific leak subtest and report it skipped where
  unsupported, retaining the independent portable interrupt cases. No
  production FIFO/type check is requested. macOS behavior was not run;
  this is an established test-control-flow gap, not a claimed macOS hang.

### Supplementary observations requested by the parent

These retain their original status as supplementary coverage observations;
they are not new original R-numbered findings. Sol has not added the requested
writer assertions to `selftest.sml`. The current alias tests open alternate
spellings in other processes; the local-waiter tests reuse one handle. No
writer test asserts `state.lock` inode identity or either rejection variant
`EpochChanged` / `StoreIdentityChanged`.

Independent isolated checks pass for all three behaviors:

- Same-process real/alias handles use the same canonical service and injected
  operations; an alias waiter is excluded by the holder's local mutex and
  cancels before release without a journal write.
- The `state.lock` inode stays unchanged through initial commit, incomplete
  tail repair, and a reset transaction.
- A stale epoch after reset and replacement of an adopted journal identity
  return their precise rejection variants with unchanged journal bytes and
  no additional `write_vec` calls.

Land these small regressions as requested. No behavioral defect was found in
these branches, and this does not request Task13's maintenance/reset API.

### Acceptance and final evidence

Acceptance 1 retains Linux evidence: real concurrent exec'd writers,
canonical aliases, first-creation identity adoption, and separate-process
exact retry. Acceptance 2's short writes, unconditional sync on exact retry,
failed preservation leaving the tail intact, distinct artifacts, and abrupt
`Posix.Process.exit` crash recovery remain covered. Corruption/newer-schema
rejection still precedes mutation. No model construction/publication was
introduced under filesystem locks, and no task-boundary regression was found.
Acceptance 3 remains incomplete due to the R2 cleanup path and test issues.

- Current latest changed source: `hhLearnData.sml`, 04:30:45 UTC.
  Store/data/adapter/selftest/helper `.hol/objs/*.uo` files and executable
  wrappers were regenerated at 04:30:59. Inspected their dependencies and
  source-loading paths; they load this checkout's current sources. The
  process helper remains an explicit `selftest.exe` dependency.
- `/tmp/task12-fix-final-broad2.log` ends `Hol built successfully.` at
  04:35:28 using `--stdknl` and the requested reduced sequence. It contains
  no completed HolyHammer selftest line. The overlapping earlier
  `/tmp/task12-fix-final-broad.log` subsequently reports the HolyHammer
  selftest OK (425 seconds), then ends in a sigobj hard-link `File exists`
  error. Do not describe that earlier build itself as successful.
- `src/holyhammer/selftest.log` finished at 04:41:41, reaches the last
  `captured runtime inventory preserves an open theory` case, and reports
  the new store cases OK. The preserved
  `/tmp/task12-fix-final-holyhammer-selftest.log` was copied at 04:37:02
  before completion and is not final full-harness evidence. Together the
  terminal broad2 log and completed directory log provide the relevant
  build/test evidence; no expensive build was repeated for this review.
- Independent bounded harness: `/tmp/task12-rereview-astra/selftest.sml`,
  built with repository `bin/Holmake selftest.exe`; `timeout 25 ./selftest.exe`
  completes in about one second. `/tmp/task12-rereview-astra/review.log`
  preserves the passing supplementary/wrapped-interrupt/transient-error
  checks and the two explicit failing-contract observations above.
- Reran `git diff --check` and `tools/h4pedant/h4pedant src/holyhammer`;
  both exit 0. Sources remained unchanged throughout review.
- Platform: Linux 7.0.0-1011-aws aarch64; filesystem evidence is the existing
  ext4 environment. macOS remains unverified. No new kernel APIs, inference
  rules, or theorem serialization were changed; no new physical power-loss
  or experimental-kernel validation claim is made.

Parent owns validation of the remaining findings, fix dispatch, PROGRESS,
and main-then-tracking commits after approval.

## Independent Astra final rereview — 2026-09-08

Disposition: **APPROVED. All previously outstanding findings and requested
supplementary regressions are resolved. No remaining concrete correctness,
completeness, or maintainability issue was found within Task12's scope.**
This disposition supersedes the earlier non-approval decisions; their
findings and evidence above remain intact.

Read the latest REVIEW_12, FIXES_12, HANDOFF_12, TASK_12, TASK_11, root and
HolyHammer AGENTS, and plan §§1–4, 9.1–9.3, 12.1 and 12.3. Inspected the
entire resulting diff against approved Task11 HEAD
`0d937a6a73ee2caa336e14842a02fa5cd1bf2a49`, including all seven changed or
new implementation/test files and the 111-line `store-process.sml` helper.
Also checked the shared filesystem adapter and original acceptance criteria.
Only this review was appended: no source edits, agents, branches, worktrees,
commits, or PROGRESS changes. No new reproduction or broad build was needed.

### Resolution of the remaining findings

- **R1 remains resolved.** Resource ownership and original-exception priority
  remain as independently established in the preceding review. The ENOSPC,
  wrapped-interrupt, and secondary-close probes were not repeated. The
  completed parent harness reports descriptor release and writer reuse OK.
- **R2 is resolved, including secondary unlock failure.** At
  `hhLearnStore.sml:627–631`, `finish` attempts release and preserves an
  existing `NotDurable` outcome if cleanup raises. Consequently the original
  pending request and `Cancelled` produced by `failed` survive an unlock
  error. `run_attempts` at line 729 terminates on that cancellation. A release
  error after successful work still becomes a pending persistence error.
  The landed actual-interrupt test at `selftest.sml:1782` requires exactly
  one sync, one unlock, completion, and `Cancelled`; the final parent log
  reports it OK. Ordinary I/O failures remain eligible for bounded retry:
  neither their classification nor retry dispatch was removed. The previous
  independent transient-sync check (one failure followed by one successful
  real sync) remains relevant to that unchanged path; its passing evidence
  is in `/tmp/task12-rereview-astra/review.log`. That old log's explicitly
  failing unlock observation describes the superseded implementation, not
  the current result.
- **Local-waiter scheduling race resolved.** The test observes at least two
  cancellation polls while the holder owns the local mutex, then interrupts
  the alias waiter. It no longer compares a counter sampled before delivery.
  At `selftest.sml:1761–1794`, it requires the cancelled result before holder
  release, absent journal at that point, only the holder's external-lock and
  write calls, and epoch zero after holder completion. These observable
  effects distinguish cancellation from an automatic retry/reset without
  rejecting additional valid pre-interrupt polls. All waits are bounded.
- **Linux descriptor gating resolved.** `selftest.sml:1641` gates the entire
  writer/FIFO/acquisition/interruption/reuse subtest on `/proc/self/fd`.
  Unsupported runs explicitly print `skipped: no /proc/self/fd`; no descriptor
  success assertion runs there. Portable sync, unlock-error, and local-wait
  interruption cases remain outside the gate. The vacuous empty-descriptor
  fallback is gone. Linux execution is evidenced; the unsupported branch
  was inspected, not represented as an executed macOS test.
- **Supplementary coverage resolved.** The fixture starting at
  `selftest.sml:1213` and assertions at lines 1569–1585 check canonical alias
  service/operation reuse, unchanged `state.lock` inode through initial
  commit and tail repair/reset, exact stale-epoch rejection, and exact
  changed-adopted-identity rejection. Both rejection cases compare journal
  bytes and injected write counts before/after. The interrupted alias waiter
  additionally exercises shared local exclusion. All four supplementary
  assertions report OK in the final parent log.
- **FIXES/HANDOFF observations and validation corrected.** Both records cover
  the cleanup priority fix, waiter race, complete platform gate, removal of
  the redundant fallback, and every requested supplementary assertion.
  They distinguish the focused loader refresh from actual execution, record
  removal of the temporary early exit, and identify the completed parent run
  as final. Their pending-rereview status is closed by this appended review.

### Task12 acceptance and resulting diff

1. **Concurrent processes and duplicate retries: satisfied.** Real exec'd
   children use real/symlink/`..` paths, concurrently add distinct witnesses,
   and are checked for successful completion and retained evidence. Racing
   first creation adopts the existing identity despite different hints;
   a separate-process exact retry leaves the expected generation unchanged.
2. **Synchronized acknowledgement and recovery: satisfied.** Short writes
   advance through the remaining bytes; fsync is unconditional even when an
   exact retry adds no frame. Failed sync retains pending work. Incomplete
   tails are preserved before truncation, separate artifacts retain their
   exact bytes, failed preservation leaves the original tail untouched,
   and a child exits through `Posix.Process.exit` immediately after a real
   partial write. Its incomplete journal is subsequently repaired. The final
   harness reports these cases OK.
3. **Cancellation, preservation and unavailable locking: satisfied.** The
   corrected actual-interrupt cases supplement bounded local/interprocess
   cancellation barriers and lock-failure fixtures. Corrupt/newer-schema
   rejection precedes mutation, with typed outcomes and unchanged bytes.
   No unlocked fallback was introduced.

Canonical registry lookup, the retained lock descriptor/local mutex,
latest replay under both locks, exact evidence deduplication, and epoch/
identity checks remain coherent. No model construction/publication was
introduced under filesystem locks. The fixes use existing exception and
I/O abstractions; no defensive file-type checks or generic test framework
were added. Compaction, maintenance APIs, session queues, and heap/service
lifecycle remain subsequent-task work. No inference or serialization rule
or kernel API changed.

### Final validation and freshness

- `/tmp/task12-parent-final-status.json` is terminal: start
  `2026-09-08T05:18:13.524866+00:00`, finish
  `2026-09-08T05:26:33.060398+00:00`, **exit_code 0**.
- `/tmp/task12-parent-final-broad.log` identifies `--stdknl` and reduced
  sequence `tools/sequences/upto-parallel`, reports HolyHammer
  `selftest.log (429s) OK`, and ends `Hol built successfully.`
- `/tmp/task12-parent-final-holyhammer-selftest.log` contains all current
  Task12 assertions OK (lines 48–68), and reaches the last full-harness
  `captured runtime inventory preserves an open theory` assertion, also OK.
  It is the completed directory log, with mtime 05:26:32.975 UTC, preceding
  the terminal status record. The restored source retains the later harness
  calls. Earlier overlapping broad runs and the premature log copy are
  superseded and are not used as final evidence.
- Latest changed source mtime is `selftest.sml`, 05:11:26.884 UTC, before
  the parent build began. Its loader and executable were regenerated at
  05:18:22.344. Store/data/adapter loaders likewise postdate their respective
  sources. Inspected `.uo` source paths and both executable wrappers: they
  load this checkout's sources, including the current process helper, whose
  executable remains an explicit selftest dependency. No frozen unrelated
  executable was substituted.
- Independently ran `git diff --check` and
  `tools/h4pedant/h4pedant src/holyhammer`; each exited 0 with empty output.
- Platform remains **Linux 7.0.0-1011-aws aarch64, ext4** for checkout and
  `/tmp` (confirmed with `uname` and `findmnt`). **macOS is unverified.**
  No physical power-loss or experimental-kernel validation claim is made.

All valid review findings are resolved before commit. Landing and any
tracking updates remain parent-owned and were not performed by this review.
