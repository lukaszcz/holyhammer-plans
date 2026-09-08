# TASK_12 handoff

## Source freeze

Task12 and every review fix are complete and approved. Main repository
commit: `0682ef5a6`. The work used the existing checkout without creating
branches, worktrees, or baseline merges.

Changed implementation/test files are:

- `src/holyhammer/Holmakefile`
- `src/holyhammer/hhLearnData.sml`
- `src/holyhammer/hhLearnStore.sig`
- `src/holyhammer/hhLearnStore.sml`
- `src/holyhammer/hhPosixFS.sml`
- `src/holyhammer/selftest.sml`
- `src/holyhammer/store-process.sml` (untracked source helper)

This handoff and `FIXES_12.md` were also updated. Sources are frozen for the
parent's mandatory broad build and subsequent independent Astra rereview.

## Implementation

`hhLearnStore` exposes an abstract writer and injectable writer operations.
One service is retained for each canonical state root. It owns a stable
`state.lock` descriptor, a local mutex, and the POSIX advisory lock adapter.
Each attempt reopens/replays the journal under both locks, adopts or checks the
store identity, checks the expected epoch, removes exact duplicate operations,
writes complete frames with partial-write handling, fsyncs, and only then
returns `Durable`.

Incomplete tails are copied to a unique synchronized recovery artifact before
truncation. Corrupt or newer-schema journals are rejected without mutation.
Transient persistence errors retain the exact pending request and use bounded
retry; actual interrupts return typed `Cancelled` and are never retried.

Filesystem stream/descriptor ownership in `hhPosixFS` now masks acquisition,
handler installation, and release while leaving input, output/flush, and fsync
interruptible. The evidence decoder recursively preserves interrupts via
`Exn.is_interrupt`.

## Rereview resolution

- R1 remains resolved. An actual interrupt during FIFO-backed replay releases
  both state descriptors and the writer is reusable. The Linux `/proc`/FIFO
  case is wholly gated and prints an explicit skip if `/proc/self/fd` is not
  available; portable sync and local-wait interrupt cases remain outside the
  gate.
- R2 is resolved, including its secondary unlock-error path. `finish` preserves
  a preexisting `NotDurable` result if unlock cleanup raises, so cancellation
  cannot become a retry. A cleanup error following successful work is still
  reported as `PersistenceIO` rather than durability. The regression delivers
  a real interrupt at sync, injects an unlock error, and requires one sync, one
  unlock, and `Cancelled`.
- The local-wait regression no longer compares a timing-sensitive poll count.
  A bounded observed-contention barrier is used. The interrupted waiter uses a
  canonical alias handle, completes before holder release, never reaches a
  second external-lock attempt, and performs no later reset write.
- The redundant `if not proc_fds then []` branch in `state_fds` is absent now
  that the complete descriptor subtest is gated.

The requested supplementary assertions are in the existing store fixture:

- same-process canonical aliases reuse the same writer service and injected
  operations;
- the retained `state.lock` inode is unchanged after initial commit and after
  incomplete-tail repair plus reset;
- a stale epoch returns exactly `EpochChanged {expected = 0, actual = 1}` with
  journal bytes and injected `write_vec` count unchanged;
- replacement of an adopted store ID returns exactly
  `StoreIdentityChanged {expected = "original", actual = "replacement"}` with
  journal bytes and injected `write_vec` count unchanged.

## Focused validation

A temporary early process exit was inserted immediately after the Task12
top-level store calls solely for the focused run. It was removed afterward;
all original top-level calls are restored. No broad or duplicate standalone
full harness was launched.

From `src/holyhammer`:

```text
timeout 240 ../../bin/Holmake selftest.exe \
  > /tmp/holyhammer-phase4-task12-rereview-focused-build.log 2>&1
```

Exit 0. The log is empty because Holmake only refreshed the source loader; this
is not claimed as typechecking or test evidence.

```text
timeout 180 ./selftest.exe \
  > /tmp/holyhammer-phase4-task12-rereview-focused-run.log 2>&1
```

Exit 0 after 10.5 seconds. The executable loaded/typechecked the current source
and all 68 reached checks reported `OK`. This includes every Task12 writer,
process, repair, rejection, descriptor, cleanup-error, and actual-interrupt
case, including the four new supplementary assertions.

From the repository root:

```text
tools/h4pedant/h4pedant src/holyhammer \
  > /tmp/holyhammer-phase4-task12-rereview-h4pedant.log 2>&1
git diff --check \
  > /tmp/holyhammer-phase4-task12-rereview-diff-check.log 2>&1
```

Both exited 0; both logs are empty.

A final process-table check found no `Holmake`, `selftest.exe`, or
`store-process.exe` process. Its empty output is preserved at
`/tmp/holyhammer-phase4-task12-rereview-process-check.log` (exit 0).

## Final parent validation

The frozen source passed `bin/build -t --seq=tools/sequences/upto-parallel`
on the standard kernel, exit 0. The full HolyHammer selftest passed (429s),
and the build ended `Hol built successfully.` No other build or implementation
agent ran concurrently. The parent recorded the terminal result before copying
the completed directory log.

- Full stdout/stderr: `/tmp/task12-parent-final-broad.log`.
- Completed HolyHammer log: `/tmp/task12-parent-final-holyhammer-selftest.log`.
- Exit/time record: `/tmp/task12-parent-final-status.json` (2026-09-08,
  05:18:13–05:26:33 UTC, exit 0).

Independent Astra rereview approved every finding and acceptance criterion.
Main repository commit: `0682ef5a6` (2026-09-08).
macOS remains unverified.

Earlier overlapping build evidence is superseded: the first broad log ended
with a sigobj link fatal at 04:41:41; the second had already ended at 04:35:28;
and the log copied at 04:37:02 preceded the actual selftest completion.
Those runs are not the final passing validation above.
