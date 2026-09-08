# TASK_13 review fixes

All eight findings in `REVIEW_13.md` are resolved and Astra-approved.
Main commit `4050531a6` lands the fixes after the parent broad build and full
HolyHammer harness passed on unchanged reviewed source. The focused checks
below record the implementation agents' work; final parent evidence is in
`HANDOFF_13.md` and the last section of `REVIEW_13.md`.

## R1 — snapshot grammar is enforced before application

`parse_payload` now completes the operation-count, reset-singleton, and
snapshot-singleton checks as unconditional sequential validations before it
returns any operations.  Replay can therefore classify every transaction
containing `S` before `apply`: only a schema-2 first transaction whose complete
operation list is the singleton snapshot is eligible, and its epoch, header
generation sequence, and previous digest must match.  A mixed or late snapshot
never reaches the state-replacing `Snapshot` arm.

The checksummed regressions cover valid initial `S`, an initial `S` with the
wrong header sequence, schema-1 `S`, late singleton `S`, mixed `S`/`S`, and
mixed `S`/`R`.  Every late/mixed rejection retains the exact prior evidence,
sequence, and committed digest.

## R2 — uncertain publication retains and completes pending work

Maintenance publication now recognizes only a clean, fully replay-valid
current schema-2 journal beginning with the exact immutable target bytes.  It
synchronizes that current file and the state directory under the existing
state and directory locks, preserves all later writers' complete frames, and
returns their current epoch, sequence, digest, and committed byte count.  The
path cannot acknowledge corrupt, incomplete, newer-schema, or identity-changed
state; those outcomes retain the original opaque pending value.

The bounded convenience loop carries the last `MaintenanceNotDurable` result
through re-preparation.  A later threshold no-work decision returns that
pending failure rather than `NONE`.  A later preparation failure becomes a
typed `MaintenanceNotDurable` with the same pending value and the current
preparation error, including `Cancelled`, rather than losing the request in
`MaintenanceUnavailable`.  Migration uses the same loop.

Regressions include the review's real child append after injected post-rename
directory-sync failure: the append is durable, the target remains an exact
prefix, the second file/directory sync completes the pending compaction, and no
replacement discards the child frame.  Separate controls replace the source
with another clean compacted journal that falls below the old threshold, and
with another completed migration; both conveniences return the retained
`SourceAdvanced` pending outcome instead of `NONE`.

## R3 — snapshots use the retained-history metadata invariant

After canonical bucket decoding and ordering checks, snapshot decode rebuilds
the result through the existing `merge_retained` operation.  This reuses its
whole-history `check_fact_metadata` invariant across every fact, document,
source proof, observation, premise, and witness occurrence; there is no second
weaker validator.

The negative regression encodes two individually valid compatibility buckets
whose equal saved identity/revision has conflicting statements and requires
decode rejection.  The strengthened history supplies the positive control:
the same qualified fact name at two genuinely different theory revisions is
accepted and round-trips exactly.

## R4 — recovery is reachable before state mutation

Both recovery protocols now synchronize the state root after synchronously
publishing the artifact in `learning-recovery` and before truncating or
renaming `state`.  Shared incomplete-tail preservation uses the writer's
injected `sync_directory` adapter for this parent sync.  Migration uses the
same adapter after its artifact-file sync, artifact rename, and recovery
directory sync.  The separate post-replacement state-root sync remains.

The fresh-recovery-directory failpoint injects failure at that parent sync and
requires the original incomplete state to remain byte-for-byte unchanged and
the returned pending value to retry successfully.  The migration trace also
requires the parent sync observation to precede the state replacement.

## R5 — canonical document handling is no longer quadratic

Snapshot encoding builds the global document table with the existing
`sort_unique document_record_compare` helper over the concatenated retained
documents.  It no longer inserts N singleton lists into a growing sorted list.
Snapshot decoding builds one existing `Redblackmap` keyed by the exact
`document_canonical` string and uses exact map lookup for all bucket,
source-proof, and observation references.  Canonical order, deduplication, and
full document identity are unchanged.  No benchmark or alternate identity
scheme was added.

## R6 — the retained-history fixture is substantive

The actual compaction and authentic schema-1 migration fixture now contains:

- the same qualified saved fact at current and incompatible synthetic theory
  revisions, with both fact records and their distinct document records;
- two global document definitions but three bucket memberships, exercising a
  shared exact document reference across compatibility buckets;
- two source proofs, including a historical source proof with incomplete,
  complete-but-ineligible, and complete-eligible witnesses sharing one source
  identity; and
- current, historical-revision, shared-document, and racing observations.

The snapshot codec, ordinary compaction, and authentic v1 migration compare
the complete canonical retained evidence exactly.  The migration reuses the
same operation list as compaction, advances generation 4 to 5, and additionally
requires its pre- and post-migration retained histories to equal the ordinary
fixture.  The original v1 bytes remain present in recovery.

## R7 — exact-target recognition enforces both identities

The separate `bytes = target_bytes` success arm is removed.  Exact equality is
handled by the existing clean target-prefix recognition path, after replay and
header validation.  One locked identity point first compares the observed
header with the writer service's adopted identity, adopting the observed
identity when the service is fresh, and then separately compares the pending
source identity with the observed identity.  Both mismatches return
`MaintenanceNotDurable` with the same pending value and the precise existing
`StoreIdentityChanged` error.  Normal replacement passes through the same
point before writing.

The landed exact-target regression first makes a service acknowledge store A,
then prepares and presents store B's authentic canonical target.  It requires
`StoreIdentityChanged {expected = A, actual = B}`, no acknowledgement, and
unchanged target bytes.  The same fixture also presents B's pending request to
the observed A source on the replacement path and requires the distinct
pending-source mismatch, again without a write.

## R8 — every successful recognition adopts the observed identity

The shared identity point adopts a fresh service's validated observed header
before replacement or target recognition.  A real injected post-rename
directory-sync failure therefore leaves the service bound to that store; an
exact-target retry synchronizes successfully, and a later valid replacement
header is rejected by ordinary commit as `StoreIdentityChanged`.

A separate fresh-service regression recognizes an authentic target plus two
later complete frames (an empty transaction and reset).  It requires exact
byte preservation, current epoch 1, sequence 3, current digest and committed
byte count, and snapshot generation 1.  A later changed header is rejected,
which establishes adoption on prefix recognition as well as preservation of
the later frames.

## Focused verification

With a temporary successful exit immediately after the store call group:

```text
timeout 240 ../../bin/Holmake selftest.exe
```

Exit 0; empty loader-refresh log:
`/tmp/holyhammer-phase4-task13-fix-build-final.log`.

```text
timeout 180 ./selftest.exe
```

Exit 0 in under 20 seconds.  All 85 reached checks report `OK`, including every
new R1–R6 regression and the pre-existing actual-interrupt,
secondary-unlock, and local-waiter cases.  Log:
`/tmp/holyhammer-phase4-task13-fix-run-final.log`.

The temporary exit was removed, every original call remains, and
`timeout 240 ../../bin/Holmake selftest.exe` refreshed the restored loader with
exit 0.  Its empty log is
`/tmp/holyhammer-phase4-task13-fix-restored-build-final.log`; it is not claimed
as an independent typecheck or test run.

The review reproduction was rebuilt and actually run:

```text
timeout 240 bin/Holmake selftest.exe
timeout 60 ./selftest.exe
```

Both exit 0.  More importantly, its four defect observations are now
`CONFLICTING_SNAPSHOT_ACCEPTED=false`,
`LATE_MIXED_SNAPSHOTS_ACCEPTED_AND_ERASE_HISTORY=false`,
`FAILED_MAINTENANCE_RETURNS_NONE_WITHOUT_DIRSYNC=false`, and
`MIGRATION_REPLACES_BEFORE_NEW_RECOVERY_DIR_PARENT_SYNC=false`; its
interruption/secondary-unlock control remains `OK`.  Logs:
`/tmp/task13-astra-review/fix-build.log` and
`/tmp/task13-astra-review/fix-review.log`.

From the repository root, `tools/h4pedant/h4pedant src/holyhammer` and
`git diff --check` both exit 0 with empty logs at
`/tmp/holyhammer-phase4-task13-fix-h4pedant.log` and
`/tmp/holyhammer-phase4-task13-fix-diff-check.log`.  The final process scan
exits 0 with zero matching `Holmake`, `selftest.exe`, `store-process.exe`, or
`bin/build` processes; log:
`/tmp/holyhammer-phase4-task13-fix-process-check.log`.

An earlier focused diagnostic (`fix-run-1.log`) exited 1 solely because the
new test fixture paired raw kernel IDs with `SuppliedPremises`.  Changing those
three fixture dependencies to the existing `KernelDependencies` representation
resolved the fixture error; the superseding final run above is green.

The parent subsequently obtained Astra source approval and completed the
mandatory broad build and full HolyHammer harness; see final disposition.

## R7/R8 focused verification

The landed focused harness used a temporary successful exit only after the
complete store call group.  `timeout 240 ../../bin/Holmake selftest.exe`
exited 0 with an empty loader-refresh log at
`/tmp/holyhammer-phase4-task13-identity-build-2.log`.  The required actual
`timeout 180 ./selftest.exe` execution then exited 0 in 20 seconds with all 88
reached checks `OK`, including the three new R7/R8 identity assertions and all
pre-existing store interruption, race, failure, pending-work and recovery
checks.  Its log is
`/tmp/holyhammer-phase4-task13-identity-run-2.log`.

The temporary exit was removed, every full-harness call remains, and a final
bounded Holmake refresh exited 0 with empty log
`/tmp/holyhammer-phase4-task13-identity-restored-build.log`.  This final empty
build log is source-loader regeneration, not an additional typecheck or test.
An earlier actual diagnostic at
`/tmp/holyhammer-phase4-task13-identity-run.log` exited 1 on two test-only
static type errors because one matcher was applied to both the distinct
maintenance and commit outcome types.  Separate exact constructor matchers
fixed the fixture; the 88-check run supersedes it.

Both independent rereview fixtures were rebuilt with repository `bin/Holmake`
and actually executed.  The main fresh-state run exits 0 and records
`EXACT_TARGET_BYPASSES_ADOPTED_IDENTITY=false` and
`RECOGNIZED_TARGET_DOES_NOT_ADOPT_IDENTITY=false` in
`/tmp/task13-rereview-astra/identity-fix-review-fresh.log`; its build log is
`identity-fix-build.log`.  The supplement exits 0 and records
`UNCERTAIN_RETRY_ACKNOWLEDGES_WITHOUT_ADOPTING_IDENTITY=false`, with all
prefix, migration recovery, and both migration re-preparation controls `OK`, in
`supplement/identity-fix-review.log`; its build log is
`supplement/identity-fix-build.log`.  The first main rerun was contaminated by
the fixture's fixed `/tmp` state directories and is not evidence; after only
those generated state directories were cleared, the named fresh log passed.

The landed 88-check harness does not assert failed re-preparation I/O or
`Thread.interrupt`.  Those remain separate independent Astra evidence: both
compact and migrate return the current typed error after one lock attempt and
retain a reusable pending token.  This distinction is unchanged from the
R1–R6 rereview.

`tools/h4pedant/h4pedant src/holyhammer` and `git diff --check` both exit 0
with empty logs at
`/tmp/holyhammer-phase4-task13-identity-h4pedant.log` and
`/tmp/holyhammer-phase4-task13-identity-diff-check.log`.
The documentation whitespace check also exits 0 with an empty log at
`/tmp/holyhammer-phase4-task13-identity-doc-whitespace.log`.  The final
process scan exits 0 and records `matching_processes=0` in
`/tmp/holyhammer-phase4-task13-identity-process-check.log`.

All executions are scoped to Linux 7.0.0-1011-aws, aarch64, with checkout and
`/tmp` on ext4 (`/dev/root`, `rw`, `commit=30`).  macOS remains unverified; no
physical power-loss guarantee is claimed.

## Final disposition

All R1–R8 are resolved; no fixes remain. Astra source approval preceded the
parent's successful mandatory broad/full-HolyHammer run (terminal exit 0).
Main commit: `4050531a6`. See HANDOFF_13's final parent validation evidence.
