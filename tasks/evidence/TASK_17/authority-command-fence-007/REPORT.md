# Observed command namespace fence

The retained fixture used the matching previously built kernel runtime
`/tmp/task17-authority-fix-kernel/bin/hol.state0` (SHA-256
`e90491acccd3d7b750804068206c07b49863539d635084c3dcf4d2cf1b970f34`).
`Holmake --holstate=<runtime>/bin/hol.state0` built it; five fresh processes
ran `hol run --holstate=<runtime>/bin/hol.state0 selftest` with
`HH_FENCE_MODE` set to commit, aba, failure, handoff and outside. All passed.
Staged authority sources and fixture inputs were hashed before and checked
after the run.

The tests use the actual observed Poly/ML compiler. A fence captured during a
command was unusable for authority until commit, extendable only in its own
unchanged pending command, valid after successful commit and invalid after a
namespace write. A saved pending fence was invalid after command failure.
A real observed A-to-B-to-identical-A namespace replacement invalidated the
fence and its pending extension. A deferred handoff saw the fence as committed.
An outside-command fence remained valid over read-only commands and failed on
write. A committed fence could not be extended while a different command was
open. Exact Context/serial checks are delegated to the delta context and are
not part of this namespace-only fence. The real mlThmData and integrated
delta paths are not exercised here; serialized operation and no raw bypass
remain trusted assumptions.

A subsequent private-stage `authority-replay-selftest.sml` run against the
integrated runtime's real `mlThmData` passed, including generation stability
across capture/descriptor reads and an observed namespace A→B→A sequence.
The authority alias compiled with the new fence API. This was one process;
it is not a codec restart test. The earlier alias fixture attempt failed
because the integrated runtime now exposed real `mlThmData` instead of that
fixture's stub; `task17-fence-alias-test.log` preserves the failure.
