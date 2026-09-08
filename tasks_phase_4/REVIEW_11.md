# TASK_11 independent Astra review

Disposition: changes requested. The acceptance test gaps below must be
fixed before landing. No current implementation failure was established
by this source review; these findings concern explicitly required
regression coverage, not requests for additional defensive implementation.

## Findings

### R11-1 — P2: complete empty transactions and exact retries are untested

Locations: `src/holyhammer/selftest.sml:800` and
`src/holyhammer/selftest.sml:875`.

`every_frame_cut` returns immediately when the cut equals the complete
empty frame's size. Every replay of `empty_after_first_bytes` therefore
omits at least one byte. Nothing asserts that a complete empty transaction
is accepted, advances the committed sequence/digest/offset, and preserves
evidence. An implementation rejecting all complete empty transactions
would pass this test.

The retry fixture appends the old `first_bytes` unchanged and correctly
expects a chain error. The successful F/P/O example inserts different
bundles; it never appends a correctly chained repeat of the same F/O/P
operations. Inserting an observation that also has a source projection
does not exercise exact repeated fact/source and explicit-observation
merges. The handoff's claim of chained exact-retry coverage is therefore
stronger than the tests.

Required correction: replay a complete empty frame after nonempty retained
evidence, and append correctly chained identical F/O/P bundles. Assert
`Clean`, advancing commit metadata, and byte-identical retained evidence
with unchanged witness/observation cardinalities. Retain the old-frame
rejection test.

Basis: TASK_11 acceptance 1 explicitly requires round trips for permitted
empty transactions and exact retries; plan sections 5.3 and 12.1 require
exact observation union and duplicate-retry coverage.

### R11-2 — P2: payload and commit digest enforcement are not independent

Locations: `src/holyhammer/selftest.sml:873` and
`src/holyhammer/selftest.sml:938`.

`wrong_payload_digest` changes the protected payload digest and re-signs
the fixed prefix, but leaves the committed-frame digest unchanged. Both
digest validations now fail. The assertion checks only `Corrupt`, so
removing payload-digest validation would still pass via commit-digest
validation. Conversely, there is no fixture with an otherwise valid frame
and only its commit digest damaged. Removing commit-digest validation
would also leave these tests green. The correctly re-signed bad-count
fixture already demonstrates the needed isolation technique.

Required correction: re-sign the commit for the bad-payload-digest fixture
and assert its specific failure reason; add an otherwise valid frame with
only a changed commit digest and assert that distinct reason. Put a corrupt
frame after a nonempty committed prefix and include a later valid frame
and a partial append, checking that evidence, sequence, digest, and byte
offset remain exactly at the preceding commit. This can use a few small
fixtures, without exhaustive large-payload cuts.

Basis: TASK_11 acceptance 2, plan sections 9.1 and 9.3, and the requested
audit of independent digest checks, committed-prefix preservation, and
corruption followed by a partial append. Payload and committed-frame
digests are separate required checks in the chosen format.

### R11-3 — P2: reset tests never assert that retained evidence is cleared

Location: `src/holyhammer/selftest.sml:925`.

The reset assertion checks status, sequence, current epoch, and original
header metadata, but never checks `#evidence replayed_reset`. The other
complete reset fixture starts from empty evidence. A reset implementation
that increments the epoch while retaining all old facts, source proofs,
and observations would pass every reset assertion. In the nonempty fixture,
the old human/hammer observation would incorrectly survive unlearning.

Required correction: replay through the reset itself and assert empty
retained evidence; after the following F transaction, compare retained
evidence with exactly `fact_fragment`, ensuring the old explicit
observation and hammer witness are absent.

Basis: TASK_11's atomic reset scope, the settled singleton-reset contract,
and plan sections 2 and 5.3 defining reset as discarding user learning.

## Acceptance and implementation assessment

1. Escaped strings and multibyte UTF-8 payloads have successful round trips
   and representative payload/trailer cuts. Complete empty transactions
   and exact operation retries remain unverified (R11-1).
2. Header, small Reset, and empty-frame truncation loops cover every byte
   before completion. Large F/O/P payload cuts preserve prior evidence and
   commit metadata. Sequence/previous-digest fixtures are independently
   encoded, and the bad-count fixture reaches count validation. Protected
   length corruption is exercised with a partial append. Independent
   payload/commit integrity coverage remains incomplete (R11-2).
3. Older/newer schema outcomes and malformed magic are explicit. The
   actual file test removes write permission and compares contents after
   replay; injected replay reads once. Source inspection confirms the
   replay interface exposes only reading and performs no repair or write.

The implementation follows the settled architecture: numeric epoch,
snapshot-generation initial sequence, protected fixed prefixes before
variable-length slicing, canonical exact JSON via `decode_evidence`,
narrow F/O/P bundles, singleton reset, and no corruption resynchronization.
P recognizes exact direct observations and source-proof projections.
Pure operation application publishes only after the whole frame succeeds;
the failure fixture checks rollback. `merge_retained` reuses existing
record merges and retains distinct compatibility buckets. Reset clearing
is present in source but lacks the regression assertion in R11-3.

Signatures and build dependencies are supplied. Changes stay within the
codec/replay scope and make no durability claims; no Task12 writer/locking
or Task13 maintenance work is requested. No unrelated kernel, inference,
serialization, selector, or HolSmt changes were found. No additional
maintainability finding warrants implementation changes.

## Review evidence and limits

Read root and HolyHammer `AGENTS.md`, `TASK_11_journal_replay.md`, plan
sections 1–4, 5.2–5.3, 9.1–9.3, and 12.1, the TASK_05 contract, and
`HANDOFF_11.md`. No `FIXES_11.md` was present. Inspected all four tracked
file diffs and the full untracked `hhLearnStore.sig/.sml`, plus the reused
data validation/merge/codecs and file reader.

The preserved HolyHammer log and current `selftest.log` show all nine new
journal assertions passing. The handoff records successful affected
Holmake/selftest, upto-parallel build, and h4pedant runs. The preserved
upto-parallel file is a timing log, so the build exit status is handoff
evidence rather than independently reconstructed from that file.
Review-time `git diff --check` passed; the new/changed SML and signatures
contain no tabs or trailing whitespace. Existing Make recipe tabs are
unchanged.

No build or source-loader diagnostic was run during review. Implementation,
PROGRESS, branches, worktrees, and commits were left untouched. Only this
review artifact was written.

## Independent rereview after Sol fixes — 2026-09-08

Disposition: **APPROVED**. R11-1, R11-2, and R11-3 are resolved.
All TASK_11 acceptance criteria are met. No remaining concrete issue or
additional regression was found. This disposition supersedes the original
changes-requested disposition; the original findings remain above.

### R11-1 — resolved

`src/holyhammer/selftest.sml:801-807` constructs and replays a complete
empty transaction after the nonempty F commit. Assertions at lines
986-995 require `Clean`, sequence 9, the empty transaction's committed
digest, its complete byte offset, and exactly the canonical bytes of
`fact_fragment`. Rejecting or ignoring the complete empty frame now fails.

Lines 905-915 append correctly chained repetitions of the same `fact_op`
and the same `[provenance_op, insert_op]` used in the original F/P/O
transactions. Lines 996-1003 require `Clean`, sequence 11, the final retry
digest, byte-identical expected retained evidence, one explicit observation,
and two observation witnesses. Exact fact/source and P/O merges are now
exercised. The unchanged old-frame rejection remains at lines 916-917
and 1018-1019. Source inspection confirms successful frames also advance
the committed offset (`hhLearnStore.sml:404-405`).

### R11-2 — resolved

`src/holyhammer/selftest.sml:879-894` changes the payload digest and
recomputes both the fixed-prefix digest and committed-frame digest.
Lines 1010-1013 require the specific `payload digest mismatch` reason.
The otherwise valid fixture at lines 895-898 changes only the commit
digest; lines 1014-1017 require `commit digest mismatch`. These fixtures
independently exercise the two checks at `hhLearnStore.sml:397-400`;
neither assertion can pass through the other digest failure.

Lines 899-904 place the payload-corrupt second transaction after the
nonempty first commit, then append a complete Reset frame and a partial
frame. Lines 1024-1034 require the payload failure and preserve exactly
the first commit's sequence, digest, byte offset, and encoded nonempty
evidence. Replay cannot consume the later Reset or treat the trailing
partial append as grounds to skip the corruption. The independent
re-signed operation-count fixture and protected-length tests remain.

### R11-3 — resolved

`src/holyhammer/selftest.sml:970-982` now checks the replay ending at
Reset itself: `Clean`, sequence 10, epoch 4, and empty retained evidence.
After the following F transaction it requires `Clean`, sequence 11,
epoch 4, and exactly `[encode_evidence fact_fragment]`. Thus the earlier
explicit observation and hammer witness cannot survive Reset. Original
header generation and epoch assertions remain. These assertions cover
the actual clearing operation at `hhLearnStore.sml:291`.

### Acceptance, regression review, and validation evidence

Reread the original dispatch, root and HolyHammer `AGENTS.md`, this
original report, `FIXES_11.md`, `HANDOFF_11.md`, TASK_11, TASK_05, and the
applicable plan contracts. Inspected the full tracked diff and both
untracked `hhLearnStore` files, including reused evidence validation,
canonical decoding, exact merges, and file reading.

The resulting coverage satisfies acceptance 1 (escaped/multibyte byte
round trips, sizes, complete empty transactions, exact retries),
acceptance 2 (framing cuts, atomic committed-prefix retention, independent
chain/count/digest failures, no corruption resynchronization), and
acceptance 3 (explicit schema/header outcomes and read-only replay).
The signatures and build dependencies are present. The implementation
retains atomic application, source-projected provenance lookup, and
historical compatibility buckets. No additional implementation change
or later-task writing, locking, repair, or maintenance work is required.

Checked final results against the current sources without repeating a
build or source-loader test:

- `/tmp/task11-fixes-final-broad.log:1-3` identifies the standard kernel
  and `upto-parallel` sequence. Lines 364-370 record the HolyHammer
  `selftest.log` target passing and `Hol built successfully.` This file
  contains actual build output, not merely the older timing evidence.
- `/tmp/task11-fixes-final-holyhammer-selftest.log` is byte-identical to
  current `src/holyhammer/selftest.log`. All ten assertion labels in the
  current journal test occur once and report `OK`, including the new
  complete-empty/retry assertion. The reset and digest assertions were
  checked directly in source despite retaining their existing labels.
- Current `selftest.sml` was last modified at 03:07:47 UTC; its loader
  object and executable were generated at 03:07:59. The build began at
  03:08:36 and the final selftest log completed at 03:16:48. All six
  changed source/build files predate that run. The loader objects name
  the current checkout's sources. No stale-source discrepancy was found.
- Review-time `tools/h4pedant/h4pedant src/holyhammer` and
  `git diff --check` passed.

Only this appended review section was written. Implementation, tests,
PROGRESS, branches, worktrees, and commits were left untouched; no agents
or expensive validation runs were started.
