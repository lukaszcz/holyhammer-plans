# TASK 11 Astra review fixes

All three findings in `REVIEW_11.md` were addressed in the parent-only
HolyHammer journal replay suite. Production code did not change. Astra rereview approved all three fixes.
Landed with main repository commit `0d937a6a7`.

## R11-1

- A complete empty transaction follows a committed F transaction. The test
  asserts `Clean`, advanced sequence/digest/byte offset, and byte-identical
  retained evidence.
- Correctly chained transactions repeat the identical F operation and the
  identical P/O operations. The test asserts `Clean`, final metadata,
  byte-identical canonical evidence, one observation, and two witnesses.
- The existing byte-identical old-frame retry remains rejected.

## R11-2

- The wrong payload-digest frame now recomputes both the fixed-prefix and
  commit digests, and must report `payload digest mismatch`.
- A separate otherwise valid frame changes only its commit digest and must
  report `commit digest mismatch`.
- A payload-digest-corrupt frame follows a committed nonempty F prefix, then
  has a later valid frame and partial frame appended. Replay must stop with
  the exact preceding evidence, sequence, digest, and committed byte offset.

## R11-3

- Replay through Reset itself must be `Clean`, increment the epoch, and have
  empty retained evidence.
- Replay through the following F must retain exactly the encoded
  `fact_fragment`; this excludes the old O row and hammer witness.

## Validation

- `../../bin/Holmake selftest.exe`: exit 0 (target creation/dependency check).
- `tools/h4pedant/h4pedant src/holyhammer`: exit 0.
- `git diff --check`: exit 0.
- Final broad validation is recorded in `HANDOFF_11.md` and preserved in
  `/tmp/task11-fixes-final-broad.log` and
  `/tmp/task11-fixes-final-holyhammer-selftest.log`.
