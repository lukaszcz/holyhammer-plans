# TASK_16 independent review

Verdict: **SOURCE NOT APPROVED** — finding 1 must be addressed.
Baseline: `d54614864` (Task15). Reviewed the frozen HANDOFF_16 source;
all five hashes matched before and after review. Read TASK_16, applicable
AGENTS.md, plan §§1–4, 7.2, 9.3–9.4 and 10.1, and the Task19/23 boundaries.

1. **[P1] Default-test children inherit settings that invalidate their
   assertions and deterministically break the normal harness.**
   `src/holyhammer/Holmakefile:97` always supplies a fresh
   `HOL4_HAMMER_DIR`. Both child commands at `selftest.sml:4559–4575`
   inherit it, while `selftest.sml:4604–4619` requires the synthetic-home
   state directory (and uses that directory for the no-HOLDIR base).
   Production `hhConfig.state_dir` correctly honors the override.
   Independently executing the unchanged configuration section reproduced
   both assertion failures and parent exit 1. With only the inherited
   directory removed, the same probe exits 0. The children also inherit
   learning-option environment variables: a separate run with
   `HOL4_HAMMER_LEARNING_AUTOMATIC=false` and no directory override again
   fails both children and exits 1.

   **Action:** isolate the default children from the directory override
   and the six learning-option environment variables whose defaults they
   assert. Keep the normal Holmake state/scratch overrides, the explicit
   override child, and the complete harness flow. Do not weaken
   `state_dir` semantics or remove the default-path assertions. Validate
   the corrected config parent/child contract under the normal inherited
   directory and an ambient learning override before the parent's gate.

Other acceptance checks found no additional blocking issue:

- Separate immutable record; automatic/cache defaults true, 30 seconds,
  67108864 bytes and factor 4. README specifies strict `>` thresholds
  joined by AND. Worker enforcement belongs to Task19.
- Both integer scanners consume the full trimmed input; positive-range
  validators reject malformed/zero/negative inputs. The original numeric
  suffix lead is fixed (`hhConfig.sml:213–226`); executed configuration
  tests include `12MiB` rejection, malformed Booleans and range failures.
- Config/environment/runtime precedence, base override and tilde paths,
  no-HOLDIR fallback and immutable captures pass in the bounded control.
  Default base matches plan §7.2's installation `basedata` root.
- `state_dir` implementation, `hh_options`, prover/slice/ranking tables
  and schedule defaults remain unchanged. Capture opens no journal and
  references no worker/store initialization.
- Capturing both records in `holyHammer` follows plan §4. The unused
  learning component awaits Task23 consumption; independent validation
  does not require public invocations to ignore malformed learning keys.
  This is not a separate finding within Task16.
- Evaluation schedule capture remains separate via `hh_params`; existing
  explicit store/cache handles do not consult interactive settings.
  README states the independent evaluation access policy and automatic-off
  read-only/explicit-learn semantics. Later evaluation/service wiring is
  outside this review. No additional path abstraction is required.

Independent evidence is preserved in
`/tmp/holyhammer-review16-t9takqch/`. Its `selftest.sml` contains the
repository's unchanged configuration helpers, tests and parent/child flow,
without the unrelated broad tests. Plain Holmake uses the current source
directory through `INCLUDES`; no repository source was edited.

- `timeout 180 <repo>/bin/Holmake selftest.exe`: exit 0, `build.log`.
- Actual `timeout 120 ./selftest.exe` runs, each with isolated scratch:
  `clean-environment.log`: exit 0, 76 OK lines including completion markers;
  `inherited-state.log`: exit 1, both default assertions fail;
  `inherited-automatic.log`: exit 1, both default assertions fail.
  Runs used `env -i PATH=/usr/bin:/bin HOLDIR=<repo>`, adding respectively
  no override, `HOL4_HAMMER_DIR=<probe>/outer-state`, or
  `HOL4_HAMMER_LEARNING_AUTOMATIC=false`. Loader generation alone was not
  counted as execution.
- `git diff --check` and `tools/h4pedant/h4pedant src/holyhammer`: exit 0;
  logs `diff-check.log` and `h4pedant-final.log`.
- Repository harness has no temporary focused skips or early exits.
  No broad/full build or harness was run. All owned processes terminated.
  No agents, branches, commits, merges or PROGRESS edits were made.

Final reviewed SHA-256 hashes (not approved):

```text
fac1a34ce970e19d923e67178fa2b46ec8188af9c0a1b0be89b90918cde55301  src/holyhammer/hhConfig.sig
9b521a9e0b31797d818817e9042151f470af1a832cd8d19a9a31de8f00e4888f  src/holyhammer/hhConfig.sml
fc2e428f362c0f0244eaf1fc49af8cd5acc548230f3a2b33c94c6f9f818054c5  src/holyhammer/holyHammer.sml
a5eb3ab54c0e77698384ae3c2bef5b8373dccf6910c1b0a01b6ae1dee9546976  src/holyhammer/selftest.sml
58fc6c6e5ad1bc6b048349e33e61014c6b685d9d8fc46b9d4758d7f351d6ff00  src/holyhammer/README
```

After resolving finding 1 and obtaining source approval, the parent owns
the required broad/full HolyHammer validation on those approved hashes.
Unchanged approved source needs no extra evidence-only review.

## Independent fix rereview — 2026-09-08

Verdict: **SOURCE APPROVED**. Finding 1 is resolved; this supersedes the
earlier verdict. Reviewed after Sol's final response/source freeze, against
final FIXES_16/HANDOFF_16, TASK_16, applicable AGENTS, the relevant plan
sections, `/tmp/holyhammer-phase4-task16-fixes-dispatch.md`, and current diff.
All other previously accepted review dispositions stand; no regression or
new finding was identified.

The sole change since the prior five hashes is one shared
`default_child_env` prefix and its use by both default-test children.
It removes `HOL4_HAMMER_DIR` and all six learning environment variables.
Reversing exactly that change in memory reproduces the prior selftest
SHA-256; the other four files still match their prior hashes. This verifies
preservation of the explicit override child, default assertions, and complete
harness flow. Production `state_dir` still honors the directory override;
the unchanged Holmake recipe still supplies fresh state and scratch paths.

Independently inspected the actual probe source and runtime logs in
`/tmp/holyhammer-task16-fix.yC8MNygX`, and the owning terminal results in
`/tmp/task16-sol-fixes.log`:

- Probe lines 44–550 exactly match repository selftest lines 4138–4644.
  Holmake loader generation exited 0.
- Clean defaults, inherited state, and inherited state plus all six learning
  overrides each exited 0, with 76 OK results. Each log contains both default
  state/base assertions, the explicit override assertions, and all four
  configuration completion markers. Actual runs took about 12 seconds each,
  sequentially, with plain redirection and bounded timeouts.
- Repository loader refresh exited 0; its source loader points to the full
  unguarded repository selftest. Final h4pedant and diff checks exited 0;
  whitespace search returned the expected no-match 1. Rereview also reran
  h4pedant and `git diff --check` successfully.
- Owned terminal completions establish that those runs ended. Rereview
  started no tests or background processes and leaves none running.

The original `/tmp/holyhammer-review16-t9takqch` evidence is unchanged:
clean control passes; inherited-state and inherited-automatic runs retain
both default assertion failures and parent failure. No source, PROGRESS,
branch/worktree, commit, merge, or agent changes were made by this rereview.

Approved SHA-256 hashes, verified against `/tmp/task16-fixes-source.json`:

```text
fac1a34ce970e19d923e67178fa2b46ec8188af9c0a1b0be89b90918cde55301  src/holyhammer/hhConfig.sig
9b521a9e0b31797d818817e9042151f470af1a832cd8d19a9a31de8f00e4888f  src/holyhammer/hhConfig.sml
fc2e428f362c0f0244eaf1fc49af8cd5acc548230f3a2b33c94c6f9f818054c5  src/holyhammer/holyHammer.sml
c7e593f1eba8502900ccbc25cb66134893023f0244461daa39fec8bbad2c971a  src/holyhammer/selftest.sml
58fc6c6e5ad1bc6b048349e33e61014c6b685d9d8fc46b9d4758d7f351d6ff00  src/holyhammer/README
```

The parent now owns mandatory broad/full HolyHammer validation on these
unchanged approved sources. No later evidence-only review is needed.

## Parent full-build finding — 2026-09-08

The subsequent parent gate exited **1**, 14:15:22–14:31:52 UTC. Both
previous configuration children passed; the new no-HOLDIR child passed
its configuration assertions but failed the existing `SRCFILES corpus
parser` check. All five approved source hashes remained unchanged.

The no-HOLDIR child omitted its siblings' synthetic `HOLDIR` assignment.
`test_hhEval` builds the fixture under `HHCONFIG_TEST_ROOT/holdir`, while
`hhEval.stdlib_coverage` reads the process `HOLDIR` and therefore used the
real repository. The configuration-only `HHCONFIG_TEST_NO_HOLDIR` seam
can retain fallback coverage with the synthetic process `HOLDIR` restored.
Parent dispatched this concrete integration fix to Sol, followed by Astra
review and a fresh parent gate. Task16 remains incomplete.

Failed evidence is preserved in
`/tmp/task16-parent-attempt1-{broad.log,holyhammer-selftest.log,status.json}`.
The earlier source approval does not establish completion of this gate.

## Independent integration-fix review — 2026-09-08

Verdict: **SOURCE APPROVED**. The parent full-build finding is resolved.
Reviewed after Sol's final response and source freeze, against TASK_16,
applicable root/HolyHammer AGENTS, FIXES_16/HANDOFF_16, the integration-fix
dispatch, and the preserved parent failure. Earlier resolved dispositions
remain resolved; no concrete regression or additional finding was found.

The only change from `/tmp/task16-fixes-source.json` is the synthetic
`HOLDIR` assignment in `no_holdir_command` (`selftest.sml:4584`). Removing
exactly that line in memory reproduces the prior selftest hash; all four
other hashes are unchanged. Production configuration, the shared
seven-variable isolation, override/default assertions, and the complete
original harness flow are therefore preserved. `HHCONFIG_TEST_NO_HOLDIR=1`
still makes `hhConfig.holdir` return `NONE`, while hhEval reads the synthetic
process `HOLDIR` required by its SRCFILES fixture.

Independent bounded evidence: `/tmp/holyhammer-review16-integration-m9f9ww0v/`.
The probe's configuration section and SRCFILES fixture/assertions were
checked byte-for-byte against repository lines 4139–4644 and 6401–6426.
Plain `timeout 180 <repo>/bin/Holmake selftest.exe` exited 0 (`build.log`).
Actual `timeout 120 ./selftest.exe` execution exited 0 (`inherited-all.log`;
terminal session 4477 completed), with 85 OK results. Its `env -i` supplied
real repository HOLDIR, fresh scratch, an outer HOL4_HAMMER_DIR, and all six
learning overrides: false, an outer base path, 41, 99999, 9, false.
The explicit override child passed once, default/state/base assertions
passed twice, and each of the three existing SRCFILES coverage assertions
passed in all three children. Four completion markers confirm the three
children and parent completed. No tests overlapped; all owned processes
exited.

Also inspected Sol's actual clean/inherited-all logs (85 OK each) and
terminal completions in `/tmp/task16-sol-integration-fix.log`: probe build,
both executions, and repository loader refresh exited 0. The repository
loader still selects the full repository selftest source. Independent
h4pedant and `git diff --check` exited 0; source whitespace and final hashes
passed. The preserved parent attempt remains a pre-fix exit-1 result;
historical evidence was not overwritten. Review made no source, PROGRESS,
agent, branch/worktree, commit, or merge changes and ran no broad/full gate.

Approved SHA-256 hashes, unchanged throughout this review:

```text
fac1a34ce970e19d923e67178fa2b46ec8188af9c0a1b0be89b90918cde55301  src/holyhammer/hhConfig.sig
9b521a9e0b31797d818817e9042151f470af1a832cd8d19a9a31de8f00e4888f  src/holyhammer/hhConfig.sml
fc2e428f362c0f0244eaf1fc49af8cd5acc548230f3a2b33c94c6f9f818054c5  src/holyhammer/holyHammer.sml
86fc1a57bc767af86a87cc08565a16aa03a78b4f7e80df6d6995ea789ffa7632  src/holyhammer/selftest.sml
58fc6c6e5ad1bc6b048349e33e61014c6b685d9d8fc46b9d4758d7f351d6ff00  src/holyhammer/README
```

Parent now reruns the required broad/full gate on these unchanged approved
sources and commits both repositories if successful. No extra evidence-only
review is required after a passing gate.

## Parent landing validation — 2026-09-08

Main commit `e2db3d77f`. After final source approval, the parent reran
`bin/build -t --seq=tools/sequences/upto-parallel` on unchanged source:
exit **0**, 14:47:02–15:14:43 UTC, full HolyHammer **2,106 OK** lines,
all configuration children and final open-runtime-inventory check completed.
All five approved hashes matched after the build and `git diff --check`
passed. Logs/status: `/tmp/task16-parent-final-{broad.log,
holyhammer-selftest.log,status.json}`. The failed earlier gate remains under
`/tmp/task16-parent-attempt1-*`. This is parent validation after independent
source approval, not a claim that the reviewer ran the later broad gate.
