# TASK_19 handoff — latest R19-F1/F2 fixes, 2026-09-15

## Status

Latest review findings R19-F1 and R19-F2 are addressed in source. Current
acceptance remains **unproven** until the live final gates and independent
rereview finish. No commits were made. This agent did not edit `PROGRESS.md`.
The predecessor implementation and current branch are preserved.

## Latest source changes

- Terminal reset resolution first drops the pending write request, target,
  command, and captured relearn continuation, restores the acknowledged
  control/TASK18 epoch, and removes the reset fence. It then attempts coherent
  read-only refresh. Refresh failure retains a diagnostic, never a write retry.
- A retained write retry requires its live identical command owner. Retryable
  failures stay Running; Cancelled/Failed handles cannot later execute a reset.
- A durable retry may still retain its relearn scan. Concurrent flushes join
  that handoff rather than claiming completion early; terminal jobs clear only
  their own retained scan.
- Deterministic selftests cover retained-retry cancellation and initial
  blocked `try_lock` cancellation by bounded production shutdown, two waiters,
  exact unchanged epoch/digest/generation/bytes through later flush/shutdown,
  failed read-only refresh, and a fresh service/job performing epoch-1 reset.
  A separate real-retry barrier tests two concurrent flush deadlines after
  durable reset and before retained scan submission.
- The same outer `ownership_finalizer` wraps normal and escaping exceptional
  process bodies. A TERM-resistant helper is launched directly as its owned
  group leader; assertions require observed escalation, actual SIGKILL leader
  status, mandatory reap, and disappearance of leader/member/complete group.
- All previous tests survive in the combined routine and explicit extended
  `selftest.sml` harness. The target-thmdata fixture now owns its nonempty
  ambient theory instead of depending on a skipped primary test. The runner
  retains process identities, validates them before signalling, and keeps
  TERM-resistant orphans in its cleanup set. Linux uses exact procfs start
  ticks; BSD/macOS uses process start time and command.

## Actual current evidence

Evidence root: `/tmp/task19-final-fixes/`; `passing-evidence.sha256` records
actual passing-log hashes, and `source-manifest.sha256` records frozen sources.

- `process-cleanup-final.exit`: 0. Log proves exception crossed the outer
  finalizer, TERM survived, KILL escalated, leader reaped with SIGKILL, and all
  group/member disappearance predicates and cleanup diagnostics passed.
- `runner-cleanup-final.exit`: 0. Adversarial runner fixture proves TERM
  wrapper exit 143 while orphaned resistant child receives KILL and is reaped.
- `runner-identity.exit`: 0. Mismatched identity is skipped; matching identity
  is signalled and reaped.
- `inflight.exit`: 0; four passing assertions cover normal and failed
  terminal refresh after initial blocked reset/shutdown cancellation.
- h4pedant, `git diff --check`, and `bash -n extended-selftest`: exit 0 on the
  settled source snapshot.
- `coverage-audit.txt` records all 75 predecessor named test functions retain
  references beyond definitions. Successful completion counters must still
  prove every extended fixture group executed in the live suite.

## Live handles and next actions

`/tmp/task19-final-fixes/run-state.json` records source hashes, start times,
handles, PIDs, and every preliminary outcome/rationale. Sources froze at
2026-09-15 19:22:45 UTC and must remain unchanged during final gate execution.
Revalidate the corresponding process/session before waiting; do not restart on
an observation timeout.

- Initial cancellation/failed refresh: session 21688 terminal **exit 0**,
  4 assertions, 329.27 seconds; `inflight.log/.exit/.time`. Supplemental evidence
  predates the last retained-scan ownership refinement; final gates cover all
  frozen sources.
- Actual outer-finalizer/process-group cleanup: session 88515 terminal
  **exit 0**; `process-cleanup-final.log/.exit/.time`.
- Corrected retained scan/flush handoff: session 29368 terminal **exit 0**,
  111.13 seconds, one assertion; `handoff.log/.exit/.time` proves both concurrent
  flushes time out until the retained scan submits and the owner completes.
- Complete final gate pipeline: session 43402, owner shell PID 26033, start
  19:23:29. Corrected probe passed; final broad is now live (build PID26334,
  HOL PID30039), invoked 19:24:51. It runs fresh `bin/build -t --seq=tools/sequences/upto-parallel`, then all three
  `./extended-selftest` partitions. Builds are sequential because broad startup
  refreshes sigobj. It propagates any failure; `gate-pipeline.log/.exit`,
  `broad.log/.exit/.time`, and `extended.log/.exit/.time` record actual outcomes.
  Every final gate invocation postdates frozen compiled/test sources.

Exact tool resume: `tools.write_stdin` with session_id 43402, empty chars and
`yield_time_ms=60000`. First check live processes via
`ps -p 26033,26334,30039 -o pid,ppid,etime,args`, read log tails and `.exit`
evidence. Pipeline children change per phase; inspect descendants of PID26033
for the actual current build/runner/HOL leader and update run-state. Require
probe success, broad success, every extended partition completion assertion,
and complete pipeline exit0. Record actual OK counts, log/source SHA-256,
final h4pedant/diff-check, and helper disappearance. Complete independent
rereview afterward. No task gate is waived.

Every deliberate preliminary retirement has a `.reason` and terminal outcome in
run-state. Preliminary broad passed routine smokes, then same-file source edits
corrupted an already-open quse offset and produced an identifier absent from
real source; every invalidated reader was retired. One runner build raced broad
sigobj startup (Overlay.ui temporarily absent); no test began. The first process
probe exposed the fixed shell-wrapper leader mismatch; one generated fixture
had extraction errors. The first retained-handoff probe observed immediate
reset fence before the retry request existed; its driver flush joined the first
attempt and never reached the scan seam. The corrected predicate now requires
Running plus published persistence error, proving a retained retry exists.
This also strengthens the retained-cancellation smoke. Its correction happened
only after retiring the then-live broad and queued extended owners. None of
these attempts is passing acceptance evidence.

Intentional new files: `learning-process.sml`, `extended-selftest`. The
untracked `src/holyhammer/skip/` tree was generated hhConfig fixture state and
was removed. TASK21 heap lifecycle and TASK23 public forwarding remain out of
scope. No external blocker is known; required validation is actively running.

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

## K fixture-output isolation — implementation handoff (2026-09-15)

J's actual terminal pipeline1 is preserved in
`/tmp/task19-j-fix/continuation/terminal-certificates.json`: routine0/434OK/
515.47s, complete original focused0/83OK/3451.17s (all3 named children and parent),
broad upto-parallel0/528.76s, pinned versions0; smoke1 before ATP because partial
selftest `hhTheoryInventoryOpenTheory` artifacts polluted the built inventory.
None of those old-source passes is reused as current K acceptance.

K changes only test-lifetime plumbing: signed `hhSelftestDirectory.sig/.sml`
owns a unique temporary cwd/output tree and original Context, restores/removes
on explicit successful finish, and registers PID-tagged exit fallback. Cleanup
checks symlinks before traversal, closes streams after recursive exceptions,
handles only ENOENT as absence, and preserves action errors. Main selftest
starts its owner before its existing top-level declarations; no global ML
namespace/callable is hidden. Final completion assertions follow successful
cleanup. Theory-creating base-process and learning-process own separate outputs;
learning-user-bootstrap and the genuine sealed named fixture remain unchanged.
J Session/Store/Assemble runtime sources/signatures are byte-identical.

Both Store helper lookups, base helper lookup and learning helper lookup now use
explicit repository paths; exec children establish real HolyHammer cwd before
loading their executable/module, then instantiate their own output owner where
needed. The three original config-child shell commands also establish properly
quoted repository cwd while retaining their exact env/assertions. Landed cheap
routine tests cover success/error Context+cwd/tree restoration and actual runtime
fixture exports remaining under owned output. Original predicates/calls and
extended partition counters 4/10/1/1 remain intact. README/build deps document
and include the test-only owner. Exit ownership is installed after module load;
main/normal helper cleanup precedes their final success/exit, and failure exits
have fallback cleanup. HH registry drain retains captured immutable Contexts;
original dual-exit/captured-relearn assertions remain in required full gates.

Exactly16 authorized incomplete fixture stems (64 ignored dat/sig/sml/html
files, no ui/uo) were archived by guarded copy/hash verification before removing
originals. Complete real theories and unrelated files were preserved. Original
path/SHA256/mtime/size receipts are
`/tmp/task19-k-fix/archived-fixtures/receipt.json`. These are generated artifacts,
not intentional source files. New intentional K sources are the signed owner and
base-process edit; prior intentional TASK19 sources/scripts/fixture inputs remain.

Final current-source short proof:
`/tmp/task19-k-fix/typecheck-settled.exit` actual0/4.22s, complete focused
selected declarations plus all4 newly affected original main functions;
`preflight-settled.exit` actual0/24.44s, exact original open-runtime/freshness
predicates plus landed lifecycle/export isolation assertions and final cleanup;
`bounded-preflight-settled.exit` actual0. Repository output mapping (20 existing
HolyHammer dat/sig/sml/html artifacts) is hash-identical before/after, receipt
`output-immutability.json`. h4pedant/diff/shell settled exits are all0. Initial
probe1 assumed initialized theory (actual1), probe2 lacked listTheory in its
private extraction closure (actual1); corrected source/private imports and all
unique logs/exits remain. Probe3 actual0/24.44s and the earlier bounded0 fixture
body/24.52s are separate certificates. The latter real pinned smoke is actual1/
5.18s before ATP on a different stale stdlib ancestor, not an isolation failure.
A final blank EOF was corrected only after all invalidated readers terminated.

New smoke failure provenance: update -> sorting -> hol. Aug24 sorting.dat expects
hol=be4e64d95426a771637372d938ea626c0012541f; Sep9 boss/hol.dat is
8003d734baacea33e6e1089865875e75d17d9212. Audit of277 already-built theories
finds49 direct stale parent edges and130 affected descendants in26 later stdlib
directories. `stale-built-parent-provenance.json` records paths/hashes/edges.
Production strict inventory remains unchanged. Root authorized one sequential
parent-first rebuild of these already-built Theory.uo targets with
`--rebuild=cachekey`, correct post-boss heap band, and sanctioned
`bin/linkToSigobj` publication after each successful kernel regeneration.
Per-target receipts check resolved SIGOBJ sig/ui/uo hashes and generated SML
TDB hash equal to actual dat SHA1. Required terminal post-parent audit must have
zero stale/missing edges; no loader-only success substitutes for regeneration.

Live repair owner85710/start198666200/PG85710 began22:43:15Z, tool session28417;
log `/tmp/task19-k-fix/inventory-repair.log`, per-target plan/log/exit/revision/
publication receipts under `inventory-repair/`, launch `repair-launch.json`.
Resume with `tools.write_stdin({session_id:28417,chars:"",yield_time_ms:1000})`;
validate /proc owner start ticks before monitoring/signalling, never relaunch a
live repair. Canonical current live snapshot and exact actual certificates:
`/tmp/task19-k-fix/run-state.json`. Root owns continued waits and terminal proof.

Complete17 source hashes + unchanged generated fixture revision + current
source-exact full focused/private setup guards are frozen at
`/tmp/task19-k-fix/source-manifest-final.json` SHA256
70d47e2dfa28bbf55664dfba2b0595023a70a276149f69e4e7f491ab2ae62d1f.
Source/driver edits require retiring/reaping every invalidated reader first.
No concurrent broad/Holmake/SIGOBJ builder. Complete fresh K acceptance is
DORMANT pending mandatory separate review and prerequisite repair0:
`/tmp/task19-k-fix/continuation/gate-pipeline.sh`/`launch.py`, source guards before
every stage, fresh ordinary0, complete unchanged original focused83 assertions
(all3 named children+parent0), mandatory broad0, current pinned3 versions/SHA and
real smoke0, all3 extended partitions with exact10/1/1 completions0, style/diff/
shell/final hashes0. Routine gains2 cheap assertions; exact4 Phase4 count remains.
No long K acceptance gate has begun. TASK19 remains incomplete until these
actual certificates and separate review close; no commits/PROGRESS mutation.
macOS remains explicitly unverified; root requested runner information for
plan12.3/TASK30, with no inferred platform pass or new kernel API trigger.

## K1/K2 implementation handoff — 2026-09-15 23:24 UTC

Implementation is settled; mandatory separate rereview and ALL fresh acceptance
remain pending. No agent, main/aux commit, PROGRESS edit or long acceptance
launch. J Session/Store/Assemble runtime/signatures and genuine named fixture/
bootstrap are unchanged. Intentional sources remain the17 manifest inputs;
generated fixture outputs/archived partial exports are evidence, not new inputs.

K1: private continuation reads its fresh birth-tagged owner/start/PG receipt,
supports dormant owner=null and missing/not-started logs, and uses actual
acceptance_pipeline/prerequisite_repair schema including inventory-coherence.
Persistent birth-checked ancestry plus explicit helper receipts retain external
PG/orphan ownership. Fresh /proc identity confirmation rejects PID reuse; a
certified-gone PG cannot be revived by its number alone. New valid owned births
can acquire reused numbers. Retired ancestor receipts retire nested borrowed
subtrees. Only action/control selectors are reported; no environment dump.
Dormant/live/completed/schema/synthetic-reuse and real reparented external-PG
SIGKILL/mandatory-reap proofs: observer-tests-current.exit actual0 and
observer-proof-current/receipt.json. Current dormant launch/observation actual0.

K2: signed test utility allocates opaque owner-PID/path tokens inside the active
parent export tree BEFORE fork. A tiny interruption-deferred fork/raw-ref stamp
registers resources before unmasked setpgid/receipt/exec effects. Helpers load
from real HolyHammer cwd then borrow the declared output via explicit env;
borrowed finish restores Context/cwd without deleting parent/nested outputs.
Base, named/review, process-control and nested external-reset callers retain
exact tokens until leader + complete PG reap, including failure/outer exception/
TERM/KILL/exec. Nested resets retain the original shared outer PG and its root
parent retires the whole ancestor tree. Parent PID guards reject inherited fork
finalizers. Process-control output tokens key by PID AND original status-ref
identity, preserving original4-tuple/status/deadline predicates across reuse.

The original hang now genuinely kernel-saves/exports a tiny named bool theorem
before its original ready/wait/150ms-timeout path. New bounded hang-kill proof
observes real dat/sig/sml in exact owned .hol/objs BEFORE SIGKILL, then exact-tree
absence AFTER full-PG reap. Original exec-resistant direct leader/TERM grace/
actual SIGKILL predicates remain and gain exact output absence. Real missing
exec and killed base helpers have parent cleanup proofs. Post-fork ML exit was
observed stuck in copied-runtime futex; native /bin/sh exec exit1 now skips ML
hooks/locks, with self-KILL fallback, and actual missing exec returns EXITSTATUS1.

Current FINAL source proof under /tmp/task19-l-fix:
- typecheck-settled.exit0/4.09s: actual bin/hol selftest, all current selected
  focused declarations plus original affected base callable, not loader0 alone.
- killed-settled.exit0/14.12s:6 actual export/SIGKILL/native-exec/base/parent checks.
- nested-settled.exit0/47.68s: current named launch/cleanup/predicates with bounded
  private review-regressions-only selector; real initial/retained reset, owner/
  election/receipt/maintenance regressions and nested shared-PG retirement0.
  All3 ORIGINAL named calls remain intact in main/fullfocused; not claimed run
  by this short selector, and all3+parent remain REQUIRED in final acceptance.
- runtime-settled.exit0/24.82s: original Open/freshness plus owned Context/cwd/
  export location assertions + whole parent cleanup0.
- short-settled-pipeline.exit0; source/driver guards before every stage and end.
- h4pedant, diffcheck and shell settled exits0. All24 current HolyHammer
  .hol/objs *Theory.* artifacts are exact hash-identical before/after runtime
  and real smoke: build-output-immutability.json (different scope from old20).

Real pinned smoke NATURALLY passed16/16 reconstructed plus actual full format,
cache and soundness checks, actual0/169.79s; log pinned-smoke-isolated.log SHA256
2a03c2f0dd2999b8233896b65940814e780f8afc7a1d37e9d44d73d7a16d4e84;
root-isolated-smoke-terminal.json and smoke-natural-terminal.json certify PG
106797 empty and no retirement signal. It preceded only the selftest status-ref
lookup hardening, with production/smoke unchanged; fresh full pipeline smoke is
still required. Default HOME smoke1 and straced1 were VM base ext4 read-only
mkdirat ~/.hol4/hammer/problems EROFS; isolated /tmp writable hammer/scratch
preserves every proof/cache/soundness predicate. Private routine/focused/broad/
smoke wrappers own writable state; tracked extended already owns each partition.
Pinned3 binary hashes/version receipts unchanged (E3.2.5-ho/Vampire5.0.1/Zipper2.1).

Every failed intermediate is preserved: typecheck1 mask callback type mismatch;
killed1 new artifact assertion wrongly omitted .hol/objs; killed2 exact child
104189/birth198827265 stuck after deliberate missing exec, identity-checked KILL,
mandatory parent reap and aggregate1; later native-exit proof0. Earlier killed3/
short-final passes are historical snapshots, current settled certificates above.
No failed/retired certificate is overwritten or promoted to aggregate success.

Repair is TERMINAL0, all130 numbered targets real kernel build+publication0;
279 built theories,0 stale/missing direct parent edges. Root certificate
/tmp/task19-k-fix/root-repair-terminal.json. Repair owner85710/group entirely
absent; old tool28417/live instructions are obsolete, never relaunch/resume it.
A corrected root target glob excluded the131st post-audit file; no repair fail.

Complete frozen17 source + unchanged genuine exported/built fixture revision +
complete current focused definitions/calls + every used private helper manifest:
/tmp/task19-l-fix/source-manifest-final.json SHA256
5d03ff005bd4b12028b0dec24a04213bfa9ae79f909e8961fa0edb9beef89642.
Current source guards0. Final bounded owner113952/birth198890625/PG113952/session
15089 actual0, owner/entire group gone; every registered helper birth and PG
absent, receipt final-reaping.json. No owned reader remains. Canonical latest
state /tmp/task19-l-fix/run-state.json; old K state points here as historical.

DORMANT complete fresh acceptance pipeline is continuation/gate-pipeline.sh:
inventory0 -> fresh routine0 -> full ORIGINAL focused baseline83 plus new
assertions, all3 named children AND parent0 -> mandatory upto-parallel broad0 ->
pinned3 hash/version+smoke0 -> ALL3 extended partitions exact10/1/1 and exits0 ->
style/diff/shell/final hashes0. Main routine exact4 unchanged. No predecessor
call/assertion removed. Actual final rawOK count must be measured, not assumed83.
Root may launch ONLY after mandatory separate approval:
  python3 /tmp/task19-l-fix/continuation/check-frozen.py
  python3 /tmp/task19-l-fix/continuation/launch.py --start
  python3 /tmp/task19-l-fix/continuation/snapshot.py
launch.py is dormant by default and records fresh PID/birth/PG/log. No concurrent
build/Holmake/SIGOBJ writers. Any source/test/private-guard edit first retires and
reaps invalidated readers; retain unique actual certificates. macOS remains
explicitly unverified under plan12.3/TASK30; no new kernel API trigger or waiver.

Prior K/J sections are archived snapshots. Root rejected the original28417
resume as Unknown process id; use the terminal repair/root certificates and
current L state instead. There is no live handle to resume before fresh review.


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

## 2026-09-16 final landing

TASK19 landed in main commit `a12e95072`. The final P source manifest contains
17 files and has SHA256
`c0075b361de57006047528f9b87b556245c882515d11d52f81ddfb6bfd300e0f`.
Root independently matched every current source to that manifest before staging.

Final P validation owner 193399/start 199978025 completed with pipeline exit 0.
The maintained extended harness ran in full and completed phase4, task18, and
task19 exactly once, with 721 `OK` assertions. TASK19 included genuine user
learn/read-only restart, old-writer rejection, captured-context relearn, timeout
and SIGKILL cleanup, and strong process-group reap tests. Its log SHA256 is
`67e261abd4e4db1ee9eac0abc0f5fc2609833bd657e4da810792182c9e8bcd78`.
Inventory coherence, h4pedant, whitespace, shell syntax, and the final frozen
source guard all exited 0. The root terminal certificate is
`/tmp/task19-p-fix/continuation/root-terminal-certificates.json`, SHA256
`eac5efd58ae5b6ab9f46d07442ad2ad3ee4df721609a641939f6fc4d93fa4afd`,
and records that all observed readers and process groups are gone.

Unchanged-source certificates also cover the complete focused selection
(actual exit 0, 98 checks), ordinary HolyHammer harness, explicit
`upto-parallel` build, and real pinned prover smoke (16/16 kernel
reconstructions). Independent review approved the implementation and certificate
scope; root found no remaining valid issue. TASK19 acceptance is complete.
