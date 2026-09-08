# TASK 11 handoff

Status: complete; independent Astra rereview approved all acceptance criteria.
Main repository commit: `0d937a6a7`. Findings R11-1–R11-3 are resolved in
`FIXES_11.md` and the final disposition in `REVIEW_11.md`.

## Interface and format

- `hhLearnStore.sig/.sml` provides a read-only framed journal codec,
  typed replay outcomes, the last committed byte offset, current epoch,
  committed sequence/digest, retained evidence, and one injectable
  `read_bytes` file operation.
- Header schema 1 uses fixed magic/schema/store-length/reset-epoch/
  snapshot-generation fields and checksums that fixed prefix before
  trusting the variable store identity. Unknown older or newer numeric
  schemas are `UnsupportedSchema`; malformed framing is
  `MalformedHeader`.
- Each transaction checksums its fixed sequence/previous-digest/epoch/
  operation-count/payload-length/payload-digest prefix before trusting a
  length. It then carries canonical payload bytes and a fixed explicit
  trailer repeating sequence/length plus the committed-frame SHA-1.
  There is no scan or resynchronization.
- Replay begins at `snapshot_generation`. Reset is a singleton transaction
  which increments the monotonic `IntInf` epoch by one and clears all user
  evidence atomically.
- Operations are abstract typed constructors. F is exactly one fact variant,
  its exact matching document, and an optional source proof. O is exactly one
  document/observation pair. P has the same narrow wire bundle, requires the
  exact observation to exist directly or as a retained source-proof
  projection, and unions witnesses without adding a statistical observation.
- Empty transactions are permitted by schema 1. Task 12 can omit them after
  exact deduplication. Repeated old frame bytes fail the sequence chain;
  correctly chained repeated operations use exact retained union semantics.
- `hhLearnData.merge_retained` is the narrow shared exact durable union.
  It merges equal compatibility buckets with the existing fact/source/
  observation merge functions and preserves incompatible historical buckets
  without activation filtering.

## Acceptance evidence

- Escaped and non-ASCII evidence crosses byte-counted F/O/P payloads.
- Tests cover every byte cut of the header, a nonempty Reset frame, and a
  following empty frame while retaining the previous committed prefix.
- Targeted full-evidence tests locate and cut inside the multi-byte UTF-8
  witness source in each escaped/non-ASCII JSON payload,
  exactly after its payload, and inside its commit trailer for both the F and
  combined O/P frames. They assert that evidence, sequence, digest, and repair
  offset remain at the prior commit. Other cases cover nonzero snapshot
  generation, current epoch after reset,
  empty transactions, chained exact retries, source-projected provenance,
  atomic rollback, bad sequence/previous digest/count/payload digest,
  too-small and oversized protected lengths followed by a partial append,
  duplicated old frames, recognizable 1/2/3-byte bad transaction magic,
  unknown older/newer schemas, malformed headers, and actual/injected
  read-only replay.
- Replayed retained evidence is compared byte-for-byte through
  `hhLearnData.encode_evidence` with an independently exact-merged expected
  retained set, in addition to witness/observation cardinality checks.
- The bad-count fixture re-signs both fixed prefix and committed-frame digest,
  and asserts the operation-count mismatch reason, so it reaches payload
  count validation independently.
- The complete-empty fixture asserts advanced sequence, digest, and byte
  offset while retaining byte-identical nonempty evidence. Correctly chained
  identical F/O/P retries assert the same canonical bytes, one observation,
  and two witnesses.
- Payload and commit digests are tested independently: the payload-digest
  fixture re-signs the prefix and commit and asserts its exact reason, while
  an otherwise valid frame changes only its commit digest. Corruption after a
  nonempty prefix, followed by a valid frame and partial append, retains the
  exact preceding evidence and commit metadata.
- Reset is checked both at its own commit (empty evidence) and after the next
  F commit (exactly `fact_fragment`, with no old O or hammer witness).

## Validation

- `../../bin/Holmake selftest.exe`: exit 0.
- Isolated HolyHammer `selftest.exe`: exit 0.
- Final `bin/build -t --seq=tools/sequences/upto-parallel`: exit 0,
  standard kernel, actual `src/holyhammer/selftest.log` passed, and
  `Hol built successfully.`
- `tools/h4pedant/h4pedant src/holyhammer`: exit 0.
- `git diff --check`: exit 0.

Preserved logs:

- `/tmp/task11-final-holyhammer-selftest.log`
- `/tmp/task11-final-upto-parallel.log`
- `/tmp/task11-fixes-final-broad.log`
- `/tmp/task11-fixes-final-holyhammer-selftest.log`

The latter is the build driver's generated standard-kernel timing log; the
terminal build result was exit 0 with `Hol built successfully.`

## Scope left to later tasks

Task 12 owns locking, append writes, synchronization, repair, and durable
acknowledgment. Task 13 owns compaction and explicit supported-schema
migration. Replay performs none of those mutations.
