# Independent prospective V11 qualification review

Conditional GO for the fixed 15-case, zero-credit V11 qualification after the
currently running harness tests pass, fresh preparation succeeds, actual scope
identity and memory checks pass, and the prospective seal binds these reviewed
inputs. This is not final-cohort readiness or TASK24 acceptance. Review the
actual qualification result, consumed closure, archive/replay, post-producer
capacity and final delivery independently before starting final collection.

I reviewed the V10 failure evidence and the V11 supervision and tests. V10's
monitor rejected the supervisor because its relative command line lacked the
absolute directory expected by the monitor. V10 is INVALID, with one started
interrupted row and 359 unstarted, and has zero timing credit. Its retained
archive/replay receipts report full comparisons, restored replay exit 2 and
only bwrap/python execs. I rely on those receipts for archive byte comparisons;
I did not rerun its replay. The V10 RAM release receipt records release after
retention; the retained V9 RAM roots remain part of the V11 capacity gate.

V11 invokes the supervisor and monitor by absolute path. The supervisor waits
for a first-sample monitor readiness receipt that binds the supervisor PID and
start ticks, and the monitor PID and start ticks. It rejects a zombie, vanished
or reused monitor before invoking `run.py`. The integrated native-free tests
exercise the real monitor with an absolute supervisor command and assert that
`run.py` starts only after the receipt, and cover monitor failure and timeout.
The separate real-monitor negative case exercises the prior relative-path
identity failure. Unit tests cover zombie and reused monitor PIDs, delayed PID
content and early monitor exits. Source substitutions in the integrated monitor
fixture are checked to occur exactly once, including the error marker path.
I inspected these tests and implementation; I did not independently run them,
and the full harness test log was still being written during this review.

A process can fail after its last liveness check. The wrapper therefore still
records an early monitor exit while allowing any started supervisor to finish.
The actual monitor/error/terminal receipts must be inspected throughout a final
run; the prospective tests are not proof of uninterrupted future coverage.
The original workload, gates, source pins and timer semantics remain subject to
frozen-input and qualification verification. No prior observation is reused as
final timing evidence.

Reviewed source identities (SHA256):

- launch_final.py: 4eedda5b4d5850a4223972ab7097ea7e6d015108e8cd213674e0e4b4ca6e6163
- monitor_live.py: d681efb7d8bd5974bb6647333c9711f8e6353adcfc36e75f3023462926224b3d
- final_scope.sh: 8a2c0267fc338ae97ed2a5cb49d57916dd9c6df6ecc85089a09878b315c71460
- test_monitor_barrier.py: 18e58d592110cfbcb09e29b198c7cf49830e1730386eace92302aa93733c859d
- test_monitor_identity.py: 52b6fa6d4f82acf71f0dfb996aba96f15e5765c79024ec8dcbabb19bc66b76c8
- test_final_scope.py: 26f7d19c05d64ac8c3e798fc4f865d3b4fa8ade9e799c8a86a32aea8e6f9d294
- test_delivery.py: 1ee42355492118d1c7dd539c685033bd65399f7eb8dd6ece8208b02535d0bdb8
- prelaunch_gate.py: 5ac39dc78c1810b5d789ebec593b8fdb10bcd5f1c561659d8484b671097c3f8f
- qualify_runtime.py: 04dfd417c0041c48252f53d251b8b7ec7773289e22b10bd9776a386077bc6096
- prepare.py: 0fec331b5f03d2c9e3ed9f6cb91c97e5877e9e465d357e693eb9a071c3001992
- run.py: 670c1642342cea99f7ad216b3a53c64fe14ad82d9b46695a59938a3a12d2aa69
- admission.py: a535a4c7fadc6a18a300994534062a8c8306e59b8b6049c2c74af1b331547abd
- PROTOCOL.md: 27cbf0011bf59a0997d3ca5f7fe505cd49d65e703664731dbafd803b4876e46d

Any later source change invalidates its respective review binding. The actual
prequalification plan, new roots, current resource identities and completed
harness results must be inspected and sealed before any qualification native.
