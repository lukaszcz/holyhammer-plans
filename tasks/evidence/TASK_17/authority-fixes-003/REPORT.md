# Authority review fixes 003

The fresh matching source copy passed `bin/build -t
--seq=tools/sequences/kernel` after configuration. Its `hol.state0` SHA-256
was `e90491acccd3d7b750804068206c07b49863539d635084c3dcf4d2cf1b970f34`.
The recorded source hashes were checked after the build. The earlier first
attempt stopped at h4pedant; the corrected run is retained here. The heap
is temporary, not a retained artifact.

The bootstrap selftest and the retained observed-replay fixture were built
with the fresh runtime's `Holmake --holstate=bin/hol.state0`, then run via
`hol run --holstate=bin/hol.state0 selftest`. The bootstrap test explicitly
injected Interrupt immediately after receipt publication, retried the seal,
and checked normal graph, binding and freshness cases. The replay test
injected a failure and Interrupt after journal acquisition, and Interrupt
after recorder publication; each subsequent start succeeded. The explicit
Interrupt hooks model handoff boundaries, not every asynchronous timing.

The replay fixture also checked that a current certificate cannot authorize a
different source compatibility, that a saved compatibility certifies under
identical current portable lineage despite a different session compatibility,
and that schema, namespace and context changes invalidate the certificate.
It was run in two fresh processes with identical output. The namespace
provider is a fixture stub; actual `mlThmData`, codec rebind and the public
lifecycle are still untested here. Source/fixture copies were retained after
the run, not as a pre-run seal. The trusted bootstrap, observed commands,
serialized caller, immutable authorized save and no raw bypass remain
assumptions. Full integration and performance remain outstanding.
