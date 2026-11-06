# Callback capture and cross-command continuity

The fixtures used `/tmp/task17-authority-fix-kernel/bin/hol.state0` (SHA-256
`e90491acccd3d7b750804068206c07b49863539d635084c3dcf4d2cf1b970f34`).
Each was compiled with `Holmake --holstate=<runtime>/bin/hol.state0` and run
in separate processes using `hol run --holstate=<runtime>/bin/hol.state0
selftest`. Staged source and fixture inputs were hashed before and checked
after each run. The runtime and real mlThmData source hashes in
`runtime-postrun.sha256` are retrospective, not a pre-run closure seal.

The callback fixture used real `hhAuthority`, observed Poly/ML compiler and
real `mlThmData`. It captured a live HOL Context, namespace fence and authority
witness inside an actual successful `after_command` callback. Separate fresh
processes checked that exception and explicit Interrupt after publication
revoked both fence and witness. This fixture does not construct a delta
persistence context or exercise codec rebinding.

The continuity fixture checked that a committed unchanged namespace fence
can be carried through a later clean active command, remains unusable for
capture while the command is open, and is valid after commit. It also passed
pending, failed command, deferred handoff and A→B→identical-A rejection cases.
The delta context separately enforces exact Context and mutation serial.
Actual public lifecycle and codec restart validation remain outstanding;
serialized callers and no raw compiler/namespace/loader bypass are assumed.
