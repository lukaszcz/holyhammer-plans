# TASK_25 handoff — standalone learning-base build command

## Result

TASK25 adds a compiled standalone learning-base generator, a public wrapper,
and shared target dispatch for both build drivers. The source commit is
`eb706d7ed`.

## Interfaces and behavior

- `tools/hammer-learn-base` invokes `learn-base-process.exe` with explicit
  manifest, theory, output-root, resume, and coverage options. `hhEval`
  exposes the same generator through `generate_learning_base`.
- Each selected theory runs in a fresh sequential worker. Worker results are
  decoded and checked against the frozen selected inventory and canonical
  artifact before the parent accepts them.
- Exact Poly/ML store exhaustion diagnostics trigger bounded fresh-process
  retries at 4096, 8192, then 16384 MiB. An explicit
  `HOL4_HAMMER_LEARN_MAXHEAP` value is authoritative for one attempt.
- `buildtarget` supplies one shared Basis-only dispatch contract to the
  Poly/ML and Moscow ML build drivers. The optional target builds first,
  labels full or partial coverage truthfully, and fails actionably when the
  selected sequence omits HolyHammer prerequisites.
- Generated base/cache/state artifacts are ignored. Normal clean removes the
  native generator but preserves built bases and the user journal.

## Validation

- `bin/build -t --seq=tools/sequences/upto-parallel` passed on Linux,
  including the 661-second HolyHammer selftest.
- `bin/build --seq=tools/sequences/upto-parallel hammer-learn-base` passed on
  Linux for a partial inventory of all 279 selected theories. The runtime
  exercised native-to-4096 MiB retries and two 8192 MiB retries.
- Earlier target checks confirmed actionable missing-prerequisite and invalid
  target failures plus unchanged ordinary no-target behavior. The final
  selftest also exercises exact shared-driver dispatch outcomes.
- `git diff --check` and `sh -n tools/hammer-learn-base` passed. macOS
  persistence testing was dropped by user decision.
