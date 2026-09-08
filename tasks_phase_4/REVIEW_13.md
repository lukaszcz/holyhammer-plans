# TASK_13 independent Astra review — 2026-09-08

Disposition: **NOT APPROVED. Six findings remain; source approval is withheld.**
The mandatory final broad build and completed full HolyHammer harness are
**pending by the parent's intended workflow**, not source defects and not
completed gates. Full task approval additionally requires their final passing
evidence after fixes.

Reviewed the complete seven-file diff against landed Task12 HEAD
`0682ef5a69988b459109ec2a5e619344b9b9df7a`, which remains current HEAD.
Read TASK_13, plan §§1–4, 5.3, 9.1–9.4 and 12.1, root/HolyHammer AGENTS,
HANDOFF_13, TASK_05, TASK_11, TASK_12, and landed Task12 APIs,
HANDOFF_12/FIXES_12/REVIEW_12, including its final approval. Read the parent
architecture decision at the top of
`/tmp/holyhammer-phase4-task13-parent-notes.md`. No FIXES_13 or prior
REVIEW_13 existed. Inspected the actual tests, process helper, build rules,
source loaders, restored full harness, and focused evidence.

Only this review and isolated reproduction files in `/tmp` were written.
No implementation edits, agents, branches, worktrees, commits, or PROGRESS
changes were made. Parent owns validation/fix dispatch and subsequent landing.

## R1 — P1: mixed snapshot operations bypass both singleton and placement rules

Locations: `src/holyhammer/hhLearnStore.sml:291–298`, `:427–441`, `:316`.

Trigger: a checksummed schema-2 transaction contains two S operations, or S
mixed with an ordinary non-reset operation. The `before` expression at line
296 belongs to the final `else` expression. The normal `null resets` branch
returns `operations` without checking `snapshots`. Replay then recognizes a
snapshot transaction only by the exact pattern `[Snapshot _]`. Mixed S
transactions consequently also evade the initial-transaction restriction and
use the ordinary next-sequence rule.

Independent reproduction starts with a valid initial snapshot retaining a
fact, then appends a correctly framed, digest-linked transaction containing
two empty snapshots. Replay returns **Clean, sequence 2, empty history**:
`LATE_MIXED_SNAPSHOTS_ACCEPTED_AND_ERASE_HISTORY=true`.

Impact: committed semantic corruption is accepted and retained history can be
discarded outside the ordered reset operation. The handoff's claim that mixed
S operations are rejected is false for the reviewed source.

Required resolution: execute singleton validation unconditionally before
returning parsed operations, and enforce placement for every occurrence of S.
Land checksummed regressions for mixed S/S and S/ordinary transactions,
including after prior evidence, alongside valid initial S and schema-1/late-S
rejection controls. Preserve the committed prefix on rejection.

Basis: the parent format decision, private initial singleton snapshot
contract, TASK_13 history-preservation scope, and unchanged transaction
corruption/integrity rules from TASK_11.

## R2 — P1: re-preparation can discard an uncertain replacement's pending work

Locations: `src/holyhammer/hhLearnStore.sml:1024–1025`, `:1050–1056`,
`:1125–1143` (especially `MaintenanceNotRequired => NONE`).

Trigger: compaction synchronizes and renames its target, but directory sync
fails. Before its next attempt, another process durably appends. The current
bytes no longer equal the original target, so publication returns
`SourceAdvanced`. `run_prepared` forgets the pending outcome and prepares
again. If the compacted journal is now below the threshold, it returns NONE;
a preparation error similarly returns `MaintenanceUnavailable` without the
previous pending value.

Independent reproduction uses 400 genuine empty frames, a supplied 50,000-byte
threshold, an injected post-rename directory-sync failure, and an actual
fork/exec of the landed `store-process.exe`. That child successfully commits
a new observation before the second lock attempt. `compact` then returns
**NONE**, with exactly one directory-sync call, which failed:
`FAILED_MAINTENANCE_RETURNS_NONE_WITHOUT_DIRSYNC=true`. The child append is
acknowledged; it fsyncs the state file, not the directory replacement.

Impact: callers lose both the failed maintenance request and its unresolved
synchronization obligation. No completed directory synchronization justifies
clearing this work. This reproduces the task's explicitly prohibited
uncertainty-after-replacement case; it is not a claim that the child evidence
was lost in this execution.

Required resolution: carry the outstanding pending result through
re-preparation. A changed threshold decision or preparation error cannot
silently clear it. Either retain a retryable pending failure or complete the
required synchronization under the stable writer locks before acknowledging
completion. Add the failed-directory-sync/intervening-append regression.
Apply the same pending-preservation rule to the shared migration convenience
path. No session worker or new fencing subsystem is needed.

Basis: TASK_13 acceptance 2, plan §§9.2–9.3, and the parent's explicit
requirement that failed maintenance retain pending work even after replacement.

## R3 — P2: snapshot decoding omits retained-history metadata consistency

Locations: `src/holyhammer/hhLearnData.sml:1877–1923` and
`src/holyhammer/hhLearnStore.sml:316`; compare existing
`hhLearnData.merge_retained` at line 1171.

Trigger: two individually valid, canonically ordered compatibility buckets
contain the same saved fact identity/revision with conflicting statement
metadata. Snapshot decoding validates each `evidence_set` separately and
checks bucket order, but never applies the existing cross-bucket fact metadata
invariant. Snapshot application installs the list directly.

Independent reproduction uses the same qualified saved name and revision,
with `([], T)` versus `([T], T)` statements in two extraction buckets. Ordinary
`merge_retained` rejects the combination, while a correctly checksummed initial
singleton S accepts it as Clean:
`CONFLICTING_SNAPSHOT_ACCEPTED=true`. This is independent of R1.

Impact: the new snapshot path admits retained state that the authentic F/O/P
replay path rejects. Later merging/activation can fail on an already accepted
journal. Canonical re-encoding does not establish semantic consistency.

Required resolution: reuse the existing whole-retained-history metadata
validation for snapshot input, preserving exact canonical identities. Add a
cross-bucket conflict regression and a valid distinct-revision control. This
restores an existing codec invariant; it does not request speculative file
checks or a new validation framework.

Basis: Task05 retained-history/codec invariants, TASK_13 canonical lossless
snapshot scope, and the instruction to preserve existing integrity rules.

## R4 — P2: new recovery-directory publication is not synced before replacement

Locations: `src/holyhammer/hhLearnStore.sml:972–982`, `:1059–1076`;
the reused `preserve_tail` at line 616 has the same directory-creation ordering.

Trigger: first migration or tail preservation creates `learning-recovery`.
The artifact file is synchronized and renamed, and the recovery directory is
synchronized. Its newly created entry in the state root is not synchronized
before `state` is replaced. The first root-directory sync occurs only after
that replacement.

A traced real migration confirms
`MIGRATION_REPLACES_BEFORE_NEW_RECOVERY_DIR_PARENT_SYNC=true`. The artifact
contents and inner filename are synced; the missing step is the parent entry
of the newly created recovery directory.

Impact: at the destructive replacement boundary, the preservation protocol
has not completed publication of the recovery path. A failure/interruption
before the final root sync leaves that publication unacknowledged. This is a
filesystem protocol-ordering finding, not a demonstrated ext4 loss on process
exit or a physical power-loss claim.

Required resolution: complete the necessary parent-directory synchronization
for recovery publication before replacing the original state. If this sync
fails, return pending maintenance with original state unchanged. Cover the
fresh-recovery-directory case and failure at that boundary using the existing
injected operations; retain the separate post-replacement directory sync.

Basis: TASK_13 migration/recovery scope, acceptance 2–3, and preservation of
incomplete tails/migration artifacts before mutation.

## R5 — P2: document-table construction and lookup introduce quadratic work

Locations: `src/holyhammer/hhLearnData.sml:1735–1743`, `:1834–1840`,
`:1931`.

Trigger: a normal retained bucket contains N distinct documents.
`snapshot_documents` inserts each already sorted document by merging a
singleton into the accumulated list, walking/copying prefixes of lengths
0 through N-1. Decode resolves each membership/proof/observation reference
with `List.find` over the entire global document list. Decode then re-encodes
for canonical validation and repeats the quadratic construction.

Impact: canonical preparation and replay perform avoidable quadratic work
on the journal sizes this maintenance feature exists to handle. Replay also
runs under writer locks for ordinary append after compaction. The landed
one-document fixture cannot expose this scaling behavior.

Required resolution: reuse the existing sort/dedup helpers for global
document construction and an existing exact-string map for reference lookup.
Keep the same canonical document order and exact full identity comparisons.
No benchmark infrastructure, alternative identity scheme, or unrelated
refactor is requested.

Basis: the parent's explicit document-table/repeated-linear-work review
instruction and Task13 canonical snapshot implementation quality.

The other parent observation is already resolved: `maintenance_pending`
retains target bytes and source digests, not an unused full `source_bytes`.

## R6 — P2: landed history fixtures do not establish the required revision/witness preservation

Locations: `src/holyhammer/selftest.sml:1706–1755`, `:2028–2118`;
new source-proof reference decoder at `hhLearnData.sml:1841–1857`.

Trigger/coverage gap: the "historical" descriptor reuses the current owner's
exact revision scope, fact identity and document. Only extractor/mode/witness
labels differ. There is one source-proof record with one complete, eligible,
empty-premise witness. Thus the snapshot source-proof decoder's additional
witness fold is never exercised. Existing Task05 multi-witness tests use the
old evidence codec, not the new document-reference snapshot decoder.

Impact: exact equality against this fixture demonstrates preservation of two
container buckets and a simple source proof, but does not establish retention
of actual incompatible fact/theory revisions or independent source-proof
witnesses. The handoff overstates this part of acceptance 3.

Required resolution: extend/reuse the existing historical revision and
source-proof fixtures so actual incompatible revisions, their fact records
and documents, and a proof with meaningfully distinct retained witnesses
survive both ordinary compaction and authentic v1 migration. Include the
incomplete/complete or distinct-eligibility metadata already represented by
the existing fixture helpers; compare full canonical retained evidence.
Exercise a nontrivial document table and shared references. Keep this within
the existing selftest harness and update HANDOFF_13 to the actual evidence.

Basis: TASK_13 acceptance 3, plan §5.3/P4-1/P4-4, and the user's explicit
requirement for real incompatible revisions and meaningful source-proof
document-reference coverage.

## Scope and acceptance assessment

| Contract | Reviewed result |
|---|---|
| Format/version policy | Explicit table in signature/handoff: v1 read/migrate; v2 read/write; other versions rejected. Framing family and integrity fields remain unchanged. S is abstract/private to maintenance, but replay placement/semantic validation fails R1/R3. |
| Authentic migration | Legacy header reconstructs the actual Task11/12 checksums; unchanged public F/O/P/R encoding is used. The fixture migrates identity/epoch/history and generation 4 to 5 and preserves exact original bytes. It is not an invented historical format. R4/R6 remain. |
| Legacy/unknown mutation | Legacy append returns `MigrationRequired 1` before repair/write. Unknown schema returns `UnsupportedSchema` and tested state bytes remain unchanged. |
| Reset | Existing ordered singleton R advances epoch/generation and clears journal evidence. Local and real old-process tests verify exact epoch rejection, unchanged state and preserved generated base files. Identity is preserved in source. Session fencing is correctly deferred. |
| Preparation and source validation | Full immutable target is built outside locks. Publication acquires retained local/POSIX locks, reopens state, and compares schema, identity, epoch, sequence, committed digest and complete source-byte digest. R2 affects outer retry outcome, not the locked head comparison. |
| Append/compaction race | Real fork/exec child prepares before the parent's acknowledged append, requires `SourceAdvanced`, then compacts current history to generation 3. Landed assertions cover expected witnesses; R6 limits historical fixture strength. |
| Stable locks/readers | No rename/unlink of `state.lock`; inode assertions pass through compaction/reset/migration. Existing descriptor/service remains retained. An fd opened before replacement sees exact old bytes; fresh replay sees the new inode/generation. |
| Publication and failures | Same-directory temporary, complete writes, file sync, close, atomic rename, directory sync in that order. Three injected failures and four actual abrupt exit codes cover the main boundaries. Exact-target retry resyncs file and directory. R2/R4 remain. |
| Interruption/resources | New temporary-file ownership masks acquisition/handler installation/close, restoring actual I/O. Work cleanup retains the primary exception; maintenance finish preserves an existing failure through unlock failure; cancellation stops retry and backoff catches interrupts. Independent actual-interrupt/secondary-unlock check passes. No blanket uninterruptible I/O was introduced. |
| Thresholds | Defaults are strict journal bytes >64 MiB AND >4 times the actual complete canonical snapshot encoding. Both limits are configurable. Landed pure tests cover equality and success boundaries; production preparation supplies actual encoded byte sizes. |
| Task boundaries | No ranking constants, session worker/fence, theorem creation from features, inference/serialization rules, HolSmt, or kernel APIs changed. Ordinary snapshot construction uses all replay evidence, not active-only model state. |

Acceptance 1 has passing focused Linux race/reader/reset evidence.
Acceptance 2 is incomplete due to R2/R4. Acceptance 3 is incomplete due to
R1/R3/R4/R6. R5 is a required scoped implementation-quality correction.

## Evidence, freshness, and remaining final validation

- `/tmp/holyhammer-phase4-task13-focused-run-final.log` contains all 79
  reached checks OK, including the new maintenance and actual process cases.
  HANDOFF_13 records exit 0 in 18 seconds. Its loader-refresh build log is
  empty and is not independently a typecheck/test result.
- The temporary early exit is removed. The complete source retains all later
  tests through `test_hhTheoryInventory_open_runtime`. The final diff changes
  the store call group only by adding the maintenance call; original full
  harness calls are retained. No full Task13 harness execution is claimed.
- Latest implementation source mtime: `hhLearnStore.sml`, 06:00:37 UTC.
  Focused execution finished at 06:02:09. The only later test-source change
  recorded by the handoff restores the harness (`selftest.sml`, 06:02:17).
  Its restored loader/executable were refreshed at 06:02:25; store/helper
  loaders at 06:01:45 and data loader at 05:55:53 postdate their sources.
  Inspected actual `.uo` dependencies and executable wrappers: they load
  current checkout source. `selftest.exe` explicitly depends on
  `store-process.exe`; the latter depends on the current store/data modules.
- Independent bounded reproduction is
  `/tmp/task13-astra-review/selftest.sml`, built with repository
  `bin/Holmake selftest.exe`, then `timeout 30 ./selftest.exe`; both exit 0.
  `/tmp/task13-astra-review/review.log` records the four explicit defect
  observations above and passing controls, including the real child append
  and actual maintenance cancellation through a secondary unlock error.
  Harness exit 0 records successful reproduction, not approval of the
  deliberately observed failing contracts. No `bin/hol` piping was used.
- Independently ran `git diff --check` and
  `tools/h4pedant/h4pedant src/holyhammer`; both exit 0 with empty output.
  No implementation/test subprocess remained after the isolated run.
- Complete reviewed implementation diff is preserved at
  `/tmp/task13-astra-review/implementation.diff`, SHA-256
  `c303beb688af2c5af299326ba24dea9e2330bb238a4a3c41eb0d7dab8f7e442f`.
- `/tmp/task13-parent-final-broad.log`,
  `/tmp/task13-parent-final-holyhammer-selftest.log`, and
  `/tmp/task13-parent-final-status.json` are absent at review time. The parent
  intentionally owns those expensive final checks after source review/fixes.
  No broad/full run was repeated. Task12's passing logs do not close Task13's
  final gate.
- Actual reviewed/tested platform is Linux 7.0.0-1011-aws, aarch64, **ext4**
  for checkout and `/tmp`, confirmed with `uname` and `findmnt`.
  HANDOFF_13's `ext2/ext3` stat label is less precise than this mount evidence.
  **macOS remains unverified. No physical power-loss claim is made.**

All valid findings must be resolved and rereviewed before commit. Final full
task approval additionally awaits the parent's passing final build evidence.

## Independent Astra rereview after all six Sol fixes — 2026-09-08

Disposition: **NOT APPROVED. The original R1–R6 defects are resolved, but
two concrete identity defects remain in maintenance target recognition
(R7 and R8 below). Source approval is withheld.** The parent's mandatory
final broad build and completed full HolyHammer harness remain a separate
**pending workflow gate**, not a source defect. The earlier findings and
evidence above are preserved.

Read REVIEW_13, FIXES_13, HANDOFF_13, TASK_13, TASK_05/11/12, the relevant
plan sections including §§1–4, root/HolyHammer AGENTS, and landed Task12
APIs, review, fixes and handoff. Read both
`/tmp/holyhammer-phase4-task13-review-dispatch.md` and
`/tmp/holyhammer-phase4-task13-parent-fix-decisions.md`, together with the
parent architecture notes. Reviewed the complete seven-file actual diff
against unchanged Task12 HEAD `0682ef5a69988b459109ec2a5e619344b9b9df7a`.
All seven source hashes match HANDOFF_13's final freeze.

Only this review and isolated `/tmp` reproduction files were written.
No implementation edits, agents, branches, worktrees, commits, or PROGRESS
changes were made. No broad build or full HolyHammer harness was repeated.

### R7 — P2: exact-target recognition bypasses adopted identity validation

Location: `src/holyhammer/hhLearnStore.sml:1033–1035`; the identity check
appears later at `:1045–1058`.

Trigger: a service has acknowledged store A. Its state is replaced with a
valid store B, and maintenance prepares B outside the lock. Another writer
publishes that exact prepared B snapshot before this service publishes.
`bytes = target_bytes` takes the early synchronization/acknowledgement arm,
bypassing the service's established A identity. The same journal with one
additional valid frame instead reaches the identity check and is rejected.

Independent bounded reproduction uses authentic headers and the public
prepare/publish APIs. A second service constructs B's exact canonical target;
the first service retains its adopted A identity. It reports:

```text
EXACT_TARGET_BYPASSES_ADOPTED_IDENTITY=true
control: target plus valid frame rejects changed identity ... OK
```

Impact: maintenance reports successful persistence for a journal that this
writer's existing identity contract requires it to reject. Synchronization
really occurs; the defect is the false identity acceptance, not an unsynced
acknowledgement or demonstrated evidence loss. This is the same changed-store
condition already covered by Task12, now bypassed by a Task13 success path.

Required resolution: route exact equality through the same current replay,
header and identity validation as target-prefix recognition before syncing
and acknowledging. The exact target is already a prefix of itself; no new
validation framework or defensive filesystem checks are needed. Retain the
pending token and return precise `StoreIdentityChanged` on mismatch. Land an
exact-target mismatch regression and retain the valid-target/later-frame
controls. HANDOFF_13 currently overstates that identity-changed current state
cannot be acknowledged.

Basis: the user's explicit requirement to validate replay and identity before
acknowledging current-state synchronization, parent fix decision 3, and
Task12's adopted-identity invariant retained by Task13's writer service.

### R8 — P2: successful target recognition fails to adopt the store identity

Locations: `src/holyhammer/hhLearnStore.sml:1033–1034`, `:1059–1065`;
identity adoption occurs only on the replacement path at `:1093–1096`.

Trigger: a fresh maintenance service opens an existing journal A, prepares
compaction, and publishes it. The injected directory sync fails after rename,
before the assignment to `adopted_store_id`. An explicit retry recognizes the
exact target, synchronizes file and directory successfully, and returns
`MaintenanceDurable`, but still leaves identity unadopted. If state is later
replaced by B, an ordinary commit through that same service accepts/adopts B
instead of rejecting the changed identity. Recognition after another writer's
publication, including the target-plus-later-frames arm, has the same missing
adoption.

The second isolated fixture exercises the actual failed-directory-sync/retry
path, with exactly two directory-sync calls and a successful retry, then
replaces A with a valid B header and calls ordinary commit:

```text
control: failed directory sync retries and really synchronizes ... OK
UNCERTAIN_RETRY_ACKNOWLEDGES_WITHOUT_ADOPTING_IDENTITY=true
```

Impact: a service that has acknowledged maintenance of A does not retain A as
its identity. Later writes can silently bind to a replacement store. The
replacement-success path already records this identity; recognition must
preserve that same service invariant. This is observable without transferring
a pending token between unrelated writer handles.

Required resolution: successful recognition must adopt the validated identity
when the service has none, consistently with replacement success. Cover a
fresh service's uncertain-publish retry and later exact identity rejection;
also cover successful prefix recognition with later frames. Preserve those
frames and return their current generation/epoch. Reuse the existing identity
field and small success path; no new state machine is warranted.

Basis: Task13's reuse of the stable Task12 writer/identity contract, the parent
identity requirements, and equivalent bookkeeping for every acknowledged
maintenance outcome.

### Resolution of R1–R6 and supplementary checks

- **R1 resolved.** At `hhLearnStore.sml:288–301`, count and singleton checks
  execute unconditionally before operations are returned. Every transaction
  containing S is therefore either exactly singleton S or rejected before
  application. `:426–445` requires schema 2, first transaction, header snapshot
  sequence, current epoch and initial chain. S remains private behind the
  abstract operation type. Mixed S/S, mixed S/R, late singleton, wrong-sequence
  and schema-1 controls are checksummed; late/mixed rejection retains exact
  prior evidence, sequence and digest. The rule also covers S with ordinary
  F/O/P operations. Sol's rebuilt original reproduction reports the original
  mixed-S history-erasure observation false.
- **R2's pending/error defects resolved.** `run_prepared` at `:1141–1165`
  carries its outstanding pending result across a later no-work decision.
  On a new preparation failure it keeps the pending token and replaces the
  old SourceAdvanced error with the current error, including Cancelled.
  The parent's observation about the first draft is resolved in current
  source. Independently exercised actual I/O failure and actual
  `Thread.interrupt` during re-preparation for **both compact and migrate**:
  all four return the current typed error, perform only one lock attempt
  before returning, and retain a token that successfully publishes after the
  failed-read fixture is removed. Cancellation is not retried or hidden.
  The 85-check landed log covers the real child append after failed directory
  sync, changed-threshold pending preservation, and migration advancement to
  no-work. The child frame is retained and the second directory sync succeeds.
  The new identity defects in recognition are separately R7/R8.
- **R3 resolved.** `hhLearnData.sml:1919–1920` rebuilds decoded buckets via
  existing `merge_retained`, whose `check_fact_metadata` covers all retained
  fact/document/proof/observation/premise/witness occurrences. The negative
  cross-bucket metadata fixture rejects conflicting statements for equal
  identity/revision. The substantive historical fixture is a valid
  distinct-revision control and round-trips exactly. The original independent
  conflicting-snapshot observation is now false.
- **R4 resolved.** Shared `preserve_tail` at `hhLearnStore.sml:620–642`
  syncs the state root after publishing the artifact and before the caller
  truncates or replaces state. `preserve_migration_source` at `:975–986`
  syncs artifact, recovery directory and state root before state replacement.
  The final replacement sync remains separate. The landed fresh-tail
  parent-sync failure leaves source bytes unchanged and pending work usable;
  the migration trace observes parent sync before replacement. Independently
  injected failure at migration's parent sync: no state rename occurred,
  original schema-1 bytes stayed exact, and its returned token retried
  successfully. The original bad-order reproduction now reports false.
- **R5 resolved.** `hhLearnData.sml:1735–1737` uses existing sort/dedup with
  `document_record_compare`, which compares full canonical document strings.
  `:1827–1837` builds one exact-string Redblackmap for all document references.
  This preserves the former canonical order/dedup identity and removes the
  repeated singleton insertion and reference List.find scans. No alternate
  hash identity or performance framework was introduced. The pending value
  still retains target bytes plus source digests, not unused source bytes.
- **R6 resolved.** The landed fixture changes the bool theory revision hash,
  reconstructs the corresponding saved fact identity, and asserts unequal
  revision scopes/identities for the same qualified name. It retains two fact
  records and two distinct document definitions across three memberships.
  Two source proofs survive, including three materially different historical
  witnesses: incomplete, complete-ineligible and complete-eligible. The new
  snapshot reference decoder's witness fold is exercised. The same complete
  operation history feeds ordinary compaction and genuine schema-1 framing;
  both compare exact canonical retained evidence, including shared references.
  Migration retains the original bytes and advances generation 4 to 5.

Current-prefix validation rejects incomplete/corrupt suffixes and unknown
schemas without acknowledging or changing their bytes. An independent valid
later-reset control returns the current epoch/sequence and leaves all later
bytes intact. Normal absent-journal compaction creates no state; below-default
threshold compaction and migration of v2 return NONE with bytes unchanged.
These checks pass. They do not cure the identity omissions above.

The stable local/POSIX lock protocol, exact source comparison, preparation
outside locks, coherent old reader, real append/compaction and reset/old-writer
races, strict AND threshold boundaries, and authentic schema table remain
consistent with the task. Temp write/sync/close precede atomic replacement;
resource acquisition/cleanup remain masked while actual I/O is interruptible.
Primary interruption survives secondary close/unlock failures, and cancellation
stops retry/backoff wrappers. Sol's original isolated maintenance
interrupt-plus-unlock control and all landed Task12 interruption/alias/inode/
epoch/identity regressions pass on the frozen source. No ranking, worker,
fencing, kernel, inference, or theorem-serialization scope change was found.

### Focused evidence, freshness, and pending final gate

- Inspected `/tmp/holyhammer-phase4-task13-fix-run-final.log`: all 85 reached
  checks report OK. HANDOFF/FIXES record exit 0. Also inspected
  `/tmp/task13-astra-review/fix-review.log`: all four original deliberate
  defect observations are now false and its maintenance interruption control
  is OK. These are focused evidence, not a completed full harness.
- Failed re-preparation is established by this rereview's new isolated checks;
  it does not appear as a landed assertion in the 85-check log. Keep that
  distinction precise in future handoff evidence. The source behavior passes
  for both conveniences, including the parent's actual-cancellation concern.
- New bounded harnesses are `/tmp/task13-rereview-astra/selftest.sml` and
  `/tmp/task13-rereview-astra/supplement/selftest.sml`. Each was built with
  repository `bin/Holmake selftest.exe`, then executed by
  `timeout 30 ./selftest.exe`; all four commands exit 0. Their `review.log`
  files preserve the explicit failing-identity observations and passing
  cancellation, preservation and no-work controls. Harness exit 0 means the
  reproductions completed, not approval of the observed identity failures.
  No bin/hol piping or full harness was used; no test child remains.
- Latest implementation mtime is `hhLearnStore.sml`, 06:36:26 UTC; the final
  focused log finished at 06:45:39. The later test-source edit at 06:45:48
  restores the full harness, whose loader/executable were refreshed at
  06:45:58. The full diff retains every original call and adds only the new
  maintenance call to the store group; no early successful exit remains.
- Inspected actual `.uo` paths, wrapper scripts and Holmake dependencies:
  they load this checkout's current source. Store/data/helper loaders postdate
  their respective sources. `selftest.exe` explicitly depends on
  `store-process.exe`, which depends on current store/data modules. Empty
  loader-refresh logs are not treated as execution/typechecking evidence.
- Independently ran `git diff --check` and
  `tools/h4pedant/h4pedant src/holyhammer`; both exit 0. The complete reviewed
  diff is `/tmp/task13-rereview-astra/implementation.diff`, SHA-256
  `c1fc9092a6931956ff13d9776dd4d5a1be69ce4a71bc3feb07aabb5be2281f6f`.
- `/tmp/task13-parent-final-broad.log`,
  `/tmp/task13-parent-final-holyhammer-selftest.log`, and
  `/tmp/task13-parent-final-status.json` are absent. The mandatory parent
  build/full harness gate remains pending. Earlier task logs do not close it.
- Actual platform is **Linux 7.0.0-1011-aws, aarch64, ext4** for checkout and
  `/tmp`; `findmnt` reports `/dev/root`, `rw`, `commit=30`. File/directory
  fsync and atomic rename were exercised there. **macOS remains unverified.
  No physical power-loss claim is made.**

Parent must validate R7/R8, have Sol fix them, and obtain source rereview
before the expensive final gate. Once source is approved, the parent runs
the mandatory broad build on that unchanged reviewed source and records
terminal status plus completed full HolyHammer evidence before completion
commits. Main and tracking landing remain separate and parent-owned; no
partial task completion is approved here.

## Independent Astra R7/R8 source rereview — 2026-09-08 07:30 UTC

Disposition: **SOURCE APPROVED. R1–R8 are resolved; no remaining concrete
source or focused-acceptance defect was found.** The mandatory parent broad
build and completed full HolyHammer validation are **PENDING**, not source
defects and not completed gates. This is source approval only: task landing
still requires the parent to run the mandatory validation on this unchanged
reviewed source, record terminal status and full logs separately, and obtain
passing results before main/tracking completion commits. Prior findings and
their historical evidence above are preserved.

Read the appended REVIEW_13, current FIXES_13/HANDOFF_13, original TASK_13,
TASK_05/11/12 contracts, relevant plan sections (including §§1–4, 5.3,
9.1–9.4, 12.1 and 12.3), root/HolyHammer AGENTS, Task12's service contract,
and the parent architecture and identity decisions, especially
`/tmp/holyhammer-phase4-task13-identity-fix-decisions.md`.

Verified all seven copies in `/tmp/task13-before-identity/` against its
SHA-256 manifest. Five current files are byte-identical to the approved
R1–R6 baseline. The only new changes are the shared maintenance identity
validation/adoption in `hhLearnStore.sml` and three identity regression
assertions with their fixtures/cleanup in `selftest.sml`. Inspected those
diffs and the actual resulting publication, ordinary commit, retry,
cancellation, recovery and no-work paths. No unchanged approved code was
re-proved and no expensive run was repeated.

### R7 — resolved

At `src/holyhammer/hhLearnStore.sml:1033–1074`, exact target equality has no
separate success arm. It passes through replay status and usable-header
validation, the adopted service identity check, the separate pending-source
identity check, and the clean target-prefix condition. Normal replacement
passes through the same validation/adoption point before its exact source
comparison and any recovery/publication I/O. A bound A service presented with
B's exact target or B's target plus a valid frame returns the original pending
value with `StoreIdentityChanged {expected = A, actual = B}`. An A journal
with B's pending source instead reports `{expected = B, actual = A}`.

Independent supplemental assertions count every injected write, file sync,
directory sync, truncate and rename call: both bound-service mismatch cases
make **zero** such calls and preserve exact state bytes. Their returned opaque
pending values still recognize the original B target when retried on B's
service. Source inspection confirms mismatch results retain the same value,
and secondary unlock failure cannot replace that primary error (`:1007–1012`).
The landed identity fixture at `selftest.sml:2209–2334,2674–2718` and supplied
fresh reproduction log agree with this behavior.

### R8 — resolved, including first-observation ordering

At `hhLearnStore.sml:1046–1067`, an unset service adopts the usable observed
header **before** checking pending-source compatibility. A set identity is
only compared, never reassigned. This point precedes both recognition and
replacement, including failures after rename. Pending input therefore cannot
choose the service identity or retarget an already observed service.

Independently exercised a fresh service observing A while its first pending
request belongs to B. It rejects that request without mutation or sync; after
replacement by B, both maintenance and ordinary commit reject B with
`{expected = A, actual = B}`. This establishes adoption even on the rejected
pending-source path, independently of any successful publication.

Fresh exact recognition and fresh recognition of a target plus an empty
frame and later reset both preserve exact bytes and return the current replay
epoch, sequence, digest and committed byte count (`:1027–1031,1068–1074`).
Both subsequently reject a changed identity through **maintenance and
ordinary commit**, with zero mutation/sync calls. The landed prefix fixture
additionally pins epoch 1, sequence 3 and snapshot generation 1. The supplied
uncertain-publication regression injects actual post-rename directory-sync
failure, retries the returned pending value, requires a successful second
directory sync, and then verifies ordinary commit's exact identity rejection.
Its final defect observation is false. Thus exact recognition, recognition
with later frames, and uncertain-sync retry all retain the observed identity.

### Retained correctness and focused evidence

R1–R6 remain resolved as approved in the preceding rereview. The changed
validation occurs under the same retained local/POSIX locks and existing
exception-safe ownership protocol; actual I/O remains interruptible. It does
not alter pending/error retention, the current-error replacement on failed
re-preparation, cancellation termination, or recovery synchronization order.
Recovery artifact and parent-directory publication still precede state
replacement; the final state-directory synchronization remains separate.
Normal absent-journal, below-threshold and current-schema migration no-work
paths remain unchanged and do not acknowledge a pending operation.

Inspected the actual supplied main/supplement reproduction sources and their
new fix logs. They establish current typed I/O and real `Thread.interrupt`
errors, one lock attempt before returning, and reusable pending tokens for
both compact and migrate; valid later-reset recognition, rejection of bad
suffixes/unknown schemas, migration parent-sync failure ordering, and normal
no-work controls also pass. These independent re-preparation checks remain
separate from the landed assertions. The old `review.log` files intentionally
record the historical identity failures and are not current fix evidence.

- `/tmp/holyhammer-phase4-task13-identity-run-2.log`: all **88** reached
  checks are OK; HANDOFF/FIXES record actual bounded execution exit 0 in
  20 seconds. This includes R1–R8 fixtures, real races/abrupt exits and actual
  interruption controls. It is focused execution, not the full harness.
- `/tmp/task13-rereview-astra/identity-fix-review-fresh.log`: both exact-target
  bypass and missing-adoption observations are false; remaining controls OK.
  The contaminated initial rerun is explicitly excluded by HANDOFF/FIXES.
- `/tmp/task13-rereview-astra/supplement/identity-fix-review.log`: uncertain
  retry's missing-adoption observation is false; all controls OK.
- This rereview's additional harness is
  `/tmp/task13-identity-astra-final/selftest.sml`. From that directory,
  `timeout 60 /home/lukasz/dev/HOL/worktrees/holyhammer/bin/Holmake selftest.exe`
  and `timeout 30 ./selftest.exe` both exited 0. `build-final.log` and
  `review-final.log` retain the terminal evidence; all **12** checks passed.
  The first isolated run failed to load the store because Holmake's dependency
  scan did not resolve a structure alias. An explicit module reference in
  this temporary harness fixed the dependency; only the final run is passing
  evidence. No repository implementation/test source was edited.
- Independently reran `git diff --check` and
  `tools/h4pedant/h4pedant src/holyhammer`: both exit 0. Final process scan
  found zero matching test/build processes. No broad/full build was launched.

### Source freshness and remaining gate

All seven current SHA-256 values exactly match HANDOFF_13's source freeze.
The two changed files are:

```text
04a36e699215f64dcffdc2ac6753412cd613c39cad573d8f6a1b786dd1da0501  hhLearnStore.sml
5329f9c8538b3713c64ef84d468b390725f729b55118078e8c47c87bf6aaa1b1  selftest.sml
```

The implementation mtime is 07:05:33 UTC; its loader and process executable
were refreshed at 07:10:21, before the focused log completed at 07:11:24.
The later test-source mtime, 07:11:51, is the documented full-harness
restoration; its loader/executable were refreshed at 07:12:00. Baseline diff
inspection confirms all original test calls remain and no early successful
exit remains. Actual loader paths reference this checkout's current sources.
The supplied identity reproduction logs at 07:13:47 and 07:14:08 and this
rereview's isolated execution postdate the implementation freeze. Empty
loader-refresh logs alone are not treated as typecheck or execution results.

`/tmp/task13-identity-astra-final/reviewed-source.json` records all seven
reviewed hashes, source mtimes and verified baseline hashes;
`identity.diff` preserves the complete delta from that baseline.

Only this appended review and isolated `/tmp` evidence were written. No
implementation edits, agents, branches/worktrees, commits, or PROGRESS
changes were made. No additional source/focused work is required by this
review. Parent owns the still-pending mandatory
`bin/build -t --seq=tools/sequences/upto-parallel` and completed full
HolyHammer validation, their terminal status/full logs, and subsequent
landing on unchanged approved source. Linux/aarch64 on **ext4** is the tested
scope; **macOS remains unverified. No physical power-loss claim is made.**

## Parent final validation and landing — 2026-09-08

After Astra's source approval above, the parent ran
`bin/build -t --seq=tools/sequences/upto-parallel` on the unchanged seven
approved files. It completed at 07:39:52 UTC with terminal exit 0 and
`Hol built successfully`. The full HolyHammer harness completed in 437 seconds;
its saved full log includes the final open-runtime inventory test and 1,464
OK lines. This is parent verification performed after the source review,
not a claim that Astra reviewed a later run.

Evidence: `/tmp/task13-parent-final-status.json`,
`/tmp/task13-parent-final-broad.log`, and
`/tmp/task13-parent-final-holyhammer-selftest.log`. All source hashes match
`/tmp/task13-identity-astra-final/reviewed-source.json`; final diff whitespace
check passed, and the source is unchanged since Astra's passing pedant check.
All Task13 criteria and R1–R8 are satisfied. Main commit `4050531a6` landed
before this tracking update. Linux/aarch64/ext4 is verified; macOS remains
unverified for the later Task30 gate.
