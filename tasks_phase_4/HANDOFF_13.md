# TASK_13 handoff

## Result and interfaces

Task13 is complete and landed in main commit `4050531a6`. Astra approved
all R1–R8 fixes, and the parent completed the mandatory broad build and full
HolyHammer harness on unchanged reviewed source. `FIXES_13.md` maps every
finding to its source and regression coverage.

`hhLearnData` now provides the dedicated retained-snapshot codec
`encode_retained_snapshot` / `decode_retained_snapshot` (codec version 1).
It is direct canonical JSON: compatibility buckets occur once, canonical
document definitions occur once globally, and bucket/proof/observation
membership uses document references. It introduces neither nested JSON strings
nor a generic serializer.

`hhLearnStore` exposes journal schema/version inspection, configurable
maintenance thresholds, pure `should_compact`, opaque preparation/pending
maintenance values, split prepare/publish/retry calls, and bounded `compact` /
`migrate` conveniences. `writer_ops` adds injected atomic rename and directory
sync operations; the default adapter uses `OS.FileSys.rename` and the existing
exception-safe `hhPosixFS.sync_path`.

## Format and publication decisions

The framing family remains `HOL4HHJ1` / `HJEND001`.

- Schema 1 is the authentic committed Task11/12 F/O/P/R replay-and-migrate
  input. Writers return `MigrationRequired 1`; explicit migration preserves the
  original bytes under `learning-recovery/` before replacement.
- Schema 2 is the only normal writable schema. A compacted/migrated journal has
  one private singleton `S` operation in its initial transaction, at the
  header's snapshot generation. Replay rejects S in schema 1, after another
  transaction, at another sequence, or mixed with any operation. These checks
  complete before any operation is applied, so corruption retains the exact
  prior committed prefix. Ordinary public operations remain F/O/P/R.
- Unknown versions return `UnsupportedSchema` and both writer and maintenance
  paths leave state bytes unchanged.

Preparation reads/replays and builds immutable canonical target bytes outside
locks. The pending value identifies source schema, store ID, epoch, sequence,
committed digest, and exact source-byte digest. Publication reuses the writer's
canonical root, process mutex, retained `state.lock` descriptor, and advisory
lock. It reopens/replays under lock. One validation/adoption point first binds
the service to the observed usable header, or rejects a change from its
adopted identity, and then separately requires the pending source identity to
equal that observed identity. Both exact target recognition and normal
replacement pass through this point. The complete source comparison follows;
advancement returns `SourceAdvanced`, and the bounded convenience path
reprepares outside the lock from the advanced history without losing an
already pending request to a later no-work or preparation-error result. A
clean current journal consisting of the exact published target prefix plus
other writers' complete frames is synchronized in place under the existing
locks and acknowledged without replacement. Equality uses this same prefix
path; there is no identity-bypassing exact-target success. Corrupt, incomplete,
newer, or identity-changed current state is not acknowledged. Migration shares
this pending-preserving convenience path.

Before replacement, incomplete tails use the existing synchronized recovery
contract. Migration also synchronously publishes a complete schema-1 recovery
artifact. In both cases the state root is synchronized after recovery
publication and before any state truncate/rename; failure there leaves the
original state unchanged and retains the pending request. State publication
writes and synchronizes a unique same-directory temporary, closes it,
atomically renames it over `state`, and retains the post-replacement state-root
sync. A failed/interrupted stage returns the same pending value.
Retry recognizes a target already renamed before an uncertain directory-sync
result, synchronizes the current state and directory, and acknowledges it
without another replacement. `state.lock` is never renamed or unlinked.

Compaction strictly requires both comparisons. Defaults are journal bytes
`> 64 * 1024 * 1024` and journal bytes `> 4 * actual schema-2 snapshot bytes`;
callers may supply both values. Actual replacement advances generation by one,
while retaining store identity, current epoch, all compatibility buckets,
incompatible historical evidence, independent source proofs, observations,
and witnesses. Ordered singleton R reset remains the durable reset mechanism:
it advances epoch/generation, clears only journal evidence, preserves generated
base paths, and makes every old-epoch writer fail before repair/write.

## Acceptance evidence

All Task13 source acceptance criteria pass in the focused HolyHammer fixture:

1. A bounded fork/exec append/compaction race forces `SourceAdvanced`, then
   reprepares and retains the exact old and newly acknowledged witnesses at
   generation 3. A fork/exec reset/old-writer race returns the exact epoch
   rejection with state bytes unchanged. An fd opened before rename reads the
   coherent old inode; fresh replay sees the later generation. The stable lock
   inode is unchanged through compaction and reset.
2. Injected temp-sync, rename, recovery-parent-sync, and post-rename
   directory-sync failures retain pending work. A real child append following
   uncertain replacement is preserved and the complete target prefix is
   synchronized without replacement. Changed compaction thresholds and
   migration no-work do not erase pending work in landed assertions.
   Independent Astra checks separately establish that failed re-preparation,
   including actual I/O failure and `Thread.interrupt`, returns the current
   typed error and retains a reusable pending token for both compact and
   migrate; these are not landed assertions. Actual child exits
   bypass graceful hooks immediately before/after temp fsync and immediately
   before/after rename; the fixture requires terminal codes 91, 92, 93, and 94
   respectively, coherent replay, exact retained history, and successful
   subsequent maintenance.
   Exact target recognition rejects an already adopted service's changed
   identity without writing. A fresh uncertain-sync retry and a fresh
   target-plus-two-later-frames recognition both adopt the observed identity;
   later changed headers are rejected, while the later frames and their
   current epoch, sequence, digest, byte count and snapshot generation remain
   exact.
3. Three compatibility buckets retain the same qualified fact at two
   incompatible theory revisions, both fact/document records, shared document
   references, two source proofs, and a historical proof's incomplete,
   complete-ineligible, and complete-eligible witnesses. The complete canonical
   history survives compaction and authentic schema-1 migration exactly. An
   incomplete `TX` tail is preserved before compaction. Generated base files
   survive local and raced resets. The authentic checksummed schema-1 fixture
   migrates to schema 2 at generation 5 with identity/epoch/history unchanged
   and exact legacy bytes preserved. Schema 3 remains byte-for-byte untouched.

Threshold regressions cover strict equality/failure and success for both the
64 MiB and factor-4 defaults, plus supplied thresholds. Snapshot round-trip,
two global document definitions, and a shared cross-bucket reference are
asserted. Snapshot decode uses the existing whole-retained metadata invariant,
sort/dedup helper, and exact-string map. No selector/ranking
constant, session queue/fence, kernel API, inference rule, or theorem
serialization changed.

## Commands and logs

From `src/holyhammer`, after inserting a temporary early successful exit
immediately after the store calls only:

```text
timeout 240 ../../bin/Holmake selftest.exe
```

Exit 0. The empty loader-refresh log is
`/tmp/holyhammer-phase4-task13-fix-build-final.log`; it is not independent
test evidence.

```text
timeout 180 ./selftest.exe
```

Exit 0 in under 20 seconds; all 85 reached checks report `OK`. This execution
loaded/typechecked the frozen implementation and test source, ran the new
R1–R6 regressions, and retained the actual interruption/secondary-unlock and
real subprocess cases. Log:
`/tmp/holyhammer-phase4-task13-fix-run-final.log`.

The temporary exit was removed, every original test call remains, and
`timeout 240 ../../bin/Holmake selftest.exe` refreshed the restored loader with
exit 0. Its empty log is
`/tmp/holyhammer-phase4-task13-fix-restored-build-final.log`.

The review reproduction was rebuilt with repository `bin/Holmake` and actually
run under `timeout 60`. Both commands exit 0. Its four deliberate defect
observations are now all false, while the actual-interrupt/secondary-unlock
control remains `OK`. Logs: `/tmp/task13-astra-review/fix-build.log` and
`/tmp/task13-astra-review/fix-review.log`.

For R7/R8, the landed focused harness again used a temporary successful exit
only after all store calls. The bounded Holmake loader refresh exited 0 with
empty log `/tmp/holyhammer-phase4-task13-identity-build-2.log`. The required
actual `timeout 180 ./selftest.exe` execution exited 0 in 20 seconds with all
88 reached checks `OK`; it typechecked and executed the current store/test
source, including all previous R1–R6, process, cancellation and failure cases.
Log: `/tmp/holyhammer-phase4-task13-identity-run-2.log`. The temporary exit was
then removed with every original call retained, and a final bounded Holmake
refresh exited 0 with empty log
`/tmp/holyhammer-phase4-task13-identity-restored-build.log`. That final empty
log is only loader regeneration, not an independent test result.

An earlier actual R7/R8 diagnostic at
`/tmp/holyhammer-phase4-task13-identity-run.log` exited 1 on two test-only
static type errors from applying a maintenance-outcome matcher to commit
outcomes. Separate exact matchers resolved the fixture issue; the 88-check run
above supersedes it.

Both supplied independent rereview fixtures were rebuilt with repository
`bin/Holmake` and actually run. The main fresh-state execution exits 0 and
records `EXACT_TARGET_BYPASSES_ADOPTED_IDENTITY=false` and
`RECOGNIZED_TARGET_DOES_NOT_ADOPT_IDENTITY=false` at
`/tmp/task13-rereview-astra/identity-fix-review-fresh.log`; build log:
`/tmp/task13-rereview-astra/identity-fix-build.log`. The supplement exits 0
with `UNCERTAIN_RETRY_ACKNOWLEDGES_WITHOUT_ADOPTING_IDENTITY=false` and all
other controls `OK` at
`/tmp/task13-rereview-astra/supplement/identity-fix-review.log`; build log:
`/tmp/task13-rereview-astra/supplement/identity-fix-build.log`. The first main
rerun reopened fixed-name state left by the original review and is not
evidence; after only those generated fixture directories were cleared, the
named fresh-state log passed.

From the repository root:

```text
tools/h4pedant/h4pedant src/holyhammer
git diff --check
```

Both exit 0 with empty logs at
`/tmp/holyhammer-phase4-task13-fix-h4pedant.log` and
`/tmp/holyhammer-phase4-task13-fix-diff-check.log`. A final process scan exits
0 and records zero matching `Holmake`, `selftest.exe`, `store-process.exe`, or
`bin/build` processes in
`/tmp/holyhammer-phase4-task13-fix-process-check.log`.

The final R7/R8 source also passes both commands with empty logs at
`/tmp/holyhammer-phase4-task13-identity-h4pedant.log` and
`/tmp/holyhammer-phase4-task13-identity-diff-check.log`.  Documentation has no
tabs or trailing whitespace; its empty check log is
`/tmp/holyhammer-phase4-task13-identity-doc-whitespace.log`.  The final process
scan exits 0 and records `matching_processes=0` at
`/tmp/holyhammer-phase4-task13-identity-process-check.log`.

The implementation agents did not launch the final broad build. The parent
completed that gate after Astra source approval; evidence follows below.

Tested scope: Linux 7.0.0-1011-aws, aarch64. `findmnt -T` confirms the
checkout is on ext4 (`/dev/root`, `rw`, `commit=30`); `/tmp` is also ext4.
Atomic rename, file fsync, and directory fsync were executed on that platform.
macOS and physical power-loss behavior remain unverified; no stronger platform
guarantee is claimed.

## Source freeze

The frozen source SHA-256 values are:

```text
9970a8812644adbb6969d75dd2cf37ac65c905600af00a1765f0939210140746  hhLearnData.sig
d73a80aa56e87b27f88ced374c9828bd2aa48ff9843318306cb14cb123c47d30  hhLearnData.sml
0205061484add79d2634bbe0e2dae989ccd7ebaf3e58476b0a9a048af5ca2be5  hhLearnStore.sig
04a36e699215f64dcffdc2ac6753412cd613c39cad573d8f6a1b786dd1da0501  hhLearnStore.sml
d529dc443634893f8d2670347ea88b089a7778834eb4635ccbe3dc8e1ed79110  hhPosixFS.sig
5329f9c8538b3713c64ef84d468b390725f729b55118078e8c47c87bf6aaa1b1  selftest.sml
652b1b1dc7f1fe013d19c7a5a97a97219a0ef5e6d253650e222628e9c31195be  store-process.sml
```

## Final parent validation and landing

Astra's final source rereview approved all R1–R8 with no remaining findings.
The parent subsequently ran
`bin/build -t --seq=tools/sequences/upto-parallel`, from
2026-09-08 07:31:27 to 07:39:52 UTC: terminal exit 0, `Hol built successfully`.
The full HolyHammer selftest completed (437 seconds); its saved complete log
ends with the open-runtime inventory test and contains 1,464 OK lines.
All seven source hashes still match the approved source manifest.

Parent evidence (distinct from Astra's earlier source review):

- `/tmp/task13-parent-final-status.json`
- `/tmp/task13-parent-final-broad.log`
- `/tmp/task13-parent-final-holyhammer-selftest.log`
- `/tmp/task13-identity-astra-final/reviewed-source.json`

Final `git diff --check` passed; Astra's pedant check passed on the same source.
Main commit: `4050531a6`. No Task13 work remains. macOS coverage remains the
explicit later Task30 platform gate; only Linux/ext4 execution is claimed here.
