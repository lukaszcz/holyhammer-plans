# TASK_06 acceptance review

Current result: **complete after startup correction**. TASK_07 is unblocked.
Accepted branch `task06-scheduling-reconstruction` at `d7e8fc8fe` includes fix
`8100da38f`, five deterministic startup regressions, 270 passing assertions /
14 goldens, the native user workflow, and sealed dependency/runtime evidence.
Final review and handoff are committed in `/tmp/holyhammer-task06-support`:
`.agent-files/tasks/evidence/TASK_06/REVIEW.md` and
`.agent-files/tasks/handoffs/TASK_06.md`. Raw final narrow evidence is retained
at `/tmp/holyhammer-task06-startup-evidence`; unchanged broad evidence is reused.

## Reverification of the corrected landing

All TASK_06 acceptance criteria now pass; no required work is deferred.

- Reviewed the complete correction diff against `a77a3a2b2`: the original
  scheduler body moved to a fork-parameterized core with both completion
  predicates corrected. Absent reconstruction children no longer block
  cleanup; registered children still require completion. Masked handle
  publication, partial-launch accounting and the public signature remain
  intact. Production always supplies `Thread.fork`.
- Inspected all five startup regressions, including real pending interruption
  and partial launch with a running slice. Final directory and native-workflow
  logs show each passing. The retained old-predicate negative control fails
  the exact original first-launch regression rather than a load/build error.
- Re-ran `python3 .agent-files/tasks/evidence/TASK_06/check_support.py` in the
  retained checkout: **270 assertions, 14 goldens, 28 mapped commits, 2,717
  runtime/input identities; retired dependency audit clear**. The checker
  validates source/raw/runtime seals without rewriting them. Independently
  rehashed all 2,672 pre-workflow identities and all 21 prior raw evidence
  files. All match. Only the five declared prior runtime/input files changed;
  the core functor adds three. The implementation worktree remains clean.
- Reused the validated broad dependency build and final narrow/native runs;
  no relevant source or consumed runtime changed after those runs. The
  service-free seam, checked/minimized proof fixtures, compatibility bounds,
  component mapping and handoff remain valid. Direct selection/freshness and
  evaluation are explicitly later task scope, not incomplete TASK_06 work.
- `git diff --check a77a3a2b2..task06-scheduling-reconstruction` passes.
  No production files, historical experiments or retained runtimes were edited
  during this verification. TASK_07 is the next unblocked task.

## Historical rejection of a77a3a2b2 (resolved)

The following review rejected the earlier premature completion claim. Its
finding is now fixed; keep its diagnostic inputs/outputs as historical evidence.
Required startup exception/cancellation handling was not correct at that commit.

## Reviewed implementation and applicable passing evidence

- Branch `task06-scheduling-reconstruction`, HEAD
  `a77a3a2b2e2dca1ef1c131955f2e651da6d4bf79`, production `401edeb13`.
- Checkout `W=/tmp/holyhammer-task06-support`, based on accepted TASK_05
  `ab50c90c2`; original stopped implementation and experiments untouched.
- Committed handoff: `W/.agent-files/tasks/handoffs/TASK_06.md`.
- Committed evidence: `W/.agent-files/tasks/evidence/TASK_06/`.
- `python3 W/.agent-files/tasks/evidence/TASK_06/check_support.py` passes:
  265 assertions, 14 goldens, all 28 mapped commits and 2,714 runtime/input
  identities; retired dependency audit clear. Rechecked after the diagnostic.
  Its sealed source, runtime and raw-inventory checks passed without rewriting
  records. The build/workflow evidence remains applicable to covered behavior.
- Mapping and service-free options/scheduling/reconstruction seams exist.
  Real checked/minimized ADD1 fixtures cover redundant premise removal,
  binding rejection and oracle provenance. Direct selection and migrated
  public workflows are correctly bounded as later scope, not accepted here.

## Required finding: scheduler hangs on initial worker-launch failure

`W/src/holyhammer/hhSchedule.sml`:

- Lines 271-272 initialize `recon_done = false` and `recon_thread = NONE`.
- Lines 538-541 assign the reconstruction handle only after `Thread.fork`
  succeeds. If that initial fork raises, no reconstruction worker exists.
- Lines 554-566 handle the exception by running `interrupt ()` before
  rethrowing it. This marks launch completion/stopping, but the `NONE` branch
  does not mark reconstruction completed.
- Lines 493-507 require `recon_done` in `completed ()`. Past the hard deadline,
  `await ()` repeatedly kills/sleeps/recurses; no thread can ever set that flag.
  Thus the original launch exception is never propagated. Interruption before
  initial registration has the same missing-worker cleanup invariant.

This violates TASK_06's exception/cancellation requirement and the documented
bounded shutdown contract. Existing interruption fixtures start cancellation
only after slice/reconstruction work is running, so their passes do not cover
this case. This is required TASK_06 work, not a deferral to TASK_07 or review.

## Deterministic directory-selftest reproduction

Raw diagnostic root: `/tmp/holyhammer-task06-review-EEqXKg` (`R`).
No production source, fixture, saved heap or accepted runtime was edited.
To avoid exhausting real system threads, the diagnostic copies the reviewed
scheduler, renames its module/signature to `hhStartupReview`, and replaces only
its two `Thread.fork` targets with a hook raising `LaunchFailure`. The first
fork is reached; neither scheduler child can start. All remaining scheduler
bytes equal the reviewed production source (checked by reversing those exact
substitutions). This is targeted fault injection, not a normal-workflow rerun.

Commands, from R:

```sh
W=/tmp/holyhammer-task06-support
$W/bin/Holmake --maxheap=2048 selftest.uo
HOL4_HAMMER_DIR=$PWD/state \
  $W/bin/hol --gcthreads=1 --maxheap=2048 run selftest
```

Build succeeds. Final selftest exits 1 with:

```text
injected first scheduler fork: true
returned within five seconds (execution timeout=1): false
diagnostic owner joined: true
FAILED: scheduler hangs before reconstruction registration
```

The diagnostic explicitly interrupted/joined its stuck owner after observing
nontermination. No scheduler child or task-owned worker remains running.
The two earlier diagnostic-scaffolding type/load errors are retained in R and
are not behavioral evidence. Final fixture source, injected fork hook and log
are copied beside this review; `review-inventory.json` seals R's final inputs,
source transformation and outputs. Retain R for diagnosis and a regression.

## Historical remaining work (now satisfied)

The actions below were required at `a77a3a2b2` and are now satisfied by the
corrected landing and passing evidence above; they are not current blockers.

Keep TASK_06 unblocked (in progress). Correct startup/partial-launch cleanup
so an absent reconstruction worker cannot be awaited, while preserving joins
for workers that did launch. Add deterministic startup-failure/pre-registration
interruption regression coverage to the directory selftest and rerun affected
checks with updated identities. Reuse unchanged dependency evidence; no broad
experiment is needed. TASK_07 remains dependency-blocked until TASK_06 passes.
No completion-log entry is warranted for TASK_06.
