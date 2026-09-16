# TASK_19 Astra definitive-rereview fixes — 2026-09-14

All four findings R19-R1 through R19-R4 in the definitive rereview are fixed.
`PROGRESS.md` was not edited.

## R19-R1 — immutable command ownership and atomic TASK18 handoff

- Every accepted control command now owns immutable `order` and `epoch`
  fields. A non-reset command can submit only while it is still the identical
  live `current`/retained command, its immutable epoch equals the control
  epoch, and no reset fence is active.
- Validation, transition to `Running`, active-ticket ownership, and TASK18
  enqueue occur under the learning-control lock. The nested order is
  learning-control then TASK18 worker, matching reset establishment.
- TASK18 `enqueue` independently rejects an epoch different from
  `worker_epoch` while holding the worker gate.
- Local reset and external reconciliation retire selected as well as queued
  old-epoch jobs. A selected continuation retains enough ownership to observe
  the fence; reconciliation no longer clears that ownership and permits a
  hidden continuation.
- Added deterministic barriers after command selection but before TASK18
  enqueue. Both local reset and external committed refresh regressions require
  the selected job to become terminal `Cancelled`, the reset to reach epoch 1,
  and the journal to contain exactly the reset transaction with zero user
  observations.

## R19-R2 — explicit write election

- Added a control-locked `write_elected` state. Startup, idle flush, shutdown,
  and exit remain read-only until an explicit command (or an enabled automatic
  acquisition that actually submits) is accepted.
- Pending reset or maintenance recovery remains eligible to write regardless
  of initial automatic mode.
- Maintenance thresholds may be configured at startup, and the writer may be
  opened, without electing compaction.
- The production `start_learning` regression runs in a clean state0 helper,
  seeds a maintenance-eligible reset journal, uses `automatic=false` and 0/0
  thresholds, submits no command, and requires exact before/after byte equality
  and sequence equality through shutdown.

## R19-R3 — single maintenance owner, deadlines, and error ownership

- Maintenance now has a control-locked tagged generation and explicit
  `Idle -> Preparing -> Publishing -> Idle` state machine. Concurrent
  postcommit and explicit-flush callers join the owner; they cannot start a
  second preparation/publication. Every outcome validates its generation
  before changing pending state or diagnostics.
- A waiting deadline requests cancellation of the owner. Preparation,
  journal reading, replay, retained-snapshot encoding, transaction/header
  encoding, digesting, and concatenation now execute through checkpoint-aware
  Store paths. Cancellation retains either the exact prepared maintenance
  request or the exact due/retry state. A waiter re-elects only retained retry
  work; a successful joined owner is not followed by a duplicate compaction.
- Added Task13-compatible `prepare_compaction_with_checkpoint` and
  `prepare_migration_with_checkpoint` APIs; existing wrappers remain unchanged.
- Commit, reset, and maintenance errors now have separate tagged ownership.
  Success clears only the matching operation's error. The existing diagnostic
  field reports deterministic reset, then commit, then maintenance priority;
  lower-priority pending errors remain retained.
- Added a slow-preparation/postcommit-shutdown race. A 150 ms shutdown deadline
  cancels boundedly, the due maintenance remains visible, a later shutdown
  recovers it, and only one compaction generation is published. The maintenance
  failure regression also proves a successful command cannot erase its pending
  maintenance error.

## R19-R4 — exception-safe process-group ownership

- The process harness records every owned process group and leader status.
  The complete scenario is wrapped in `Exn.capture` plus unconditional cleanup.
- Cleanup tolerates group `ESRCH` races, always reaps the leader, waits boundedly
  for group disappearance, and escalates TERM to KILL.
- Added a terminal hanging helper action. One instance reaches the actual
  150 ms timeout-kill path; another is live when an injected owner exception is
  raised. Both leaders and groups must be gone, along with every normal helper.
- Helper-internal waits have no retryable timeout exception; the parent-owned
  process deadline is terminal. Normal lifecycle limits no longer use a
  600-second test deadline.

## Preserved contracts

Monotonic job states, TASK18 coalescing and configured commit intervals,
coherent external receipts, captured relearn, explicit learning with automatic
off, reset/base preservation, all-running-service exit ownership, disabled
cache semantics, and bounded terminal counters continue to pass. No TASK21 heap
lifecycle or TASK23 public forwarding was added.

## Validation

- Focused generated TASK19 executable: exit 0; 20 TASK19 `OK` assertions
  (21 including its linked grammar guard).
  SHA-256: `e419a8f0b64b4949856a3bae84a7f366d9b4194bdc4bc58c220777dbafeed7b1`
- Complete HolyHammer `selftest.exe`, isolated state/scratch: exit 0;
  2,002 `OK` occurrences.
  SHA-256: `4bab4625ffa54fc10cd9bd51bd766aff22a157b2ca12ec6d6b1edc573c740112`
- Broad `bin/build -t --seq=tools/sequences/upto-parallel`: exit 0; HolyHammer
  selftest `OK` after 304 minutes; final line `Hol built successfully`.
  SHA-256: `f91a06cc881b4e8cdb51d3bcf7a707a88c69fc59c86b87299654c112618f777c`
- Retained broad-run `src/holyhammer/selftest.log`: 2,002 `OK` occurrences;
  SHA-256:
  `3ab4152b4767fb37349f6e186eeed04a7124e2708fc354dde24f8e5ca9c0184b`.
- `tools/h4pedant/h4pedant src/holyhammer`: exit 0.
- `git diff --check`: exit 0.
- Final helper scan: no matching learning/TASK19 helper remains.

Non-authoritative attempts exposed two harness issues before the final gates:
a recursive hhConfig child intermittently exhausted Poly/ML store, and the new
maintenance-error test initially observed pending work before its diagnostic
was published. The latter was made deterministic by waiting for both facts.
One broad attempt also returned status 1 with an empty selftest log; the final
broad run forcibly removed the stale target, actually reran all 2,002
HolyHammer assertions, and passed. Process scans showed no leaked helper.

# Latest R19-F1/F2 fixes — 2026-09-15 (validation active)

The latest review supersedes the earlier approval claims. The current task
acceptance is not yet proven. No commit or PROGRESS edit was made by this agent.

## R19-F1 — terminal cancellation cannot retain durable reset ownership

Terminal Store outcomes detach the request/target/command and captured relearn
scan before any journal refresh. TASK18 and the reset fence return to the last
acknowledged control epoch first. A failing read-only refresh records its error
and still terminates the handle; it never reconstructs a write retry. Recoverable
I/O failures retain a live Running command behind the fence. Every reset retry
requires that live owner. Fresh recovery has a new service/job handle.

The mandatory-owner guard also preserves the brief durable-reset/relearn-scan
handoff. A retained scan owns no reset request; concurrent flushes wait for its
submission, and terminal jobs release only their own retained scan.

New deterministic `selftest.sml` regressions use production Store/Session paths:
initial `try_lock` barrier plus bounded `learning_shutdown`, two waiters,
unchanged epoch/digest/generation/bytes through later flush/shutdown, a variant
with unreadable terminal refresh, and a fresh epoch-1 reset under a new owner.
The existing retained-retry cancellation test remains. Another barrier holds
real successful reset retry before scan enqueue and checks two concurrent flush
callers time out truthfully before the scan eventually completes.

## R19-F2 — actual resistant leader escalation and outer exceptional cleanup

Normal and injected exceptional owned bodies use the same outer finalizer.
The exception escapes the owned body and is caught outside finalization before
leader/group assertions. Cleanup failures are recorded and required absent.
The resistant helper execs a TERM-ignoring shell and is started directly through
HOL so it remains the owned process-group leader. Tests require observed TERM
survival, actual KILL escalation, `W_SIGNALED SIGKILL`, mandatory leader reap,
and complete group/member disappearance. Ordinary timeout coverage remains.

The focused production-harness extraction passes:
`/tmp/task19-final-fixes/process-cleanup-final.log` reports all ten predicates
true, including actual SIGKILL. `.exit` is 0. An earlier probe correctly exposed
that `.exe`'s shell wrapper took TERM while its resistant descendant took KILL;
the direct-leader launch fixed that mismatch.

## Full coverage and runner supervision

Existing split-harness edits were audited: every one of the 75 predecessor named
test functions retains a call in combined ordinary/extended `selftest.sml`.
An extended target-thmdata fixture depended on primary ambient theorem creation;
it now owns a nonempty theory. Every extended partition has a counted completion
assertion, and all three partitions are executing as the required full gate.

Runner ownership retains identity with each PID, drops exited/reused identities,
and revalidates before STOP/TERM/CONT/KILL. Exact Linux procfs start ticks avoid
PID-reuse signals; BSD/macOS uses start time/command. Final scan freezes owned
parents and descendants and preserves orphan ownership through TERM-to-KILL.
Actual adversarial runner cleanup and identity-mismatch probes pass (exit 0):
`runner-cleanup-final.log`, `runner-identity.log` in the evidence root above.

## Current validation ownership

See `HANDOFF_19.md` and `/tmp/task19-final-fixes/run-state.json` for final
ownership, hashes, start times, logs, exact resume commands, and every
preliminary outcome/rationale. Initial reset/failed-refresh focused tests pass
four assertions (329.27s); actual resistant-group finalization and both runner
probes pass. These are supplemental to final frozen-source coverage.

The first retained-handoff probe incorrectly treated immediate reset fence as
retained-request readiness. Its barrier expired because the driver flush raced
and joined the first attempt. Both retry tests now require Running plus a
published persistence error before retry election. Corrected probe session29368
passes exit 0 (111.13s), proving both flush deadlines and final committed status.
All prior affected readers were retired before the last source edit. Final
pipeline session43402 has started fresh broad (build26334/HOL30039) at19:24:51,
then executes every extended partition sequentially against frozen sources.
`passing-evidence.sha256` records actual passing-log hashes.
Current h4pedant/diff-check/shell syntax checks pass. No gate is waived and no
external blocker is known; acceptance remains unproven until gates/rereview pass.

## Root validation and retirement after independent V review — 2026-09-15

All R19-V1–V6 findings in REVIEW_19.md are valid. TASK19 remains
incomplete. The frozen broad gate exited0. Root then sent TERM to the
identity-validated extended runner33549 before any further source edit;
its cleanup finished and extended.exit/gate-pipeline.exit both record143.
Owner26033 and runner/children33549/33593/33596 are absent. This is
intentional retirement of an obsolete snapshot, not passing extended
evidence. `/tmp/task19-final-fixes/review-retirement.json` records
identities/reason; `run-state.json` records actual terminals. Agent-local
tool43402 is inaccessible to root; root OS/log monitor78704 tracked the
same actual pipeline. Fresh frozen gates are required after V fixes.

## V1–V6 implementation ownership handoff — 2026-09-15 20:13 UTC

This section supersedes previous live-handle descriptions. Sources are frozen;
implementation changes await independent review. Acceptance is not complete.
The parent owns every remaining validation and will dispatch the separate
reviewer. No commit or PROGRESS completion was made.

V1: Session reset barriers carry immutable serial/target-epoch owners and a
persistent reset revision. Initial and retained outcomes, reconciliation,
terminal refresh, error publication and captured scan handoff validate ownership
under the learning gate. Obsolete continuations cannot restore pending work,
clear a successor fence, regress acknowledged epochs, or overwrite its errors.
V2: Store's entire reversible maintenance path uses checked nonblocking reads,
replay, source hashing, prefix extraction and staged output. Cancellation polls
follow actual lock acquisition and precede irreversible publication; after that
boundary the truthful sync/rename acknowledgment protocol finishes. Recovery
target allocation preserves counter-based uniqueness and observed identity
adoption. Tagged background retry/maintenance resource roots let shutdown join
only until its deadline without closing live publication resources.
V3: SourceAdvanced triggers bounded checkpoint-aware current-history reprepare;
only usable replacement tokens are retained. Reset/reconciliation invalidate
old maintenance owners, preventing callbacks from restoring obsolete tokens.
V4: A separately built, sealed user theory saves a named premise and dependent
SYM proof without generated base rows. The genuine captured Context bootstrap
imports that fixture before nonlogical worker libraries, chooses that immutable
context once, and runs actual production hh_learn. A fresh subprocess imports
the same exported revision and compares named IDs, human witness/dependencies,
exact diagnostic counts and every integer model vector, without state writes.
V5: Diagnostic live jobs include pending-command handoff and deduplicate serials.
Terminal status, retirement and totals change atomically under learning->job
locks. Two waiters and exact Running/Queued/terminal counts have regressions.
V6: Coherent same-store durable generations use monotonic receipts under owner,
epoch and worker checks. Delayed maintenance/reload receipts cannot regress a
new reset/append; successful flush reads epoch and latest generation together
only after resource joins and final quiescence.

Changed source contracts are hhLearnSession.sig/sml and hhLearnStore.sig/sml;
landed tests are selftest.sml and learning-process.sml. Build dependencies and
bootstrap are in Holmakefile, learning-fixtures/Holmakefile,
learning-fixtures/hhLearnUserRestartFixtureScript.sml and
learning-user-bootstrap.sml. All 14 changed/new product/build/script sources,
including predecessor Assemble/README/extended runner changes, have SHA-256 and
mtime receipts in /tmp/task19-v-fixes/final-source-manifest.json. Generated
fixture Theory.dat/sig/sml hashes also record the tested sealed revision.
Intentional new files are learning-process.sml, extended-selftest, both fixture
sources and learning-user-bootstrap.sml. Generated .hol objects are build
artifacts; unrelated preexisting auxiliary files are preserved.

Actual current focused evidence: focused-probe6.log has all six initial/retained
reset outcome races crossed by external reset/reload and a newer local reset;
large-source read/replay/hash/validation cancellation; bounded retained retry;
both handoff waiters and exact diagnostics; stale coherent read receipt;
inflight maintenance reset; source-advance recovery preserving one observation
and advancing sequence2->3; acquired-lock cancellation; bounded temporary-sync
shutdown; and delayed maintenance receipt. The review-regressions subprocess
completed OK. Named production user-learn and fresh user-readonly are still
pending, not passing evidence. Probe6 sources remain frozen while those run.

Live evidence root is /tmp/task19-v-fixes. run-state.json records Linux process
start identities, live handles, source manifest and prior failures/retirements.
Focused tool session96132: shell45620, HOL45664, named bootstrap HOL46074
(at handoff); focused-probe6.log and focused-probe6.exit are unique certificates.
Sequential gate tool session79064: owner46896, start ticks197765459. It waits for
probe6 exit0 plus all three subprocess assertions, then runs current-source broad
bin/build -t --seq=tools/sequences/upto-parallel, installed pinned version/hash
checks, smoke.exe build/run, every extended partition with exact completion
assertions, and final pedant/diff/shell checks. gate-pipeline.log/.exit and
individual phase .started/.finished/.exit/.log files record actual outcomes.
Explicit TERM/INT/HUP traps preserve nonzero terminal certificates.

Resume: tools.write_stdin(session_id=96132 or79064, chars="",
yield_time_ms=60000). Root can instead monitor identity-validated PIDs and disk
certificates if subagent sessions are inaccessible. Inspect descendants as
phases change. Require current named assertions, all three extended completion
assertions, every phase exit0 and pipeline exit0. Do not edit compiled/test/build
sources while any reader runs; first retire/reap invalidated owners and record
actual exits. Static checks on the current frozen snapshot passed: h4pedant,
git diff --check and bash -n extended-selftest. Current pinned certificate is
/tmp/task19-pinned-portfolio.json (E3.2.5-ho, Vampire5.0.1, Zipper2.1/component2.1-2);
actual final smoke remains pending. macOS is unavailable and explicitly
unverified under plan12.3/TASK30 consolidation; no kernel API was changed.

Earlier probe3/probe4 exits1 exposed test fixture/source-selection defects that
were corrected. Probe5 passed the bounded review regressions but its old named
context workload and waiting pipeline were retired/reaped before bootstrap
edits (actual143; probe5-retirement.json). An old EXIT-only shell trap wrote0
on TERM; its invalid certificate is preserved separately and actual143 recorded.
No obsolete probe/full-suite log proves current acceptance. No concrete external
blocker is known; remaining tests and separate review have active parent owners.

## Root gate retirement during V closure review — 2026-09-15

The independent reviewer identified a valid missing parent/root directory sync
before maintenance replaces the original state after publishing recovery files.
Root confirmed the existing RecoveryParentFailure regression requires original
bytes unchanged when that sync fails. Root retired only the waiting gate group
46896 (start ticks197765459) with TERM; gate-pipeline.exit and root monitor77603
both record actual143, and the owner is absent. No broad or extended phase began
on this snapshot. root-vreview-gate-retirement.json and updated run-state.json
record identity/reason. The source-frozen focused named-theory probe remains
live; no compiled/test/build source is edited until every reader is retired.
Review continues; TASK19 acceptance remains incomplete and fresh gates are
required after every valid review finding is fixed.

## W1–W6 implementation handoff — 2026-09-15

This section supersedes earlier live owners. All six W findings were valid and
are implemented; independent rereview and complete acceptance gates remain
required. No commit, PROGRESS completion or optional fixture change was made.

W1/W2: hhLearnStore.sml now publishes/syncs recovery artifacts and their child
directory, then synchronizes the journal root before primary state replacement.
Failure preserves the exact pending token and original state bytes; safe
published recovery additions remain. Cancellation/operation ownership polls
again after those potentially blocking syncs immediately before primary rename.
Once primary replacement starts the existing irreversible sync/uncertain-retry
acknowledgment finishes. Original RecoveryParentFailure and schema1 migration
ordering assertions are preserved and selected in the complete focused gate.
New real recovery-sync barriers prove cancellation and an accepted successor
reset leave primary bytes exactly unchanged and perform zero primary renames.

W3: durable non-relearn Completed and terminal Failed/Cancelled are installed
with owner/fence/pending/count settlement and notifications under one learning
gate using the existing locked job helper. Relearn remains Running until scan
commit. Revision-guarded read-only refresh stays outside the gate with its live
resource root retained. A one-shot post-settlement seam exercises six initial /
retained durable, cancelled and real EpochChanged failure cases; both waiters
and exact terminal/Running/Queued totals stay coherent across a successor reset.

W4: one learning-gate-held Binaryset IntInf serial-dedup helper collects queue,
current, pending_command and active. Reset retirement, coherent reconciliation,
diagnostics and commit-error ownership all reuse it. Every old logical handle
is Cancelled atomically when the successor fence is established. Tagged retry /
maintenance resource roots remain until matching callbacks finish. The retained
successful relearn scan is paused while a successor reset is accepted: both
waiters immediately see Cancelled and exact counters include only the new live
job while the old retry resource remains blocked. Later recovery completes.

W5: the actual original terminal-cancelled routine test changes only its expired
flush expectation from LearningPending to LearningTimedOut. All original two
waiter, permanent Cancelled, no hidden retry, epoch/state, fresh owner, later
flush and shutdown assertions remain. W6: the added review wrapper's cleanup
parenthesizes the entire recursive if/let expression, handles only ENOENT, and
closes directory streams before propagating traversal exceptions. Other added
helpers were audited; the older generic remove_tree uses a protected is_dir
condition and has no matching newly added condition-binding defect. The actual
W6 location is the review wrapper cleanup in selftest.sml, not a child helper.

Fresh short preflight through a private selftest.sml copied from the exact
landed wrapper, selecting review-regressions only, passed aggregate exit0 in
37.86s. /tmp/task19-w-fixes/probe1.log/.exit and probe1-source-manifest.json
preserve unique evidence. Every new W assertion and prior V bounded regression
passed; this is not full named/routine acceptance. All preflight owners/readers
were reaped and are absent. h4pedant, git diff --check and bash -n extended runner
pass on the frozen current source. The named pure-logic fixture, genuine sealed
Context bootstrap and full model vector assertions are unchanged as requested.

Authoritative live sequential pipeline: tool session14793, owner53039, Linux
start ticks197855847. /tmp/task19-w-fixes/run-state.json records current child
identities; gate-pipeline.log/.exit and phase .log/.exit/.started/.finished are
unique actual certificates. It has completed routine-build and is running the
actual ordinary selftest before any broad gate. Next: complete focused original
Store maintenance/interrupt tests and every affected original TASK19 test,
including the full review-regressions + real user-learn + fresh user-readonly
wrapper with parent finalization; broad bin/build -t with upto-parallel; pinned
three-prover identity/version certificate and smoke.exe build/run; every
extended partition with exact completion counts/assertions; final static and
source-hash checks. Focused definitions/calls are exact current selftest copies
and use the same shared min base as extended TASK19. An anchored extraction
construction was corrected before any focused reader launch; no product source
changed and no failed focused certificate was overwritten.

The complete14 current product/build/script hashes, mtimes, generated sealed
fixture revision and private driver hash are in final-source-manifest.json.
No compiled/test/build source was edited after freezing. Root now owns all live
waits and the mandatory separate reviewer. Resume tools.write_stdin with
session_id14793, chars="", yield_time_ms60000; if that subagent handle is not
accessible, monitor identity-validated owner53039 and disk phase certificates.
Do not edit files streamed by live readers; retire/reap invalidated ownership
first and preserve actual terminal outcomes. Require actual routine/focused
aggregate0, all named assertions, broad/smoke0, all three extended completion
assertions/counts and pipeline0 before acceptance. All remain pending here.

V probe6's three child assertions passed but its cleanup aggregate was actual1;
its pipeline was retired actual143 before broad/smoke/extended began. Those
certificates remain preserved in the prior V evidence root and prove no current
full gate. Intentional new files and predecessor closures remain as recorded in
the V handoff; unrelated auxiliary files are preserved. No concrete external
blocker is known. macOS remains unavailable/unverified per plan12.3 and eventual
TASK30 consolidation; no kernel API changed, hence no new dual-kernel trigger.

## Root retirement during W closure review — 2026-09-15

Independent rereview found valid H1: the W5 test pattern applies nullary
LearningTimedOut to a wildcard. Root confirmed the signature and exact source.
The source-frozen preflight0 does not execute that original definition. Root
sent TERM to identity-validated gate group53039/start197855847; all five
captured members are absent. gate-pipeline.exit and root monitor90956 both
record actual143. The interrupted routine has no terminal certificate and is
unapproved; focused/broad/pinned-smoke/extended never began. The retirement
identity/reason and actual outcomes are recorded in root-hreview-retirement.json
and run-state.json. No source is edited before the completed separate review
and sole fix dispatch. Every acceptance gate must pass freshly after H1.

## H1 correction and frozen validation handoff — 2026-09-15

The separate W rereview closed production W1–W4/W6 and all earlier source
findings. Its remaining H1 was valid: the W5 timeout constructor is nullary.
The single affected original selftest pattern now matches
LearningFlushFailed hhLearnSession.LearningTimedOut. Only that wildcard and
its constructor parentheses changed; every original cancellation, two-waiter,
permanent handle, state/epoch, no hidden retry, fresh owner, later flush and
shutdown assertion remains. Production and the accepted named fixture were
unchanged. This correction still requires a mandatory separate rereview and
all runtime acceptance gates; no commit or PROGRESS completion was made.

Fresh /tmp/task19-h-fix drivers were extracted from the corrected current
selftest definitions using anchored top-level boundaries. The declarations-only
driver contains every selected original Store maintenance/interrupt and TASK19
function, including the actual affected original function. It executes no long
test bodies. Actual bin/hol run selftest with hol.state0 passed exit0 in4.18s,
not merely Holmake loader generation: typecheck.log/.exit, typecheck.started /
.finished and driver-provenance.json record the source/driver/log hashes and
actual result. Typecheck tool session58585 is terminal0 and reaped. Current
h4pedant/diff/shell checks pass. No product/test/build source was edited after
that authoritative typecheck or the subsequent source freeze.

final-source-manifest.json records all14 current product/build/script hashes
and mtimes, the same generated sealed fixture revision, current complete
focused-driver hash and actual typecheck receipt. check-frozen.py validates
all14 sources and the focused driver before each sequential gate. The full
driver uses exact current original Store and every TASK19 test definition/call,
including all three named child actions and parent aggregate finalization; its
provenance was recreated from corrected source, without a stale wildcard copy.

Current live sequential pipeline: session11553, owner55981, Linux start
ticks197898613. /tmp/task19-h-fix/run-state.json records descendant identities;
gate-pipeline.log/.exit and individual phase .log/.exit/.started/.finished
certificates preserve real outcomes. Routine-build is0 and actual ordinary
routine is running. Then complete focused originals/named parent aggregate;
upto-parallel broad bin/build -t; current pinned3 SHA/version and smoke.exe;
every extended partition with exact completion counts/assertions; static and
final source-hash checks. No runtime gate is yet passing acceptance evidence.
Root owns all long waits and the required separate reviewer. Resume
 tools.write_stdin(session_id=11553, chars="", yield_time_ms=60000), or monitor
identity-validated owner55981 and disk certificates if this handle is not
accessible. Retire/reap all invalidated owned readers before any further
compiled/test/build source edit. Require actual routine/focused aggregate0,
all named assertions, broad/smoke0 and every extended completion count/assertion
plus pipeline0 before acceptance.

The old W pipeline was retired actual143 before this correction; all five
captured members are absent. Its interrupted routine has no terminal certificate
and no focused/broad/smoke/extended phase began. Prior logs and retirement proofs
remain in /tmp/task19-w-fixes and are not overwritten or claimed as passed.
No new concrete blocker is known. macOS remains unverified while root obtains
runner information asynchronously under plan12.3/TASK30; no platform pass or
new dual-kernel trigger is assumed. Intentional file scope and predecessor
closures remain unchanged from the W handoff.

## Private focused setup correction — 2026-09-15

Source approval remains valid: all14 product/build/script hashes and the exact
focused original definitions/calls SHA are unchanged. The H actual ordinary
routine completed exit0 with434OK in511.99s; routine.log SHA-256 is
552afa742d6ae8ebec3199863c19722371f7515f2a35e15fd4f3bade513b85b7.
Its actual timeout/two-waiter/fresh-owner assertions passed. The subsequent
private focused attempt failed helper execENOENT because store-process.exe was
missing in its cwd; focused has no passing/terminal certificate. Root retired
all captured owner55981/group members before setup changes; pipeline and root
monitor actual143, all absent. Original H error logs/retirement proof remain
preserved. /tmp/task19-h-fix/run-state.json now records actual routine0/434,
source approval, retired owners and no stale live-resume instructions.

The selected definitions' only cwd-relative helper executables are Store's
store-process.exe and TASK19's learning-process.exe. Merely symlinking a helper
leaves its hol run module lookup in the temporary cwd. Both private wrappers
now explicitly chdir to the repository HolyHammer directory and exec the real
production helper. Their arguments/environment and process-group inheritance
are preserved. Private Holmake declares both executables and the real Store,
learning and sealed-bootstrap loaders as dependencies. Repository helper build
and private focused build ran sequentially with exit0. Fixture bootstrap
already uses absolute HOLDIR paths; other journal/control/base/scratch inputs
are absolute temporary paths, and base-process is not called by this selection.

A bounded owned-group preflight through its own selftest.sml passed aggregate0
in8.91s: actual Store helper ready/go committed a fresh INIT fixture; actual
learning helper and genuine sealed Context bootstrap inspected exact epoch0 /
sequence1 / observation1; inspection preserved journal bytes. All three child
groups exited0, were reaped and are absent (PIDs59565,59570,59598). This startup
proof does not claim full focused acceptance. /tmp/task19-h-setup contains
setup-provenance.json, setup-receipt.json, unique build/preflight logs, actual
exits/timestamps and helper/private/source hashes. Earlier receipt-construction
and cosmetic nonmutating command errors are recorded transparently; neither
changed source nor invalidated the actual preflight0.

A fresh dormant continuation is prepared at
/tmp/task19-h-setup/continuation/gate-pipeline.sh, with run-state.json and frozen
manifest. Its guard checks all14 approved sources, the unchanged full focused
definitions/calls, private wrappers and private Holmake before each phase.
After separate setup review, root may start it with a fresh owned process group
and record PID/start identity/session: it validates/reuses the unchanged-source
routine0 receipt, then focused-build/full original Store/TASK19 plus all3 named
children and parent aggregate, broad upto-parallel, current pinned3 smoke,
all3 extended partitions/exact counts and final static/hash gates. Logs and
certificates go to the new continuation root, preserving old H evidence.
No authoritative long gate was restarted here; continuation has no live owner.
Separate setup review is required before root launches it. Runtime focused,
broad/smoke/extended remain pending; no acceptance completion or commit was made.
macOS remains unverified while runner information is requested asynchronously.

## Retained retry follower join correction — 2026-09-15

The complete H-setup focused run reached31OK then failed the unchanged original
retained-relearn handoff assertion (actual focused/pipeline1 in142.38s).
Owner60607/start197996507, HOL60680 and monitor91857 are terminal/absent; no
broad/smoke/extended gate began. Original logs/certificates remain preserved.
An exact original-function diagnostic printed all16 assertion predicates without
weakening expect: only the two typed timeout predicates failed. Both followers
returned immediate LearningPending("durable reset retry is already in progress");
all14 other predicates, elected owner/shutdown and exact journal state passed.
Diagnostic-before actual1/4.41s is defect evidence, not passing acceptance.

hhLearnSession.sml now distinguishes electing a retained retry from joining an
already-owned service resource. Followers use learning-gate ConditionVar joins
through their deadlines across the election gap and durable-to-scan handoff.
Follower timeout does not cancel the elected resource. Joined retryable outcomes
return the coherently owned pending error without electing extra retries; newer
owners/root transitions are rechecked under the same gate. Launching callers
can cooperatively cancel only their own registered serial. No caller executes
blocking writer I/O, polling sleeps or implicit retry loops in this join.

Whole election/launch exception scope protects interrupt unwind. A local
serial/target claim is stamped atomically with election under a tiny mask;
central cleanup clears that claim once and retires only its matching unregistered
election, preserving exact pending work and interrupt propagation. Fork plus
thread/cancel registration and local claim release share a tiny interrupt mask,
so no live writer becomes untracked and delayed unwind cannot clear a later
same-job election. Gate acquisition, test launch barriers, joins and I/O stay
outside those masks. Tagged roots survive registered caller interruption.
Two internal deterministic seams in Session.sig/sml observe launch and follower
selection (the gate-held join observer must not block). learning-process.sml
lands multiwaiter/election-gap, superseded-owner, shared retryable-error,
launch-interrupt recovery and actual Thread.interrupt registered-caller tests.
Every original selftest assertion and named fixture is unchanged.

Final bounded original+review preflight through selftest.sml passed aggregate0
in47.17s: all16 original handoff predicates true, both timeout results exact;
every new join/unwind case and all earlier bounded reset/settlement/maintenance
fixtures passed, including parent finalization. Actual selected definitions and
new production modules loaded/compiled before those assertions. Final logs,
actual exits/timestamps, driver provenance and source hashes are in
/tmp/task19-j-fix/preflight-final.* and final-source-manifest.json. The earlier
47.65s preflight0 predates the whole-election claim correction and stays separate
supplemental evidence; the final probe was started only after all earlier readers
were reaped. A first intermediate manifest command used a wrong relative cwd;
it made no source mutation, and absolute receipts/final freeze correct it.
Current final h4pedant/diff/extended-shell checks pass.

All14 current sources, unchanged generated fixture revision, freshly recreated
full focused definitions/calls and private helper/Holmake setup are frozen.
No source edits occurred during either reader. Full focused selection preserves
every original Store/TASK19 test and all3 named children plus parent aggregate;
its bytes match the prior full driver because original selftest stayed unchanged.
J changes invalidate previous H434OK routine evidence for the new snapshot.
Historical H routine0 remains preserved, with its scope clarified in run-state.

/tmp/task19-j-fix/continuation/gate-pipeline.sh is prepared but dormant, with no
live owner/session. Guard validates all14 sources/current focused/private setup
before sequential fresh ordinary routine, complete focused originals/named
aggregate, upto-parallel broad, current pinned3 smoke, all3 extended partitions /
exact completion counts, style/diff/shell/finalhash. It uses entirely new phase
logs/certificates and the repaired repo-cwd helpers. run-state.json records actual
old failures/retirements, final preflight and every pending gate. Root must obtain
separate source review before a fresh owned launch; no long gate was started here.
No commit, PROGRESS completion or acceptance claim was made. macOS remains
unverified while root obtains runner information asynchronously per12.3/TASK30.

## Root authoritative J validation launch — 2026-09-15

Separate source rereview at REVIEW_19.md:1644 approves current J source and
closes every prior finding; runtime acceptance is still pending. Root verified
all14 manifest hashes, unchanged original selftest/full focused calls and actual
final preflight0/47.17s before launch. The whole fresh sequential pipeline now
owns PID65389, start_ticks198099337, PG65389; root tool session45059 and root
monitor52665. Current state and actual per-phase logs/exit/timestamps live in
/tmp/task19-j-fix/continuation; resumable state is
/tmp/task19-j-fix/run-state.json. There is no separate gate-pipeline.log;
phase transition stdout is available through root session45059.

routine-build.exit0 constructs the loader; ordinary routine is genuinely running,
with427 passing assertions as of21:11:11UTC. No ordinary runtime completion,
focused aggregate, broad build, pinned smoke, extended partition or pipeline
completion is claimed. Old H434OK and intermediate J47.65s are historical source
snapshots, not current acceptance. Do not edit any compiled/test/build source
while any current reader remains live. If a valid new defect requires a fix,
snapshot identity-checked recursive descendants and named helper-owned groups
before signalling, including groups outside the pipeline PG, then reap/check
all invalidated readers before edits. Require fresh ordinary/full focused
(all3 named children and parent aggregate)/broad/pinned3 smoke/all3 counted
extended partitions/static/hash/cleanup and actual pipeline0 before landing.
TASK19 remains uncommitted; only after its main commit may its ONE completion
log line and auxiliary repo landing commit be made. Next task remains19.

Root fresh J ordinary runtime is now actual0:434OK, routine completion assertion,
515.47s. /tmp/task19-j-fix/continuation/routine.log SHA256
dd4fcd34a9058e66f3f35eb6cec9dd6ecf4d4b75392d0adf2a422e746d5b70b9.
Focused runtime is live with25 Store assertions passed as of21:18:50UTC; it has
no terminal certificate yet. The earlier H434 result remains historical, while
this J ordinary0 is current source-hashed evidence. All remaining acceptance
gates and both landing commits remain pending.

At21:20:05UTC, current full focused original retained-scan handoff expect is
actually OK;32 focused assertions have passed. This is the unchanged assertion
that failed in the earlier H-setup snapshot. The same source-frozen focused
process67538 is CPU-active; its aggregate, all3 named children and every later
gate remain pending. No TASK19 completion or landing commit is claimed.

At21:26:49UTC, the unchanged full controls fixture actually passes all7 assertions:
queued/running/committed transitions, explicit flush receipts, automatic-off
explicit durable learning, interrupted-flush recovery, failed-reset fencing,
original captured relearn after source change, preserved base and bounded
shutdown. Current focused total39OK; automatic coalescing and subsequent
originals/subprocesses/later gates remain pending. Source stays frozen and no
aggregate completion or Task19 landing is inferred from this fixture.

At21:45UTC current full focused has73 actual OK checks: coalescing, bounded
shutdown, terminal cancellation, both pre-enqueue fences, both maintenance
originals, strict-AND compaction, and the entire review-regressions child.
The latter includes all6 reset-owner/all6 atomic settlement cases, successor
retirement, retry election/supersession/shared failure/launch and actual caller
Interrupt, bounded maintenance/recovery/cancel/reset/exact receipt regressions;
its landed subprocess completion assertion is actually OK. Named user-learn
child70404/PG70404/start198313193 is now running outside root PG65389; its
control is /tmp/MLTEMPqUxbCn-task19-review-user-learn. Keep named-owned groups in
any reader retirement audit. Named learn/read-only, original process controls,
full parent aggregate, broad/pinned smoke/extended/final cleanup remain pending.
All frozen hashes still pass; no source edit, completion claim or landing.

At21:52:38UTC the actual landed user-learn subprocess completion assertion is
OK (focused74OK). Parent requires exit0 plus control receipt and group absence;
root also independently confirms PG70404 absent. Fresh user-readonly process
71898/PG71898/start198360396 is CPU-active against the same saved user journal.
Its full exact revision/dependency/model/journal equality assertion and subsequent
original process-controls/focused aggregate/later gates remain pending.

At21:54:38UTC focused75OK includes actual user-readonly completion after the
actual user-learn completion: genuine sealed user-theory evidence survives a
fresh process with exact revision/fact identities/human dependency witness/full
integer model counts and unchanged journal bytes. All3 named action completion
assertions are now present. Root independently confirms both70404/71898 groups
absent; process-controls helper72159/PG72159/start198372852 has begun, proving
the corrected named-fixture aggregate cleanup returned successfully. The full
focused parent completion and broad/pinned3 smoke/all3extended/final cleanup
remain pending; no task landing or aggregate pipeline0 is inferred.

At22:09:47UTC actual original process-control receipts show shared reset
completed/shutdown=complete, and the released old worker failed with journal
epoch changed from0to1, diag-epoch=1, model=true, shutdown=complete. Earlier
original readonly receipt is unchanged=true/model=true/automatic=false/shutdown
complete; production readonly is seeded=true/unchanged=true/shutdown complete.
These are live real subprocess receipts; final original assertions and focused
aggregate are still pending until captured relearn and cleanup cases finish.

Current J full focused is actual0 at2026-09-15T22:14:54Z:83OK/completion assertion,
3451.17s. Log /tmp/task19-j-fix/continuation/focused.log SHA256
e2c123e2edf99484bc06bda5f08c8f2087d3afcf4ff8ef4004f9bcc4e4bd7bc6.
All3 named children, all7 original process-control assertions, retained retry,
reset/maintenance/compaction/deadline/recovery cases pass on frozen J sources.
Named user restart and shared old-writer rejection/captured subprocess relearn
are now actually proven in the complete original affected harness. Every known
old focused/helper group independently absent. Broad upto-parallel has begun;
pinned3 smoke/all3 counted extended partitions/static/final cleanup/pipeline0
still required before any TASK19 main or auxiliary landing commit.

## K — selftest export isolation and truthful existing-build recovery

J final ordinary0/434, full original focused0/83 (all3 named children+parent),
broad0 and pinned versions0 are terminal historical evidence; pinned smoke1
before ATP exposed ignored partial test theories in the production inventory.
J terminal certificates/logs are preserved, not reused for K acceptance.

Implemented signed test-only output owner, preserving main top-level namespace,
with explicit finish before completion assertions and PID-tagged exit fallback.
Normal and exceptional cleanup restores Context/cwd, removes owned trees without
following symlinks, closes traversal streams on exception, and propagates non-
ENOENT failures. Base and learning theory-creating helpers have their own owner;
real repository helper lookup/cwd and correctly quoted config-child cwd fix all
relative startup assumptions. Existing runtime J source/signatures, genuine user
bootstrap/fixture, original predicates/calls and exact counted partitions remain.
Added two cheap routine assertions for Context/cwd/error restoration and actual
fixture exports staying in owned output; dependencies/README reflect the owner.
Exactly16 authorized ignored incomplete stems/64 files were archived with guarded
original path/hash/mtime receipts; complete/unrelated theory outputs preserved.

Current settled proof paths `/tmp/task19-k-fix/`: source-authoritative full
selected definition+affected main-function typecheck0/4.22s; original runtime
open-theory/freshness+landed lifecycle/export/cleanup preflight0/24.44s and parent
bounded-preflight-settled0;20 source output artifacts hash-identical; h4pedant/
diff/shell0. Initial probe1 initialized-theory assumption1 and probe2 private
listTheory missing1 were corrected and remain distinct failed evidence. Earlier
probe3 runtime0 and bounded original fixture0 are separate snapshots; last EOF
whitespace correction occurred after readers terminated, final settled proof0.
Real pinned smoke1/5.18s now exposes genuine stale stdlib ancestor provenance,
not hidden fixture pollution: update -> sorting -> old hol hash.49 direct stale
edges among277 built theories imply130 existing descendant targets/26 dirs.
Receipt `stale-built-parent-provenance.json`; no inventory relaxation/deletion/
fabricated outputs/ATP feature changes. Root-approved sequential cachekey target
rebuild uses real kernel scripts and sanctioned linkToSigobj publication; target
exit/dat revision/SML TDB/SIGOBJ path/hash receipts and whole post-parent audit0
are required. Currently live owner85710/start198666200/PG85710/tool session28417,
`inventory-repair.log` and per-target receipts, canonical `run-state.json`.

Frozen17 source hashes/current exact focused/setup/generated fixture revision:
`source-manifest-final.json` SHA256
70d47e2dfa28bbf55664dfba2b0595023a70a276149f69e4e7f491ab2ae62d1f.
Full fresh ordinary/focused/broad/pinned3 smoke/all3 extended/style/hash pipeline
is dormant under `continuation/`, until mandatory separate review + repair0.
Root owns live waits/terminal acceptance. No prior finding closure is waived,
no acceptance marked complete, no commit/PROGRESS edit; macOS remains unverified.

## K1/K2 implemented — current settled source, separate rereview pending

K1 private monitor uses dynamic birth-tagged launch owner/PG, dormant/missing-log
handling, actual acceptance schema/inventory phase, persistent identities and
explicit external-helper registry. Fresh identity reads reject reuse; certified
gone groups stay retired absent a new validated owned birth. Borrowed nested
receipts retire with ancestor. Environment reports action/control only. Actual
synthetic+real orphan/reparent/SIGKILL/reap/schema/reuse probes0 and dormant0:
/tmp/task19-l-fix/observer-tests-current.exit, observer-proof-current/receipt.json.

K2 signed opaque tokens allocate exact outputs under the parent tree BEFOREfork;
tiny masked fork/raw-ref registration precedes unmasked metadata/exec. Main stays
top-level; base/named/process/nested helpers borrow after repo loaders. Parent
PID guards and original status-cell identity retain exact ownership through full
PG reap, outer failure and child exec/KILL; shared nested PG preserved until root
parent retires ancestor. Native child failure exec exit1 avoids copied Poly/ML
runtime hooks/locks; real missing executable status1 tested. Original150ms hang,
TERM-resistant direct leader/grace/actual SIGKILL/allgroup/status/waiter assertions
remain. Real exported named bool dat/sig/sml observed before forced KILL; exact
subtree absence after reap, killed base and exec-resistant cleanup proven.

Final actual /tmp/task19-l-fix proofs: selected-definition selftest typecheck0/
4.09s; killed-settled0/14.12s/6 checks; named-review-only bounded selector with real
nested resets/all owner+maintenance regressions and parent0/47.68s (ALL3 original
named calls retained and required in full acceptance); runtime original Open/
freshness+Context/cwd/exportlocation+parent0/24.82s; guarded short aggregate0;
h4pedant/diff/shell0. All24 current HH *Theory.* build outputs hash-identical.
Default HOME smoke1 and trace1 exact EROFS on readonly VM base were isolated with
ownedrw /tmp HHstate/scratch, preserving production. Real pinned3 smoke NATURAL0/
169.79s,16/16 reconstructed plus full cache/soundness0; logSHA
2a03c2f0dd2999b8233896b65940814e780f8afc7a1d37e9d44d73d7a16d4e84.
Only later selftest status-ref lookup hardening changed, production unchanged;
fresh pipeline smoke remains mandatory. Initial typecheck1/new-path-assertion1/
real copied-runtime child-exit futex + exactchildKILL/aggregate1 retained separately,
then corrected proofs0; no failure promoted to pass.

Repair natural terminal0:130 numbered real kernel builds+sanctioned uploads0;
full279-built direct-parent audit0stale/missing, root-repair-terminal.json. No live
repair/oldtool28417. Current frozen17 sources, unchanged genuine fixture revision,
full source-exact original definitions/calls and all private helpers manifest
source-manifest-final.json SHA256
5d03ff005bd4b12028b0dec24a04213bfa9ae79f909e8961fa0edb9beef89642.
Final bounded owner113952/start198890625/PG113952/session15089 reaped actual0,
all helper births/PGs absent (final-reaping.json); no reader remains. Canonical
L run-state.json and dormant continuation ready for separate review FIRST.
Then ALL fresh ordinary/fullfocused/broad/pinned3smoke/3 exactextended/static/hash
acceptance gates, source guards each stage; original83 is baseline, measure new
rawcount. No source/runtime predicate waiver, agent/commit/PROGRESS edit or long
acceptance launch. macOS unverified plan12.3/TASK30, no new kernel API trigger.

Prior K/J live instructions are archived; root's obsolete28417 resume returned
Unknown process id. Repair/short/smoke are terminal, L acceptance dormant.


### 2026-09-15 M: L1/L2 corrections; separate review and full gates pending

Current authority is /tmp/task19-m-fix/run-state.json. Prior L/K/J sections and
handles are archived snapshots, not live resume instructions. No reader remains.
L1: signed test-only hhSelftestDirectory.poll_child masks only real nonblocking
waitpid_nh plus raw receipt installation. Interruptible drain_child preserves
actual status across caller interruption. All affected base, named, process,
killed-helper and nested external-reset callers use this shared receipt path.
L2: shared retire_group drives surviving members through original 100ms TERM
then KILL, mandatory leader/status drain and whole-PG disappearance before exact
parent token release, including a leader already reaped. No cleanup I/O, sleeps,
blocking waits, signals or token deletion occur in the receipt mask.
Only selftest.sml, learning-process.sml and hhSelftestDirectory.sig/sml changed
since L. J Session/Store/Assemble production bytes remain unchanged.

Actual final bounded /tmp/task19-m-fix certificates: typecheck-settled0/4.09s
(actual selftest execution of selected declarations plus affected original base
callable); reap-settled0/4.32s/5 checks; killed-settled0/14.08s/6 checks;
nested-settled0/47.55s; runtime-settled0/24.67s; short-settled-pipeline0;
observer-tests0; h4pedant/diff/shell0. Strong reap proof observes the helper's own
no_interrupts attributes inside its callback AFTER real OS reap, queues caller
interrupt BEFORE raw status stamp, then proves caller interruption and saved
EXIT9 with idempotent bounded cleanup. No enclosing caller mask shields it.
Already-reaped real EXIT7 leader retains a live TERM-resistant same-PG member;
shared production test cleanup proves actual SIGKILL receipt, full group gone
and both exact output trees absent. Member reap occurs while driving that group.
Earlier reap1/initial reap/short passes used an outer caller mask: historical
weak evidence only, never final L1 closure. All certificates remain separate.
Nested bounded selector executes actual review/reset/maintenance paths and parent
finalization; it does NOT replace execution of all3 original named child bodies.
All original callables/assertions and genuine named fixture remain in the full
focused driver. Original83 focused checks are a preserved baseline; measure final
raw count. Routine completion4 and extended partition completions10/1/1 remain.

Frozen17 source/unchanged genuine fixture revision/full exact focused driver and
all private setup/observer/orchestration guards:
/tmp/task19-m-fix/source-manifest-final.json SHA256
9ebb8263ed73a1386efb7499836e2b3302db8b6e8ff43c189b38c71e9c126e1f.
check-frozen0, default launch dormant0 and dormant-observation0. Final bounded
owner118063/start198993360/PG118063/session30668 reaped actual0. final-reaping.json
proves owner absent, whole PG empty and every registered helper birth/PG absent;
owned_processes[]. No live handles to resume. Current canonical state includes
actual exits/log hashes, historical dispositions and dormant launch receipts.

Complete fresh acceptance pipeline remains DORMANT pending mandatory separate M
review: inventory-coherence -> fresh routine -> complete original focused/all3
named children AND parent0 -> bin/build -t --seq=tools/sequences/upto-parallel ->
current pinned3 hash/version+real smoke -> ALL3 extended exact10/1/1 ->
style/diff/shell/final source hashes. Each gate requires actual exit0. After
separate approval, root may use:
  python3 /tmp/task19-m-fix/continuation/check-frozen.py
  python3 /tmp/task19-m-fix/continuation/launch.py --start
  python3 /tmp/task19-m-fix/continuation/snapshot.py
Fresh dynamic launch records PID/birth/PG; observer tracks external owned groups
and narrow action/control metadata. No concurrent global builds/SIGOBJ writes;
retire/reap all invalidated readers before any guarded source or setup mutation.

Prerequisite repair remains actual0:130 real kernel target builds/publications,
279 built theories with0 stale/missing direct parent edges; root-repair-terminal
certificate under K, repair85710 PG gone. Old tool28417 resume was rejected as
Unknown process id and is obsolete. Prior unchanged-production real pinned L
smoke natural0/169.79s,16/16 reconstructed plus full cache/soundness0 remains
historical decisive proof (root-isolated-smoke-terminal.json; logSHA
2a03c2f0dd2999b8233896b65940814e780f8afc7a1d37e9d44d73d7a16d4e84).
Fresh M smoke still required. Owned writable /tmp state/scratch wrappers retain
all real proof/cache/soundness predicates; strict inventory unchanged. Intentional
17 inputs and genuine generated fixture revision are manifest-listed, not test
pollution; prior precisely archived ignored outputs remain historical receipts.
TASK19 incomplete until independent approval and all acceptance evidence. No
commit/PROGRESS edit/waiver/long acceptance launch. macOS remains unverified under
plan12.3/TASK30; no new kernel API trigger.


### 2026-09-15 N: repository fixture inputs; separate review pending

Current authority /tmp/task19-n-fix/run-state.json. Approved M pipeline is
historical ACTUAL1: inventory0/build0, then ordinary1 opening genuine relative
TPTP golden test-data/problems/fof.p after output owner changed cwd. No focused,
broad, smoke or extended gate began. Root-terminal-certificates.json under M
preserves exact failed log/exit identities; owner120013/PG and all readers gone.

N changes ONLY selftest.sml against approved M17. Early repository-absolute
holyhammer_fixture_directory binds src/holyhammer/test-data; every existing golden,
parser/version recording, executable runner, global schedule, journal/report and
anchor fixture input uses it. runner-print-e.sh already resolves recordings beside
its own executable; runner-forking-sleeper.sh has no repository-relative inputs.
Helper executables/config subprocesses already load from explicit repository cwd;
HOLDIR-based built inputs stay absolute; .hol/objs paths intentionally remain owned
output-relative. Top-level capture namespace, temporary export owner/cleanup,
strict inventory, original assertions and J production runtime/timers unchanged.
No fake artifact, symlink, input copy, source-output pollution or test waiver.

Actual N bounded pipeline0: current selected declarations selftest typecheck0/
3.33s, full ORIGINAL ordinary harness0/511.33s/436 raw green OK markers, including
both original cancelled-reset ownership assertions and exact routine completion4.
Typecheck/build loader exits separately recorded; actual bin/hol execution0 is
required evidence. Post-run strict built inventory0:279 theories,0 stale/missing
parent edges. h4pedant/diff/shell0. All24 existing HH *Theory.* build artifact
files remain hash-identical before/after. Original full focused baseline83 and
all M added checks/3 genuine named child bodies remain source-exact in regenerated
driver; their full current execution is pending, not substituted by ordinary.
Extended completion assertions10/1/1 and genuine fixture revision unchanged.

Frozen17 main inputs + unchanged genuine generated/built fixture revision + exact
current full focused/typecheck definitions/calls + all private wrappers/setup/
observer/orchestration guards /tmp/task19-n-fix/source-manifest-final.json SHA256
211c4a6907456f2165103e77da5540722e73d0ffdc53691b7eaae5b54cdd0cf7.
Driver-provenance.json records current-source and prior original-driver hashes;
check-frozen0. Owner120857/start199063845/PG120857 actual pipeline0, all gone;
final-reaping.json proves full PG/helper/output retirement and artifact hashes.
The setsid launcher returned0 after native fork; this was not pipeline completion.
Unique disk terminal/identity certificates are authoritative; no live tool session
or reader remains. Default launch and observer safely report DORMANT, owner=null.

Mandatory separate N review before root launches continuation. Fresh complete
source-guarded sequential pipeline: inventory -> fresh full ordinary -> complete
original focused/all3 named children AND parent0 -> mandatory upto-parallel broad
-> pinned3 actual hash/version+real smoke -> ALL3 extended exact10/1/1 ->
style/diff/shell/final hashes. No gate waived; no concurrent global/SIGOBJ writers.
After approval:
  python3 /tmp/task19-n-fix/continuation/check-frozen.py
  python3 /tmp/task19-n-fix/continuation/launch.py --start
  python3 /tmp/task19-n-fix/continuation/snapshot.py
Writable owned /tmp HHstate/scratch wrappers retained. Prior L natural real
pinned16/16 reconstruction/cache/soundness0 and K repair actual130 build/upload0,
279 coherent theories/audit0 remain historical certificates; fresh acceptance
still required. Prior M/L/K/J live instructions and tool28417 are obsolete.
TASK19 incomplete; no long acceptance launch, commit or PROGRESS edit. macOS
explicitly unverified plan12.3/TASK30; no new kernel API trigger.


### 2026-09-16 O: inventory child repository loader; separate review pending

Current authority /tmp/task19-o-fix/run-state.json. Historical N root pipeline
actual1: fresh ordinary0/514.62s, original full focused0/3462.24s/98 cleaned OK
checks, then broad1/19.10s before HH upload to sigobj. Certification child could
not find hhTheoryInventory.ui from the isolated parent cwd. Root's genuine
compiled-module probe reproduced temp-cwd1/repository-cwd0 with sigobj HH absent.
N owner124602/start199138871/PG and every observed reader gone; actual failure
receipts remain continuation/root-terminal-certificates.json under N. No pinned
smoke or extended gate began. Prior N/M/L live instructions are archived.

O changes ONLY test_hhTheoryInventory declaration/setup. Its parent-owned unique
fixture root contains an executable shim that safely cd's to actual HH repository
then exec's actual bin/hol with unchanged "$@" and native status. All certification
calls share this shim; chmod uses argv without rewriting contents. Production
inventory/probe protocol, selected genuine/negative artifact copies and all
original assertions remain unchanged. Parent keeps isolated cwd/context/output
owner; J runtime/timers and other16 inputs byte-identical to approved N.

Actual bounded attempt2 typecheck0/4.99s; exact current original inventory
regression0/39.03s: all12 original assertions plus isolated-parent cleanup pass
while sigobj HH.ui is absent and real local HH.uo present. Strict inventory0:
279 built theories,0 stale/missing parent edges; h4pedant/diff/shell0; all24 HH
*Theory.* build artifacts hash-identical. Short pipeline0/session8841 reaped0;
owner136614/start199585601/PG136614 and outer setsid waiter gone. final-reaping.json
proves complete ownership/output retirement and partial-loader condition.
First private attempt1 inventory1/37.72s lacked the genuine sealed list theory
requested by capture_runtime; no original assertion ran. Private loader now
imports real listTheory. Failed log/exit/source snapshot remain separate. Exactly
one failed O fixture tree was identified by exact shim bytes/actual-run mtime,
archived with per-file paths/hash/mtime receipt and removed; no arbitrary tree
cleanup. Initial private audit count matched only73 top-level green markers;
corrected audit counts all98 cleaned OK checks including child plain checks.
No failed private setup proof is promoted to runtime success.

Scoped focused reuse is PROPOSED pending separate reviewer approval, not a new
runtime pass. Whole approved N selftest reconstructs EXACTLY by replacing ONLY
the unselected inventory declaration. Other16 main sources, all46 shared function
declarations, exact complete selected driver/calls, runtime/private helpers and
genuine fixture revision match N. Actual N focused log SHA256
735bd256825cdab14f5038a569a4a2def8a14b73b25509210221c1ed5549cc16;
actual0/3462.24s/98 checks includes ALL3 named subprocess markers,7 original process
assertions/native SIGKILL/strong helper-own-mask real reap/whole parent completion.
Selected N driver SHA256
28dff89a0782e417130fb68c4b45a9cce4c9a3358ada0e3a16f1759f057e4e87.
O focused-certificate-audit0 separately links that real receipt. No O focused.exit
is fabricated, no audit labelled new runtime execution. Any dependency change
invalidates reuse. All original corpus/M assertions remain; routine4 and extended
partition completions10/1/1 unchanged.

Frozen17 current inputs/genuine fixture/unchanged selected driver closure and all
private setup/audit/wrappers/observer/orchestration guards:
/tmp/task19-o-fix/source-manifest-final.json SHA256
abecf277bc72cab66bee62182c52d14252edc2e28893eb982e3663fcbeece8ad.
check-frozen0; default launch/observer DORMANT owner=null; no reader remains.
After mandatory separate O approval including reuse scope, root may launch:
  python3 /tmp/task19-o-fix/continuation/check-frozen.py
  python3 /tmp/task19-o-fix/continuation/launch.py --start
  python3 /tmp/task19-o-fix/continuation/snapshot.py
Remaining sequential gates ALL actual/fresh: coherent inventory -> current full
ordinary -> explicitly named focused-certificate-audit referencing actual N0 ->
mandatory upto-parallel broad -> current pinned3 hashes/versions+real smoke ->
ALL3 extended exact10/1/1 -> style/diff/shell/final hashes. Private writable owned
/tmp state/scratch wrappers preserved; no concurrent global/SIGOBJ builds or
source edits while readers live. Full acceptance not launched by fixer.
TASK19 incomplete; no commit/PROGRESS edit/waiver. macOS remains unverified under
plan12.3/TASK30; no new kernel API trigger. Prior repair130 builds/uploads0 and
279-parent audit0, prior L natural real pinned16/16/cache/soundness0 are historical
certificates, not replacements for remaining required current gates.


### 2026-09-16 P: private telemetry setup; separate review pending

Current authority /tmp/task19-p-fix/run-state.json. PRIVATE-ONLY correction;
all17 approved O main sources and executed dependency/fixture/selected-driver
closure remain byte-identical. No product/source or private N/O guard edit.
O pipeline overall1 is archived with exact root-terminal-certificates.json:
ordinary0/515.07s, focused-certificate-audit0 linked real N98, broad0/521.53s,
pinned versions/build0, REAL smoke0/16of16/170.33s, then extended1/1914.48s in
first Phase4 partition. The exported helper-registry directory did not exist;
real signed allocate failed publishing its receipt before any fork and cleaned
its failed child output. Production ownership behaved correctly. Owner138677/
start199614318/PG and all observed readers gone. No incomplete partition reused.

P launcher prepares telemetry BEFORE first compiled reader: small shared
prepare_registry validates an owned real private0700 directory and exclusive
writable probe. Pipeline uses the same check, then early real signed-utility
preflight allocates/publishes/releases a child token and finishes parent output
before expensive corpus fixtures. Existing receipts are retained, never altered
by directory validation. Native runtime remains unchanged; no fabricated receipt.
Actual bounded preflight0/0.14s/2 checks, build0, prior-certificate scope audit0,
h4pedant/diff/syntax0, short-pipeline0/session39213 reaped0. Owner191777/
start199947445/PG gone; final-reaping.json proves all signed trees removed and
all24 HH *Theory.* build artifacts hash-identical. Telemetry directory remains
intentional owned evidence with retired receipts, not a live resource root.

Frozen17 source/genuine fixture/unchanged executed N98/O closure, current private
launcher/setup/preflight/observer/pipeline and original terminal certificate/log
hash dependencies /tmp/task19-p-fix/source-manifest-final.json SHA256
c0075b361de57006047528f9b87b556245c882515d11d52f81ddfb6bfd300e0f.
check-frozen0, default launch/observer DORMANT owner=null. Prior-certificate-audit
is explicitly an audit of real previous exits/logs, not new ordinary/focused/
broad/smoke runtime. O ordinary logSHA
a832920d12a0d622902b88a1d6a61381e10031f057bc67f9e198f0b747a2cd61;
broad logSHA1f9203162cf2cc7c3e8d4d89a867c8ad9fcb31a01c5b477adb2ad83ef83c1894;
real smoke logSHA7dc738db9cf232575a10e9e25910b4ffdff22021ea3b33ea6bed34889122e7bb.
Approved N full focused real0/3462.24s/98 checks/all3named/nativeKILL/strongreap/
parent0 retains exact executed-source scope. Current binary hashes/pin-table,
real versions and protocol certificates are validated unchanged. No new pass
files for reused gates are fabricated. Any dependency change invalidates scope.

Mandatory separate P approval BEFORE root remaining acceptance launch:
  python3 /tmp/task19-p-fix/continuation/check-frozen.py
  python3 /tmp/task19-p-fix/continuation/launch.py --start
  python3 /tmp/task19-p-fix/continuation/snapshot.py
Remaining pipeline validates telemetry before readers, repeats bounded signed
preflight, audits prior actual certificates, then fresh ENTIRE tracked
extended-selftest ALL3 partitions with original exact10/1/1 completion and exits0;
strict inventory/style/diff/syntax/final hashes afterward. No incomplete OPhase4
reuse, gate waiver or unnecessary replay of passed unchanged gates. Original
callables/assertions/counts/genuine fixture retained. No concurrent global/SIGOBJ
writers or source/private guarded edits while readers live. TASK19 incomplete;
no long acceptance launch, commit or PROGRESS edit. macOS unverified plan12.3/
TASK30; no new kernel API trigger. Prior live instructions are historical only.

## 2026-09-16 final resolution

All TASK19 review findings are resolved in main commit `a12e95072`. The final
17-file source manifest SHA256 is
`c0075b361de57006047528f9b87b556245c882515d11d52f81ddfb6bfd300e0f`.
The complete P pipeline exited 0 after a fresh full extended run with phase4,
task18, and task19 completion markers, followed by inventory, style, whitespace,
shell, and frozen-source checks. The extended log SHA256 is
`67e261abd4e4db1ee9eac0abc0f5fc2609833bd657e4da810792182c9e8bcd78`.
Its process-control cases proved real restart persistence, reset fencing,
captured-context relearn, TERM-to-KILL escalation, exact output retirement, and
full process-group reaping. The terminal certificate SHA256 is
`eac5efd58ae5b6ab9f46d07442ad2ad3ee4df721609a641939f6fc4d93fa4afd`;
it records zero remaining readers. TASK19 is complete.
