# Proposed invalidation; not yet executed

The failed stage retained no completed target executables for
`eval-restart-process.exe`, `phase4-process.exe`,
`readiness-lifecycle-selftest.exe`, or `readiness-native-selftest.exe` in
`src/holyhammer`. Holmake did create source-loader dependency descriptors for
several failed or killed targets and the affected scheduler. Before an
incremental continuation, preserve the exact bytes and identity metadata of
these descriptors, and invalidate only the following existing files:

- `src/holyhammer/.hol/objs/hhSchedule.uo`
- `src/holyhammer/.hol/objs/eval-restart-process.uo`
- `src/holyhammer/.hol/objs/phase4-process.uo`
- `src/holyhammer/.hol/objs/readiness-lifecycle-selftest.uo`

Confirm the four executables and the readiness-native `.uo` are absent and
that the frozen inventory still matches before mutation. Preserve raw logs,
`.ui` files, lock files and dependency records. The invalidation must verify
regular-file type and each frozen identity, reserve an exclusive output
folder, copy and verify originals, record every operation, and stop on drift or
partial failure. No claim is made that the preceding failed integration was a
clean pass. The Holmake continuation must use the original full sequence to
cover directories that had not yet run, while its normal dependency handling
can reuse unchanged earlier products. The generated inventory and source,
tools, environment and bootstrap are re-frozen and independently reviewed
after invalidation and before launching that continuation.
