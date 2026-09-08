# TASK_15 handoff — landed

## Result

Task15 is complete in main commit `d54614864`. Independent Astra review
approved all eleven source files and resolved every R15-1–R15-8 finding.
The parent subsequently ran the required build and full HolyHammer harness
on the unchanged approved source; both passed. No branch or worktree was
created. The implementation/fix evidence below records the earlier stages.

The architecture remains canonical-data first. Per-source integer artifacts
are key/framing/integrity checked and their complete identity metadata is
compared with that source's canonical projection without hashing feature
strings. Canonical `merge_evidence` alone establishes the final ordered alias
union, delta precedence, candidates, observations, and retained history.
Integer document rows remain the meaningful cached input to model
materialization.

Delta conversion now consumes the canonical per-record active projection, so
active records survive broader/mixed compatibility buckets and outside-C
owners remain supported. Semantic metadata rejection is attributed to the
source and rebuilt from canonical data. Installation reads remain read-only;
read-only handles reuse valid user source caches and convert in memory only on
miss/rejection. One shared counted probe carries actual read bytes/reasons
through installation-to-user fallback and ordinary failure, while preserving
interrupt propagation. Valid normal hits do not rehash canonical features.

`hhPosixFS.atomic_publish` cleans a validated temporary if either rename or
directory sync fails, preserving the original exception/interrupt. The former
cache-only cleanup wrapper is gone. Miss and hit construction now receive the
same exact key-derived `model_metadata`, while different assembled keys expose
different model sources.

## Coverage added

The Task15 section now has 27 assertions (plus the pre-existing grammar
assertion in the bounded run). New active fixtures cover:

- distinct complete premise sets over one document counting twice, while an
  equal source/direct retry counts once;
- exact N, df, T, S, references, real IDF, nonempty score parts/ranking,
  restricted nonempty V, one prior, human order, and assembled reload;
- ordered base/delta aliases, canonical precedence, mixed active/inactive
  records in a nonapplicable envelope, and an active outside-C owner;
- complete missing C membership before pure-logic projection, active-state
  corruption, invalid sparse counts, exact-reference rejection, and nonzero
  retraction/reinsertion;
- integrity-valid candidate and observation metadata corruption with
  attributed rebuild, subsequent reuse, exact failure bytes/reasons, and
  read-only user-cache hits without writes;
- direct shared-adapter rename failure cleanup and validation-interrupt cleanup;
- actual nonempty committed-store assembly/reload, a valid committed prefix
  with incomplete transaction tail, reset epoch, generation advance, and key
  invalidation.
- exact `prior`/`positive`/`absent`/`negative`/`total` comparisons for a/b/pure
  across canonical, composed, assembled-reloaded, and reinstated models;
- exact accumulated conversions, hits, reads, completed writes, ordered
  path-labelled reasons, and original `EISDIR` causes for later source and
  delta failures.

All previous Task15 assertions remain.

## Pre-rereview focused validation

The pre-rereview bounded source temporarily exited after the two Task15
functions.
From `src/holyhammer`:

```text
timeout 300 ../../bin/Holmake selftest.exe \
  > /tmp/holyhammer-task15-fixes-focused-build2.log 2>&1

env HOL4_HAMMER_DIR=/tmp/holyhammer-task15-fixes-final2-state \
  HOL4_SCRATCH=/tmp/holyhammer-task15-fixes-final2-scratch \
  timeout 240 ./selftest.exe \
  > /tmp/holyhammer-task15-fixes-focused-run2.log 2>&1
```

The loader exited **0**. The executable returned terminal **0**; its log has
25 `OK` lines and ends `TASK15_RUN_RC=0`.

The temporary exit was removed, every original harness source/call was
restored, and the full-harness loader was refreshed without running it:

```text
timeout 300 ../../bin/Holmake selftest.exe \
  > /tmp/holyhammer-task15-fixes-restored-build2.log 2>&1
```

Terminal result: **0**.

Final checks:

```text
tools/h4pedant/h4pedant src/holyhammer
git diff --check
```

Both exited **0**, with empty logs at
`/tmp/holyhammer-task15-fixes-h4pedant.log` and
`/tmp/holyhammer-task15-fixes-diff-check.log`.

## Frozen compiled/test source

```text
c2e8a581302b5dce9c46f61c05dbadbb331d5221fa069214127eb9ed9c40ee6d  src/holyhammer/Holmakefile
0aa0a69b7b1b49191b5ff35227128303b27e10ad9433ebb09f01d4d51d50011a  src/holyhammer/hhLearn.sig
88511591e907c1bd201e5f962f28545ef9c4bb414efa5b3117ab6fe5259a1b3a  src/holyhammer/hhLearn.sml
832409d272a3330519a9d3591253fd1539c261766429c305616d36b5b6d583be  src/holyhammer/hhLearnBase.sig
733c52269866824116acb7f96558fa9eed6507678db81b20a2e1a9c944dd8836  src/holyhammer/hhLearnBase.sml
4455418efec90666220b172ff887b0bc90992a504a5a454087936f3c43341b86  src/holyhammer/hhLearnCache.sig
6846b7fa89300e285ab19bad6af4a1374e27f1910f4a0a92389592afe54a00d3  src/holyhammer/hhLearnCache.sml
a5d4397517492afc9792a76ab4e04b0cc2a3acf43c5790942b81d5e66ebdb204  src/holyhammer/hhLearnAssemble.sig
fdedaf0ecd7541baa853bc1efcc279bbab5820f6e986ffbc1c909164796be9f2  src/holyhammer/hhLearnAssemble.sml
fe38e4265538b13c586ae3fc323651fbf0c09b23b8d228289964bea2632682b9  src/holyhammer/hhPosixFS.sml
731f32804bdc62c0585edc184d0f3ff575ebe89d1caa5087ae4ca74c4e89ac78  src/holyhammer/selftest.sml
```

These sources include the final R15-7/R15-8 fixes and are ready for Astra's
independent rereview. The parent then owns the mandatory broad/full validation
and eventual commits.

## Final rereview-fix evidence

`build_from_sources` now accumulates immutable metrics after each successful
source operation and `read_delta`, prefixing only completed work onto a later
`CacheFailure`. `assemble_loaded` prefixes its already-observed assembled
rejection on later failures. There are no signature, cache-abstraction, or
model changes; ordinary causes are retained and actual interrupts propagate.
Success diagnostics keep their existing assembled/source split.

With a temporary exit after both Task15 functions, the loader and actual
executable commands recorded in `FIXES_15.md` exited **0**. The fresh-state
runtime log `/tmp/holyhammer-task15-finalfix2.fOyH55/run.log` contains all
**28 OK** lines and `TASK15_RUN2_RC=0`. The exit was removed and
`/tmp/holyhammer-task15-finalfix-restored-build2.log` records restored-loader
exit **0**. Final pedant and diff checks pass. All processes reached terminal
status; no broad/full standalone validation was run.

## Parent landing validation — 2026-09-08

Main commit: `d54614864`.

`bin/build -t --seq=tools/sequences/upto-parallel` exited **0**, from
13:03:11 to 13:25:08 UTC. The actual full HolyHammer harness passed with
**1,596 OK** lines and reached its final open-runtime-inventory assertion.
All eleven approved SHA-256s still matched after the build; `git diff
--check` passed. This later parent validation is separate from Astra's
source approval and does not imply the reviewer ran the later build.

Evidence:

- `/tmp/task15-parent-final-status.json`
- `/tmp/task15-parent-final-broad.log`
- `/tmp/task15-parent-final-holyhammer-selftest.log`
- `/tmp/holyhammer-task15-finalfix2-sourcehashes.sha256`
- `/tmp/holyhammer-final-review15-xrbgcecb/`

Task15 acceptance is satisfied. Integrated platform, performance, and
held-out gates remain assigned to their later tasks; this entry claims no
macOS execution or measured readiness result.
