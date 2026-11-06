# Exact-restored ordinary delta context

The failure followed a test that writes a Context slot and restores the exact
saved snapshot. `hhNBData.reserve_context` then reuses the cached ordinary
context because snapshot and bindings match. The former delta serial check
rejected that otherwise valid pure extension.

The fix uses exact snapshot identity for ordinary operations while checking
that no Context mutation occurs during each operation. Portable authority
issuance still requires the original non-restorable Context serial and the
namespace fences. Extending a stale persistence context does not refresh its
authority; an explicitly witnessed rebase retains its documented behavior.

All three checks used `/tmp/task17-authority-fix-kernel` mounted read-only in
`bwrap`, with task-owned writable `/tmp` staging. `identities.sha256` records
the test source and runtime identities. The NB and delta checks used
`bin/hol.state.min`; the codec fixture used its normal `bin/hol.state`.

- `nb-staged.log`: the earlier deferred-interrupt point, MaSh-to-NB switch and
  overlapped initialization all pass. The longer run later fails `legacy
  public selects equal-sequent alias` from this altered working directory, so
  this is focused evidence only, not a passing full NB suite.
- `delta.log`: full `hhLearnDeltaSelftest.run` passes, including the new
  cached ordinary-context exact-restore regression.
- `codec.log`: isolated fixture authority and grouped codec tests pass,
  including same-snapshot authority invalidation, stale extension, witnessed
  rebase, namespace rebind and observed namespace ABA.

The full NB suite must be rerun from its declared integration directory.
