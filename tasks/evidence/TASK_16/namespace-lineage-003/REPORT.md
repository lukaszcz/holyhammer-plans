# Multi-entry restore rollback regression: epoch 003

This independent test epoch preserves epoch 002 unchanged. The only change
to its NamespaceWitness source is regression-only instrumentation: the
restore hook can raise a supplied exception after a changed entry's version
has been bumped and its new lineage digest computed; test-only accessors expose
the count of reached checkpoints and the current per-name versions. These
hooks are not a production API. The existing serialized transaction and
rollback implementation is otherwise unchanged; see instrumentation.patch.

The test makes two scoped theorem bindings differ from an earlier checkpoint.
It injects Interrupt after the first changed entry has been processed and
checks propagation, exactly one reached checkpoint, unchanged fresh receipts
and lineage IDs for both bindings, and unchanged version counters for both.
It repeats the same assertions for an ordinary injected exception. A final
successful restore invalidates both pre-restore receipts. All checks passed in
`test.log`; the earlier initialization, binding and interrupt tests also
passed in that run. This is a deterministic fault-injection test under the
caller-serialized contract, not a proof of arbitrary concurrent interleavings
or a complete portable authority.

The test was built in a private bwrap test directory using the TASK05 runtime's
`bin/Holmake` and run using `bin/hol --gcthreads=1 --maxheap=4096 run
selftest`. `SHA256SUMS` is recorded retrospectively, not as a pre-run seal.
