# Observed command boundary handoff

The retained fixture built with the previously matched kernel runtime's
`Holmake --holstate=bin/hol.state0` and ran five fresh processes with
`HH_BOUNDARY_MODE` set to `success`, `failure`, `exception`, `interrupt`
and `reenter`, respectively, using `hol run --holstate=bin/hol.state0
selftest`. The temporary runtime's state0 SHA-256 was
`e90491acccd3d7b750804068206c07b49863539d635084c3dcf4d2cf1b970f34`.
Inputs and staged authority sources were hashed before and checked after.

These tests use the real observed compiler via `hhGlobalObserver.run`, not a
namespace or observer stub. They pass when queueing from an actual compiled ML
command, executing exactly once after successful command commit, discarding
a failed command's callback, propagating callback failure or Interrupt while
clearing handoff ownership, and rejecting nested observed commands. The
Interrupt case raises the Interrupt exception from the callback; it does not
prove all asynchronous interleavings. The queue has one slot and accepts
trusted serialized callbacks only. The actual `hhAuthority` alias and real
`mlThmData`/delta codec integration are not exercised by this fixture; those
need the combined integration test. A queued callback must construct its
persistence context and capture its witness only after the boundary, and must
not mutate HOL context or namespace. Raw compiler, namespace and loader
bypasses remain unsupported.
