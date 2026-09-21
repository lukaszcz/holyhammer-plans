# TASK_21 handoff — learning-service persistence

## Result

Main commit `3210c3992` completes TASK21 on Linux. The service now quiesces
workers and writers across `Portable.save_heap`, restores a fresh runtime on
load, and reloads the canonical durable state before accepting work again.
macOS persistence testing is omitted per the owner's decision.

## Interfaces and behavior

- Service admission is counted and drained before export. A same-thread heap
  export from an admitted callback is rejected before waiting on itself;
  ordinary nested service admission remains supported.
- Durable writer handles use canonical roots, weak ownership, per-attempt
  lock descriptors, stable lock inodes, and explicit close/suspend/resume
  transitions.
- Successful export drops volatile workers, runtimes, views, and writer
  registries. Load creates a fresh runtime and validates the committed state
  before publication.
- Failed quiescence and failed raw export unwind through the lifecycle hook,
  reopen the original admission, and preserve service ownership.
- The extended Linux harness uses an explicit 8 GiB heap default and covers
  Phase 4, TASK18, TASK19, and TASK21 in separate processes.

## Validation

The focused TASK21 harness passed after the final fix with `--maxheap 16384`,
including the nested-admission rejection, failed-quiescence recovery, real
heap restart, external append/reset, journal exactness, ranking, and clean
shutdown fixtures. The independent implementation review found and approved
the reentrant admission fix; no findings remain.

The full pipeline is the remaining post-commit validation evidence. Its
required stages are the focused TASK21 harness, routine and extended Linux
HolyHammer selftests, portable lifecycle tests, static/h4pedant checks, the
sanity build, and the process-leak audit.
