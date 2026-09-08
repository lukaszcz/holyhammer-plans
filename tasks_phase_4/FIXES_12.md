# TASK_12 review fixes

## R1 — resolved

`hhPosixFS.read_text`, `write_text`, and `sync_path` directly bracket their
streams/descriptors. Acquisition, cleanup-handler installation, and cleanup
are interrupt-masked; the actual I/O restores the caller's interrupt state.
Exceptional cleanup retains the original exception even if close also fails.
The writer applies the same ownership rule to its separately opened state
descriptor.

The Linux regression interrupts an actual blocked FIFO replay after observing
both state descriptors in `/proc/self/fd`, requires both descriptors to be
released, and then reuses the writer successfully. The entire `/proc`/FIFO
subtest is gated and explicitly reports a skip when unsupported. Portable
interrupt tests still run independently. No file-type defense was added.

## R2 — resolved

All catch layers use recursive `Exn.is_interrupt` classification where an
interrupt can arrive. Direct or wrapped interrupts return the original pending
request with `Cancelled`; acquisition, work, unlock cleanup, and retry backoff
cannot restart it. The evidence decoder likewise reraises direct or wrapped
interrupts instead of turning them into malformed evidence.

`finish` now preserves an existing `NotDurable` result if release reports a
secondary error. Thus an actual sync interrupt followed by an injected unlock
error returns `Cancelled` with exactly one sync/unlock attempt. If work was
successful, an unlock failure is still returned as `PersistenceIO`. Ordinary
transient persistence errors retain their bounded automatic retry behavior.

## Regression-control findings — resolved

- The local-wait test uses a bounded observed-contention barrier and no longer
  requires an unstable equality of cancellation-poll counters.
- Its holder and waiter are opened through canonical real/alias spellings and
  share the same process-local service. The actual interrupted waiter finishes
  before release, leaves the state absent at that point, never reaches another
  external-lock call, and cannot perform the requested reset later. After
  release, the holder alone writes the initial journal and epoch remains zero.
- The descriptor fixture gates the complete Linux-only subtest rather than
  returning a vacuous empty descriptor list. The now-redundant conditional in
  `state_fds` was removed, while portable interrupt regressions remain active.

## Supplementary assertions — added

- Same-process canonical aliases share writer root, service, local exclusion,
  and the injected writer operations.
- `state.lock` retains the same inode through initial commit, incomplete-tail
  preservation/repair, and reset.
- A stale writer epoch returns the exact `EpochChanged` fields without changing
  state bytes or calling injected `write_vec`.
- A changed adopted store identity returns the exact `StoreIdentityChanged`
  fields without changing state bytes or calling injected `write_vec`.

These are small additions to the existing store fixtures; no generic test
framework or production defensive checks were introduced.

## Validation status

The bounded focused run exited 0 with all 68 reached checks `OK`:

- `/tmp/holyhammer-phase4-task12-rereview-focused-build.log` — Holmake exit 0,
  empty loader-refresh output; not claimed as typechecking evidence.
- `/tmp/holyhammer-phase4-task12-rereview-focused-run.log` — actual executable
  run, exit 0, current source loaded/typechecked and assertions executed.
- `/tmp/holyhammer-phase4-task12-rereview-h4pedant.log` — exit 0.
- `/tmp/holyhammer-phase4-task12-rereview-diff-check.log` — exit 0.
- `/tmp/holyhammer-phase4-task12-rereview-process-check.log` — exit 0 and
  empty; no focused build/test child remains.

The temporary focused early exit is removed and every original full-harness
call is restored. The parent subsequently ran the mandatory broad build on frozen source,
without overlapping agents/builds: exit 0 and `Hol built successfully`, with
the full HolyHammer selftest passing (429s). Final evidence is
`/tmp/task12-parent-final-broad.log`,
`/tmp/task12-parent-final-holyhammer-selftest.log`, and
`/tmp/task12-parent-final-status.json` (2026-09-08 05:18:13–05:26:33 UTC).
Independent Astra rereview approved all findings and criteria.
Main repository commit: `0682ef5a6` (2026-09-08). Earlier overlapping broad runs
and the prematurely copied HolyHammer log are superseded.
