# TASK_16 handoff — landed

## Result

Task16 is complete in main commit `e2db3d77f`. Astra approved the final
source after the configuration-isolation and corpus-fixture fixes. The parent
then passed the mandatory build and full HolyHammer harness on unchanged
approved source. The earlier failed build is preserved below.

`hhConfig.learning_snapshot : unit -> learning_options` captures `automatic`,
`state_dir`, `base_dir`, `commit_interval : Time.time`,
`compaction_journal_bytes : IntInf.int`,
`compaction_snapshot_factor : IntInf.int`, and `derived_cache`.
Six independently validated `learning.*` keys use the existing config/env/
runtime precedence. Defaults are automatic/cache on, 30 seconds, 67108864
bytes and factor 4, with strict AND compaction semantics for the later service.
The empty base override resolves to `$HOLDIR/src/holyhammer/basedata`, or
`state_dir/basedata` without HOLDIR. Existing state-directory overrides remain.

Snapshot capture starts no worker and opens no journal. `hh_options`, slices,
ranking constants and evaluation's schedule-only `hh_params` are unchanged.
The public hammer captures the separate learning record for later service
integration. README documents automatic-off read-only/explicit-learn behavior
and evaluation's independent supplied access policy. Enforcement is Task19;
public learner consumption is Task23.

## Historical full-build failure and fix

The parent-owned broad gate exposed one test-environment interaction after the
previous Astra approval.  Its 2026-09-08 14:15:22–14:31:52 UTC attempt exited
1 at `SRCFILES corpus parser` in the third, no-HOLDIR child.  The preserved
evidence is:

- `/tmp/task16-parent-attempt1-broad.log`
- `/tmp/task16-parent-attempt1-holyhammer-selftest.log`
- `/tmp/task16-parent-attempt1-status.json`

`test_hhEval` creates `sigobj/SRCFILES` below the synthetic
`HHCONFIG_TEST_ROOT/holdir`, while `hhEval.holdir` reads the process `HOLDIR`.
The third child omitted its siblings' synthetic `HOLDIR` assignment and
therefore inspected the real repository corpus.  The fix adds only
`HOLDIR=<synthetic holdir>` to `no_holdir_command`.  The unchanged
`HHCONFIG_TEST_NO_HOLDIR=1` seam still makes `hhConfig.holdir` return `NONE`,
so the learning-base fallback remains exercised.

The shared seven-variable clearing prefix, all three child modes, default and
override assertions, existing harness calls, production configuration, and
the hhEval corpus checks are unchanged.  No production file other than the
existing Task16 changes was altered.

## Focused validation after the failed broad attempt

Fresh probe: `/tmp/holyhammer-task16-integration.03iu3ZZe`.

- Probe lines 45–550 exactly match repository `selftest.sml` lines
  4139–4644: `config-section-diff.log` is empty, diff exit 0.
- Probe lines 557–582 exactly copy the repository's small SRCFILES fixture and
  three coverage assertions from lines 6401–6426:
  `corpus-section-diff.log` is empty, diff exit 0.
- `timeout 180 <repo>/bin/Holmake selftest.exe` exited 0 (`build.log`).
- A clean actual run with `env -i`, real repository `HOLDIR`, and fresh
  `HOL4_SCRATCH` exited 0 with 85 `OK` results (`clean.log`).
- A second actual run additionally inherited `HOL4_HAMMER_DIR` and all six
  `HOL4_HAMMER_LEARNING_*` overrides, with fresh scratch, and exited 0 with
  85 `OK` results (`inherited-all.log`).

Each actual run executed the explicit-override child and both default
children.  Each log contains one explicit learning-override assertion, both
default state/base assertions, and three successful copies of each hhEval
corpus assertion.  Thus the no-HOLDIR configuration fallback and the hhEval
synthetic corpus both pass under an ambient real `HOLDIR` and inherited
state/learning overrides.

The unguarded repository loader was refreshed, without executing the broad
harness:

```text
timeout 300 ../../bin/Holmake selftest.exe
```

It exited 0 (`restored-loader.log`).  Final checks produced:

- `tools/h4pedant/h4pedant src/holyhammer`: exit 0.
- `git diff --check`: exit 0.
- whitespace search over the five Task16 files: expected no-match exit 1.

All logs are under the fresh probe directory.  All owned processes ended.
The earlier parent broad attempt remains a failed pre-fix result; no later
broad/full harness was run in this correction phase.  The subsequent Astra approval and successful parent gate are recorded below.

## Frozen source hashes

```text
fac1a34ce970e19d923e67178fa2b46ec8188af9c0a1b0be89b90918cde55301  src/holyhammer/hhConfig.sig
9b521a9e0b31797d818817e9042151f470af1a832cd8d19a9a31de8f00e4888f  src/holyhammer/hhConfig.sml
fc2e428f362c0f0244eaf1fc49af8cd5acc548230f3a2b33c94c6f9f818054c5  src/holyhammer/holyHammer.sml
86fc1a57bc767af86a87cc08565a16aa03a78b4f7e80df6d6995ea789ffa7632  src/holyhammer/selftest.sml
58fc6c6e5ad1bc6b048349e33e61014c6b685d9d8fc46b9d4758d7f351d6ff00  src/holyhammer/README
```

## Parent landing validation — 2026-09-08

Main commit: `e2db3d77f`.
`bin/build -t --seq=tools/sequences/upto-parallel` exited **0**,
14:47:02–15:14:43 UTC. The actual full HolyHammer harness passed with
**2,106 OK** lines, all three configuration children completed, and the final
open-runtime-inventory assertion was reached. All five approved hashes still
matched afterward; `git diff --check` passed.

Evidence: `/tmp/task16-parent-final-broad.log`,
`/tmp/task16-parent-final-holyhammer-selftest.log`,
`/tmp/task16-parent-final-status.json`, and
`/tmp/task16-integration-source.json`. This later parent gate is separate from
Astra's source review. Task16 acceptance is satisfied; integrated platform and
performance gates retain their later task assignments.
