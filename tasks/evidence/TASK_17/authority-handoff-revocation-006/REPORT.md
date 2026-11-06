# Handoff failure revocation

The real observed-compiler fixture built with the matching previously built
`/tmp/task17-authority-fix-kernel/bin/hol.state0` (SHA-256
`e90491acccd3d7b750804068206c07b49863539d635084c3dcf4d2cf1b970f34`).
`Holmake --holstate=<runtime>/bin/hol.state0` built the fixture, and five
fresh processes ran `hol run --holstate=<runtime>/bin/hol.state0 selftest`
with `HH_BOUNDARY_MODE` set to success, failure, exception, interrupt and
reenter. All passed. Source and fixture inputs were hashed before and checked
after the run.

The exception and Interrupt callbacks capture and publish an actual
`hhGlobalObserver.token` for an observed theorem binding before raising. Both
cases propagate their exception, leave the observer unavailable and reject the
escaped token. The Interrupt is explicitly raised inside the callback; this
does not cover all asynchronous interleavings. Other modes retain successful
boundary execution, failed-command discard and reentrancy checks. This is a
real Poly/ML observer/compiler test, not a real `mlThmData` or public codec
integration test. Trusted serialized execution and no raw bypass are assumed.
