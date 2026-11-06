# Observed namespace generation, focused fixture

With the previously built matching `/tmp/task17-authority-fix-kernel`
`hol.state0` (SHA-256
`e90491acccd3d7b750804068206c07b49863539d635084c3dcf4d2cf1b970f34`),
the staged authority files and retained fixture were built using `Holmake
--holstate=<runtime>/bin/hol.state0` and run in two separate processes using
`hol run --holstate=<runtime>/bin/hol.state0 selftest`. Both outputs matched.
Source and fixture input hashes were recorded before the run and checked after.

The fixture checks that an observed read-only command and the issuer's
capture/descriptor reads leave the generation unchanged; three observed
namespace bindings A, B and A each advance it; and reporting an unobserved
mutation makes the generation unavailable. It also reruns compatibility,
handoff failure and interruption, namespace-change, local mutation and
recreation regressions. The fixture uses an in-memory `mlThmData` stub, so it
does not establish that real namespace extraction is generation-stable.
Actual public integration and cross-process codec rebinding remain outstanding.
The caller must serialize operations and prohibit raw namespace/compiler
bypasses; the counter is process-local and never portable authority.
