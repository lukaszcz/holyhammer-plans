# Candidate public lifecycle audit / driver preparation

Status: preparation only; **not launch-ready or an engineering pass**.
Authority: current `TASK_18_learning_lifecycle.md` and `REFERENCE_REFRESH.md`.
Historical missing references, the 503/560 failure and predecessor checkers
remain unchanged. No native HOL process, benchmark, prover or build was run
for this audit. Only the two new candidate files in this directory were written.

## 1. Audited identities and read-only verification

Temporary donor checkout: `/tmp/holyhammer-task18-repair` (W).
Temporary raw root: `/tmp/holyhammer-task18-allocation-evidence` (E).
W HEAD is documentation commit `e2f08bc24`, not literally `fc999e037`.
All 134 tracked `.sml`/`.sig` files found under W/src/holyhammer and all 64
under W/src/AI match `fc999e037c75667c7817d9a5ce2186a31d425484` exactly.
Generated/ignored test/oracle sources also exist; they are not thereby asserted
to be tracked candidate sources. Their consumed identities are in the plans.
The receiving checkout HEAD is `5652a314a9aa7990eed191f17f77a75bf9ac7ba3`:
**its current src/ tree is not the audited candidate**. Do not build this driver
against it accidentally. Documentation-only preparation requires no rebuild.

Executed read-only command (exit 0):

```sh
python3 -B /tmp/holyhammer-task18-repair/.agent-files/tasks/evidence/\
TASK_18/allocation-followup/verify.py
```

It verified all 596 `coverage.json` file hashes; all 3,487 public consumed
archive members; the 476-member workflow archive against its source manifest;
raw/event/log/clock arithmetic; four-state retained ranking parity; successful
build/test exit receipts; and zero-launch completed feasibility restart.
Its final message about requiring 560 historical inequalities is historical
policy, superseded by REFERENCE_REFRESH, not a new launch prerequisite.
It still correctly reports no engineering acceptance.

The coverage manifest SHA256 is
`d6306f5739270dca90cafaca3ca66fdff2c19e1c3bd587e27d7c296d8967ec2f`.
The ordinary runtime is restored, and deliberately differs from archived clock
objects. The old native runner audits live clock objects, so its `run` command
is NOT an appropriate revalidation after restoration. Do not rerun prepare,
freeze or workflow over their existing roots.

Selected ordinary runtime SHA256 identities (all rooted at W):

| File | SHA256 |
| --- | --- |
| bin/hol | c1456e024baf299e1b0d9ce252a59ec6e2720ec89f9959bd9bfcb974b82967a1 |
| bin/hol.state | 1efb3df70958a02580c0c139dfba10c472b972252ad4520585e5ecf425f2604d |
| bin/hol.state0 | afce05d1968d297bcdc0fd2c9f5aa0f7e2fb776d12de7a3902adef43c19329ca |
| src/num/termination/numheap | 6875f38a6a935114be7346359cde17ef22eeb75be61f6af1d941a662120d34e5 |
| src/holyhammer/runtime/holyHammer.state | 9a26f2d23b2f47c1560439aa3063b71796202fcd6d6caa62ef058aa52a2fdcb4 |

The child image is 7,997,894 bytes. Build logs disclose saved-state ancestors
`bin/hol.state0`, `src/num/termination/numheap`, `bin/hol.state` under the
inherited `/tmp/holyhammer-task06-support` alias. Retaining only the child
image is insufficient; preserve the whole executable/ancestor/object closure.

## 2. Directly reusable coverage, subject to retention

These are verified evidence for their own consumed identities. Copy/archive
and readback-verify them under `.agent-files/` BEFORE claiming durable reuse.
This audit has not made those large copies; `/tmp` remains their current
storage location, not an acceptable final handoff dependency.

| Coverage | Direct evidence / limits |
| --- | --- |
| Allocation and main semantics | E/selftest-corrected.log: 13,661 OK, exit 0, 105.29s, peak 3,185,172 KiB. Includes literal-symbol/frequency/representative, shared-tail and retained-context typed ranking tests. Reuse unchanged source semantics; no need to repeat this broad test merely for these two new files. |
| Affected integration | E/broad-build.{log,time}: upto-parallel, exit 0, 112.79s. Reuse for unchanged kernel/ordinary libraries. |
| Ordinary code-only runtime | E/{runtime-workflow,final-runtime-workflow}.{log,time}: 12 OK each. Final workflow follows restoration of ordinary objects. |
| Actual public lifecycle/proof | E/workflow-v2: 11 fresh execs, 117 assertions, all completed. Explicit empty save/load, real uncached E ATP plus checked replay, nonempty restart counts/proofs/DF/all-method ranking parity, duplicate delivery, repeated serialized loads/epochs, theory/namespace restoration, errors, unsaved reset versus reset+save, unread-FIFO/NUL-path ordinary isolation. |
| Actual realistic restore | E/public-v2: four fresh **MeSh-only** file restores, exact E/R/G/M ranking parity and operation clocks, six assertions each. One sample/state and one-goal/batch clocks are NOT the new full matrix or per-goal warm evidence. |
| Restart mechanics | E/public-restart.log: completed feasibility driver launches zero native processes. Reuse the no-retry principle, not the old runner's hardcoded paths or adequacy as the new controller. |
| Style | E/pedant-directory.log and retained source identities. New template received separate static whitespace checks only. |

The actual donor measurement is W/src/holyhammer/lifecycle/measure.sml
(SHA256 `6e9948f6a0a7e05ae5190c4aca1ec8957d1ea6e3b211e465f365fb503d10e9e5`).
It calls public `hh_learning_load`, `select_current`, observation/save/reset/
reload, but has no 20-round matrix, always starts at integral/gauge', and
measures an eight-goal batch. Do not divide that batch into fabricated calls.
The new template replaces those timing limitations without editing the donor.

The reusable lifecycle fixture is
W/src/holyhammer/lifecycle/selftest.sml (SHA256
`251bc3f8aa24582e34e6146ed3d35aeeef6f387c42d1404cb717bbebb9b3b720`).
Its `read-only`, `missing`, `load-error`, `inactive-load`, `scan-save/scan-load`,
`volatile`, `volatile-provenance` and task-owned interruption modes are useful
existing tests, NOT all exercised by the 11-row allocation workflow. Preserve
applicable earlier receipts rather than asserting that 117 covers them all.
TASK17's hhDeltaIO/Store/Bounds tests cover fault phases, bounds, transactional
publication, pending interruption and durability; reuse unchanged boundaries,
not a new host-crash experiment. The old source-patching fault-tests.py is not
a directly runnable current driver: its exact replacement needles are tied to
older code. Leave it unchanged; retain its old receipts as predecessor evidence.

R1-R6 preservation map: R1 scheduler replay, R2 mixed ordinary/learned dispatch,
R3 dependency-before-cap, R4 volatile duplicate provenance, R5 independent
aggregate failure/resume, R6 bounded batch admission remain in the tracked
candidate source. Main tests cover their integrated source paths, but this
is not a fresh independent R1-R6 receipt audit. In particular, R4's fresh
`volatile-provenance-{absent,existing}.log` receipts are under
`/tmp/holyhammer-task22-evidence/current/public`, not workflow-v2. Retain
TASK22/current manifests, tests/runtime identities and the relevant R1-R6
receipts before crediting that broader preservation coverage. Changing only
the clock image requires clock equivalence/code-only isolation qualification,
not another unchanged foundation build; a real dependency change invalidates
only the corresponding coverage.

## 3. Fixed inputs and archive dependencies

The original semantic inputs remain mandatory: 279 theories, eight ordered
goals, n=128, empty ReferenceContext, 27,587 admitted rows / 29,376 raw
bindings, aliases/native order/ties/ordinary dependencies intact. Goals are:
`integral/gauge'`, `gcd/IS_GCD_MINUS_R`, `seq/SEQ`, `bool/BOOL_CASES_AX`,
`sigma_algebra/IN_PROD_SETS`, `transfer/right_unique_EQ`,
`HolSmt/real_div_smt_rdiv`, `divides/ALL_DIVIDES_0`.

| Input | SHA256 |
| --- | --- |
| E/goals.tsv | c50180dd6b54efc52aa343a137ae945db0e68344551c84227dde6feb254fe4ec |
| task04-evidence/natural-plan-v5/paths.txt | 23fc7bae6302372dd07bcd9479b6b86589294ad55b625af4e198bc41ed658cf5 |
| task04-evidence/natural-plan-v5/theories.txt | 0638d201d63c0918f282ab02a0928f79f97ccd5442e8140d96a27973ac5c6f0d |
| TASK17 acceptance-v2/E.delta (0) | 95090294e2c8c98f7928298dcc37b4d27716c50412ad2e30799b029f670359bb |
| TASK17 acceptance-v2/R.delta (1024) | bb610b6a5ee4a1ca4b61b814a7e3a73e6cc202f396346042f1e7b8c5319bc6cf |
| TASK17 acceptance-v2/G.delta (4096) | 71b1e14befb13118196b5684ae460a16faba03e93c7d558417243bda843117a1 |
| TASK17 acceptance-v2/M.delta (8192) | cd571b2d0119f251711c298b0c569bf13faaf4924309710646cd405bce26fc5c |

Checkpoint originals are `/tmp/holyhammer-task17-evidence/acceptance-v2/*.delta`.
Do NOT use E/public-v2/*.delta indiscriminately: those are update/save outputs;
only M happens to match its input because the bounded update did not add one.
The public archive includes all four original inputs and the fixed theories.
Its 3,487-member plan has 2,999 repair-evidence entries (principally theory
.sml/.sig/.uo/.ui/.dat), 477 checkout entries, plus external inputs/drivers.
The path list contains old absolute paths: retain original bytes as history,
but generate a NEW relocated load-path file with independently checked exact
theory/object mapping; do not rewrite the old file/checker.

Archive inventory to carry into a NEW
`.agent-files/artifacts/task31/reference-refresh/<epoch>/`:

1. Entire E, including failed build/selftest/pedant attempts, plans, started
   receipts, all logs/times/checkpoints, patch, clock recipe and ordinary
   workflow manifest. Approximately 65 MiB as currently stored.
2. E/public-consumed.tar.gz: 27,851,650 bytes, 3,487 members,
   143,296,731 uncompressed bytes; SHA256
   `1fd21b01c661fef30feb8f32305bd5f9b0239e6ab3750bd7cba894a8ee098b1a`.
   E/workflow-consumed.tar.gz: 19,285,855 bytes, 476 members,
   111,111,793 uncompressed bytes; SHA256
   `3d14fbcba58f3265aa46793d450bbb31d559599405e4d5dfc2cbcac2664e93c8`.
   Both archives' member contents were verified in this audit.
3. W/.agent-files/tasks/evidence/TASK_18/{allocation-followup,repair},
   coverage.json itself, donor lifecycle/runtime/test sources and every file
   transitively referenced by coverage.json/public-v2/plan.json/workflow-source.
   Preserve original absolute-path manifests; add a relative location map.
4. The four predecessor `repair-evidence/public-feasibility-v1/*.json` ranking
   receipts, and repair clock-equivalence recipe. They are read by the old
   verifier; some are already members of public-consumed, but live `/tmp`
   references must be mapped to verified extracted members for relocated reuse.
   Retain recovered input audits/fixtures and the recovery missing-path/hash
   manifest as a loss record, NOT the 26 missing files as launch dependencies.
5. Applicable TASK17 accepted/correction evidence plus manifests. Existing
   archive availability and whole-archive hashes were checked here:
   `/tmp/holyhammer-task17-accepted-evidence/evidence.tar.gz`, 77,042,150 bytes,
   SHA256 `731d7d6959632a6c8b9939cf51214fb7d0acc77fb6813e364975dc400c189e6a`;
   `/tmp/holyhammer-task17-correction-evidence/evidence.tar.gz`, 403,441 bytes,
   SHA256 `3bcb0fc68bbe68da8eff1632a7e9e0c78680c06a1b8faecf3aa09983d1cfc360`.
   Their full member-level coverage was not reaudited here. Also retain needed
   original TASK18/public-v1, public-faults and TASK22/current receipt closures.
6. NEW independent per-method/per-state/eight-goal ranking and learned-state
   fixtures, exact corpus qualification, reference pinned source graph,
   generated commands/driver/checker, synthetic tests and new consumed image.
   Four old MeSh first rankings cannot serve as the independent 16-arm oracle.

Record compressed and member hashes, inventory completeness and extraction
readback before reuse. Allow staging for at least 243 MiB of the two consumed
archives' uncompressed members alone, plus retained originals, TASK17 closure,
new reference/runtime/receipts; do not assume deduplication saves space.
Check actual free space/headroom before freezing. Local `.agent-files/`
retention shares the checkout's failure domain; no off-host backup is claimed.

## 4. New candidate template and clock/runtime requirements

`candidate.sml.in` is an environment-driven SML template: copy it unchanged to
an epoch driver directory as `candidate.sml`. It deliberately requires a NEW
clock-only code image exposing this read-only interface:

```sml
structure HHRefreshClock : sig
  val snapshot : unit ->
    {bootstrap_seconds : real, hook_seconds : real, hook_calls : int}
end
```

No such interface is exported by the currently archived `clock.state`.
That image prints `EXTRA` only during capture; ordinary kNN/MePo do not capture.
Calling capture just to obtain their clocks would destroy learning isolation.
Therefore the old image/clock-print parser is NOT directly usable for this
new driver. Prepare neutral instrumentation in NEW copied sources/image only,
never by editing predecessor sources, signatures, checkers or sealed receipts.

Required clock recipe: start bootstrap timing immediately before `originals`
in hhDeltaContext (before its eager witness/index construction); stop before
initial_reader. Record only the hook's added work, starting AFTER the original
reader returns, through witness/index installation; accumulate calls/seconds.
Publish these numbers to HHRefreshClock without a context/library capture.
The image retains the eager bootstrap duration measured during code-image
construction. Carry that duration into charged startup as before, not zero.
Snapshot must do no GC, file IO, selector work or lazy setup. Inverse-check the
copy against the exact candidate source, freeze all instrumentation and builder
identities and guard the image with CodeOnlyStart/End's unchanged-context,
zero-library/zero-model tests. No corpus/features/checkpoint may be built in.

The template starts a flushed entry marker before loading public code/helpers,
then times all setup before ordinary theory import, the imports, and everything
after them through explicit restore and the first actual public selection.
It reports bootstrap/hook/setup/post components, restore/rank components and
an explicitly named driver subtotal. The parent must retain launch-to-entry
and launch-to-flushed-complete-first-result observations. Freeze matched clock
accounting for reference and candidate BEFORE trials: post-theory charged
latency includes launch-to-entry + driver setup + saved bootstrap + import-hook
work + post-import first-result elapsed. Ordinary import wall time is separately
reported, not substituted for charged hook time. Marker/pipe overhead is
conservatively included; apply the same neutral entry protocol to the reference.
The parent cold boundary includes actual image/executable/dependency/import
loading. Do not mistake the driver subtotal for a complete cold clock or add
restore/rank a second time (they are already in post elapsed).

Each process chooses ONE method before explicit load; E/R/G/M all pass an actual
checkpoint path. Learned arms require LearningLoaded with exact active count
and no inactive reasons; ordinary arms require LearningSkipped. All timed
rankings use `holyHammer.select_current`; no pure codec/model installation,
in-memory acquisition or preceding selector substitutes for public restore.
There is one cold call, then 20 complete eight-goal rounds cyclically rotated
by 0/1/2. Every warm timer encloses one public call; every full ranking is emitted.
After the final timed call, learned state counts/DF/observation snapshot are
emitted for exact independent fixture comparison. Ordinary diagnostics never
call learning_info/state; they require zero NB captures. No update/save/reset
is mixed into these ranking trials: retain lifecycle tests for those controls.
The snapshot is a projection diagnostic, not a complete wire/provenance oracle;
checkpoint identity and prior public persistence tests remain necessary.

## 5. Future command contract (NOT executed)

After verified archival, clock-image qualification and synthetic controller
checks, a NEW sandbox wrapper must map all inherited saved-state/object aliases
to the candidate closure, NOT to the receiving checkout or predecessor roots.
The old repair/run.sh additionally creates old output directories; copy/adapt
it in new files rather than invoke it for new trials. Keep predecessor mounts
read-only; permit writes only to the new retained epoch output/work directory.

For one planned process, the controller supplies absolute retained paths:

```sh
export HHREF_EPOCH=<frozen-epoch> HHREF_ROW=<frozen-slot>
export HHREF_METHOD=mesh HHREF_STATE=M HHREF_ROTATION=0
export HHREF_PATHS=<epoch>/inputs/candidate-paths.txt
export HHREF_THEORIES=<epoch>/inputs/theories.txt
export HHREF_GOALS=<epoch>/inputs/goals.tsv
export HHREF_CHECKPOINT=<epoch>/inputs/M.delta
cd <epoch>/driver
/usr/bin/time -v -o <epoch>/rows/<slot>.time \
  /usr/bin/timeout --signal=KILL 600 <candidate>/bin/hol run \
  --holstate=<epoch>/runtime/candidate-clock.state \
  --minheap=4096 --maxheap=4096 --gcthreads=1 candidate
```

This is the inner command, not a complete benchmark controller: parent launch/
first-entry/first-result clocks, stdout capture/flush framing, resource/start
receipts, identity checks and fail-closed restart must wrap it. A started row
without valid completion invalidates the epoch; retain errors/slow rows, never
retry or replace. Completed rows must recheck hashes and launch nothing.
Prover binaries are unnecessary for this selection matrix. Repeating the
separate lifecycle proof workflow needs real registered E, a fresh writable
work parent, HH18_* controls and fresh execs with the ordinary guarded runtime.

No arm sharing is proposed: 16 logical arms, three processes each; round 0
forward E/R/G/M then kNN/MePo/NB/MeSh, round 1 reversed, round 2 forward.
Reference three-process blocks (rotations 0/1/2) go before candidates, after
candidate 24 (halfway through round 1), and after candidate 48. Freeze all slots
in the new controller manifest. This yields 48 candidate + nine reference
processes, 60 candidate warm calls/goal/arm, 180 reference calls/goal, and all
512 required latency decisions plus independent reference-validity checks.
The nine new references use independently pinned natural sources at
cccaa27d7099cbadc886983020cbe745db7793f3, not the candidate/TSV adapter.

Reuse existing builds for unchanged components; build/qualify only the new
clock runtime and genuinely changed dependencies after archive preparation.
Use 4096 MiB fixed min=max, one GC, serial trials, 600s timeout, observable
memory/disk/headroom limits; no forced GC, hidden prewarming or enlarged heap.
Four old MeSh samples had parent first result 14.88-15.84s, but omitted the new
20-round work and do not price the whole profile. Historical 40-53s/process
suggests 38-51 minutes for 57 processes, excluding qualification/build/audit.
Recalculate and freeze a hard serial budget before launch; this audit does
not authorize spending it. Current host resources/cache exclusivity were not
measured here; historical 32 GiB availability is not a current guarantee.

## 6. Remaining preflight / validation scope

Static-only checks passed: no tabs/trailing whitespace, one explicit public
load, actual public selector, and three rotations each giving 160 calls with
20 observations per goal. No native SML compilation/typecheck is claimed.
Template SHA256:
`8dd33293d8dc68e8a7a6ef8b563b332e6a315b20674f02bd9c51a8a10968a4ee`.

Still required: durable archive/location map/readback; new neutral clock bridge
and guarded runtime qualification; exact independent input/state/method oracles;
new reference driver and fail-closed controller/checker; fixed slots/resources/
budget; synthetic Decimal50 boundary, clock/identity/noise/error/interruption
and zero-launch restart tests. Preserve first receipt bytes on restart. Only
then consider native trials. No old historical checker edits or historical raw
reconstruction are required or allowed by this preparation.
