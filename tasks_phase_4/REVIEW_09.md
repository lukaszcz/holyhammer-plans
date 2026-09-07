# TASK_09 review

## Final rereview

Verdict: **approved for landing; all TASK_09 acceptance criteria are met**.
No actionable finding remains from R1–R6 or P7, and no new actionable issue
was found in the final full diff. This approval concerns TASK_09 only;
landing and progress/completion bookkeeping are still the parent's next
steps, not actions performed by this review.

The rereview inspected all tracked changes and untracked production,
signature, helper, parent/child fixture files, plus final HANDOFF_09.md,
FIXES_09.md and the parent's correction/rereview notes. Applicable AGENTS
and plan/task contracts remain those listed in the initial review below.
No production files were changed and no additional builds or tests were
run: the completed evidence resolves the reviewed issues without redundant
validation.

### Finding dispositions

- **R1 — fixed.** `selftest.exe` now explicitly depends on
  `base-process.exe`, retaining `selftest.uo` first for `$<`. This covers
  both the documented targeted command and the parallel `all` dependency
  graph. `/tmp/task09-r1-target-build.log` records the helper-absent targeted
  rebuild; subsequent actual harnesses execute the process fixture.
- **R2 — fixed.** `generate` classifies every requested revision through
  `hhLearnData.theory_revision_in` before constructing shared runtime rows
  and the one dependency index. Failed/open requests retain individual
  reasons and statuses. The mixed-request test publishes the sealed child
  and reports the open ambient theory failed. The preceding
  `test_hhLearn_target_thmdata` supplies the fresh ambient definition and
  saved theorem, so the regression exercises the originally failing case.
- **R3 — fixed.** `install_prepared` treats only metadata ENOENT as absence
  and otherwise performs a real read. An unreadable existing artifact
  produces `Failed`; it is never renamed over. The harness verifies that
  reading actually fails, then checks both inode and restored-readable
  bytes are unchanged. This test passes in both preserved kernel runs.
- **R4 — fixed.** The artifact decoder enforces one fact/document/proof/
  witness and no observations per row, ties their identities and variants
  together, checks compatibility scope/extractor/mode/witness and source
  metadata, and confines resolved scopes and raw dependency owners to the
  declared revision closure. Existing abstract data checks are reused.
  Empty-theory artifacts remain valid. The tests recompute valid completion
  digests for changed mode, changed witness, missing-fact and mismatched
  valid-generic-record cases, so they exercise semantic validation rather
  than merely checksum rejection.
- **R5 — fixed.** `prepare_one` creates, writes, syncs and validates the
  artifact temporary before `with_advisory_lock`. Under the lock the writer
  rereads the manifest, checks the destination's exact bytes, installs only
  if absent, and merges/publishes the manifest. Unused artifact temporaries
  are cleaned up on normal and exceptional completion. PID-plus-counter
  names are synchronized locally, and the outstanding same-target
  temporary test establishes distinct names. The complete-lifecycle local
  mutex remains the appropriate simple design for this task.
- **R6 — fixed.** The parent/child closure supplies a definition, axiom,
  nonempty ordered dependency proof and binder-clash theorem. Supported
  `DB.bindl` aliases share real saved dependency IDs. Parity checks cover
  canonical features, alias sets, DB classes, definition flags, ordinals,
  original counts/intactness and raw/human ordering. The stale-first test
  uses tag-preserving `INST_TYPE`, verifies a distinct fresh later alias,
  compares the ordinary live resolver and checks unresolved child evidence
  without fallback. Both missing-artifact and missing-manifest cases must
  return `Generated`. Exposing the existing `mlThmData.thmid_of_depid` in
  its signature is a narrow reference-test API change; its implementation
  and production lookup behavior are unchanged.
- **P7 — fixed.** `with_advisory_lock` physically resolves the existing
  parent directory and appends the lock leaf, with no lexical fallback.
  Real fork/exec children use direct and symlink/`..` spellings of the same
  initially absent output root. The process test retains all entries and
  expected same-revision variants, then verifies repeat publication leaves
  all completed bytes unchanged. Lock errors propagate.

### Acceptance and validation

1. **Pass:** real small parent/child closure reproduces uncached canonical
   rows, original dependency metadata and deterministic alias resolution,
   including stale-first/no-fallback behavior and retained definitions and
   axioms.
2. **Pass:** complete manifest-bound resume, both missing-side regeneration
   cases, corrupt/truncated/semantically inconsistent artifacts, unreadable
   immutable files and mixed sealed/open/missing-theory failure are covered.
   Partial failure does not claim complete generation.
3. **Pass:** fresh concurrent processes preserve separate theory entries
   and immutable same-revision extraction variants through one stable lock,
   including alternate physical-path spellings. Standard-kernel runs require
   two environment variants; experimental-kernel runs correctly require one
   deduplicated variant because its opener does not query that namespace.

Inspected `/tmp/task09-fixes-final-build-std.log`: successful final required
broad build, with actual HolyHammer `selftest.log` passing in 247 seconds.
The preserved `/tmp/task09-fixes-final-selftest-std.log` and final focused
standard log contain all eight passing base-generation test assertions.
The experimental broad log ends successfully with its harness passing in
245 seconds; `/tmp/task09-fixes-selftest-exp.log` contains the same actual
base tests. As accurately stated in HANDOFF_09, that experimental run
predates only the final kernel-independent raw dependency-owner closure
check, which the final standard focused and broad runs cover.

The earlier dual-kernel snapshot results remain applicable: freshness
walkers, axiom-registry handling and Overlay sharing were unchanged during
these fixes. Final pedant and diff-check logs report success. No inference
or theorem-serialization rules, HolSmt code, selector constants, or later
task interfaces were changed. The checkout is reported restored to the
standard kernel. No additional build is required for this review.

## Initial review record (superseded by approval above)

Initial verdict: **changes required; TASK_09 acceptance was not complete**.

Reviewed the entire uncommitted production diff, both kernel implementations,
all new modules/signatures/helpers/fixtures, the affected harness changes,
root and HolyHammer AGENTS.md, TASK_03/05/08/09 contracts, relevant Phase 4
plan sections, the parent design notes, and HANDOFF_09.md. This was a static
review: no production edits, builds, branches, worktrees, or commits.

The supplied final standard and experimental broad-build logs end in
successful builds and passing HolyHammer harnesses; both supplied snapshot
logs end in OK. Those results are valid evidence for the tests present, but
do not cover the gaps below.

## Required corrections

### R1 — P1: Make the process helper a prerequisite of the harness

Location: `src/holyhammer/Holmakefile:62`, `:77`; invocation at
`src/holyhammer/selftest.sml:7124`.

`base-process.exe` is only a sibling target under `all`. Neither
`selftest.exe` nor `selftest.log` depends on it. On a clean checkout the
documented `../../bin/Holmake selftest.exe && ./selftest.exe` command builds
the harness without the executable that its unconditional process test
executes. A parallel `all` can also launch `selftest.log` before this sibling
finishes linking. Existing build output containing the helper masks this.

Add the helper as an explicit prerequisite of the harness executable (keep
`selftest.uo` first for `$<`). Verify the documented targeted build from a
state where the helper is absent, as well as the required full harness.

### R2 — P1: Isolate an unsealed requested theory before shared indexing

Location: `src/holyhammer/hhLearnBase.sml:382–385`, with the exception at
`:199` through `row_identity`.

`available` only checks that `Theory.parents_in` works. Thus a current open
theory with a fresh saved binding enters `capture_runtime`, `capture_rows`,
and `dependency_index`. The index immediately constructs a saved identity
for its first dependency number. `saved_fact_id_in` requires
`Theory.hash_in` for that owner and raises for an unsealed theory. This
happens outside `one`'s exception handler, so a request containing a valid
sealed theory plus this open theory throws globally, emits no per-theory
`Failed`, and never generates the valid theory. The inventory contract
explicitly represents `Open`, so this is a normal input state.

Classify requested revisions before building the shared sealed-row index;
record the open theory as `Failed` and continue with valid sealed requests.
Retain one dependency index for the usable captured view. Add a mixed
sealed/open test with at least one fresh saved binding in the open theory,
checking successful output for the sealed request and `complete = false`.

### R3 — P1: Do not equate an unreadable artifact with a missing artifact

Location: `src/holyhammer/hhLearnBase.sml:364–373`.

`access(path, [A_READ]) = false` means an existing unreadable artifact is
treated as absent. If its directory is writable, the subsequent rename
replaces that completed immutable file without ever checking its bytes.
For example, changing a generated file's mode to remove read permission
does not remove directory rename permission. This violates the immutable
installation contract even when the replacement happens to have equal
contents; it also allows replacing unverified different contents.

Use existence/read error handling that distinguishes only ENOENT from an
existing file, as `read_manifest` already does. Existing unreadable files
must produce a per-theory failure without replacement. Cover this with a
filesystem test that verifies the existing file is preserved (account for
privileged test execution explicitly if permissions cannot be exercised).

### R4 — P2: Validate the complete base-row shape and compatibility

Location: `src/holyhammer/hhLearnBase.sml:123–146`.

Artifact validation checks compatibility scope/extractor and the facts'
scope/extractor, but never ties compatibility mode or fresh-name witness
to the actual feature variants. It also only checks owners in `facts`,
not the documents/source proofs that the row contains. The generic
`hhLearnData.evidence_set` deliberately allows independent fact/document/
proof collections; it does not enforce the one-fact/one-document/one-proof
base shape created at lines 277–280 or their common extraction variant.
Consequently an otherwise canonical, correctly digested row can have a
changed compatibility mode/witness, omit its fact, or contain a foreign
document/proof and still pass `validate_artifact`. The completion trailer
then certifies a base schema the producer would never generate.

Enforce the base schema at this boundary using existing abstract accessors:
the expected row members and their owner/document/variant relationships,
matching compatibility mode and witness, and dependency revision scopes
contained in the declared closure. Preserve the valid empty-theory case.
Add recomputed-digest malformed-record tests, particularly changing only
compatibility mode/witness and removing the row's fact while retaining its
document/proof. These are required artifact-record validation, not generic
defensive checks.

### R5 — P2: Prepare and validate artifact temporary files before locking

Location: `src/holyhammer/hhLearnBase.sml:371–373`, called inside the lock at
`:393–397`; `src/holyhammer/hhPosixFS.sml:44`.

Only extraction and string encoding occur before the lock. The complete
artifact write, fsync, reread, JSON decode, revision/record validation, and
directory creation run inside `install_one` under the global local mutex
and shared manifest lock. Thus full artifact preparation serializes all
writers, including unrelated output roots in the same process. This does
not implement the requested prepare/validate-then-short-publication split,
and HANDOFF_09 currently incorrectly says temporary preparation is outside
the lock.

Prepare the same-directory validated temporary before acquiring the lock;
inside, reread the manifest and recheck the destination before installing
or discarding the temporary and merging/publishing. Clean up unused
temporaries on every exit. When moving preparation, fix temporary naming:
Poly's `Portable.unique_tmp_suffix()` is only the process ID, so the current
`target.tmp.PID` name would collide between same-process preparations for
the same target. Use genuinely distinct temporary names. Keep the simple
global mutex for the complete advisory-lock descriptor lifecycle; no
per-root lock service is required for this task.

### R6 — P2: Exercise the actual alias/dependency/classification contract

Location: `src/holyhammer/hhLearnBaseFixtureScript.sml:11`;
`src/holyhammer/selftest.sml:7031–7059`, `:7103–7107`.

The fixture saves exactly one `ASSUME` theorem. It has no nonempty proof
dependencies, no competing aliases, no definition, and no axiom. The parity
test therefore checks only empty dependency resolution and a singleton
alias. It does not compare classification, inventory ordinals, or stored
human dependency ordering, and it does not test first-alias rejection.
Indeed its assertion that every fact's first alias is its own name would
fail on a real group of aliases sharing one dependency number. The handoff
claim that the fixture supplies dependency aliases and classification
coverage is inaccurate.

Extend the small sealed fixture/closure to include nonempty ordered
dependencies, genuine shared-ID aliases, definitions, and axioms. Compare
all stored metadata with the ordinary uncached APIs and the captured DB
order; check the actual first representative for each alias group, not
each row's own name. Exercise a stale or unavailable first alias with a
later viable alias and verify no fallback. Also add the missing negative
resume cases: artifact removed while manifest remains, and manifest removed
while artifact remains, both returning `Generated`, not `Resumed`. Keep the
existing real fork/exec variant race and binder-clash feature parity test.

## Acceptance assessment

1. Small-closure canonical rows/dependency metadata/deterministic aliases:
   **not established**; current reference comparison is meaningful for
   features but vacuous for the key dependency and alias cases (R6).
2. Complete-only resume and honest partial failures: corrupt/truncated-byte
   rejection and the tested missing-theory case work; **not complete** due
   to unisolated open-theory failure and insufficient record validation
   (R2, R4), plus missing negative resume coverage (R6).
3. Real concurrent process entries/variants: the existing process fixture
   is meaningful and the stable advisory lock plus complete-lifecycle local
   mutex is appropriate. **Not fully accepted** until immutable-file
   handling and harness dependency/preparation issues are corrected
   (R1, R3, R5).

No issue was found in the narrow captured freshness factoring or the
explicit Context sharing at Overlay. Both kernels reuse their original
walkers, and theorem freshness includes the captured axiom registry.
Keep TASK_09 pending, fix every item above, update the handoff to match the
actual resulting code/tests, and obtain a follow-up review before landing.
