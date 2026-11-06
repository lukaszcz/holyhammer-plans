# Epoch 007 M startup trace: scoped diagnostic

This is one successful, instrumented diagnostic sample. It is not a complete
cold-start bound, TASK16 acceptance result, or p95 estimate. The runner exited
0 without timeout; inputs and recorded symlinks passed before and after, and
process-group cleanup passed. The fixed first result `integral/gauge'` and
post-result oracle appeared once, in order. The analyzer verified the frozen
heap receipt, 12 initial and 1,704 runtime reader IDs, initialization records,
clock namespace and marker ordering. Earlier failures and the 006 partial
sample remain in their original evidence directories.

| Measured component | Seconds |
| --- | ---: |
| Pre-exec to trace activation, current process | 0.033255859 |
| Pre-marker traced union, current process | 19.806714321 |
| Marker to external first-result receipt, current process | 37.405253331 |
| Sum of those three same-process components | 57.245223511 |
| Traced union during the separate build of this exact heap | 0.964526985 |
| Heap union plus the three current-process components | 58.209750496 |

The last row is **cross-process accounting**, not a measured single-process
wall time or an upper bound for other executions. The two initial imports'
reader events and Context/reader source initialization were measured in the
build that produced the exact pinned heap. The historical 1,494 microsecond
heap-build reader hash counter uses a separate counter and is not added again.

External process start to first result was 79.985597054 s, and external
post-theory marker receipt to first result was 37.405233913 s. Process start
to exit, including post-result checks, was 128.961467579 s; the late oracle
arrived 48.569264362 s after the first result. HOL process VmHWM was 4,463,076
KiB. The runner's direct launcher-child rusage is not HOL process CPU or RSS.

For context, the retained TASK15 current MaSh/M engineering distribution
reports a parent-cold median of 17.069252 s and charged-postload median of
1.516754 s, each from three cold processes (see
`../../../TASK_15/current/DISTRIBUTIONS.md`). This
instrumented process's 79.986 s process-to-result and 37.405 s post-theory to
result are larger observations, but the boundaries and work are not identical:
this fixture adds bootstrap authority, snapshot restore, publication and fixed
verification, and instrumentation perturbs execution. The comparison is not a
TASK15 gate calculation or a p95 claim.

QUse hook-ref initialization in the parent launcher image remains unmeasured.
The fixed pre-marker path does not install those hooks, but this does not time
their earlier creation. QUse and Context aggregate counts do not independently
prove a complete event inventory or cover unexecuted branches. The reader IDs
cover the declared reader operations, not arbitrary raw namespace or loader
bypasses. Existing trusted-loader, restricted authority, local lineage and
transactional-import limitations remain. Source and boundary details are in
`../SOURCE_AUDIT.md`. Allocation and scheduling are affected by instrumentation.
