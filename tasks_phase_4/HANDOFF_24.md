# TASK_24 handoff — checked minimized-proof admission

## Result

TASK24 adds an abstract reconstruction-owned minimizer receipt and a checked
consumer for captured HolyHammer successes. The source commit is `0a93d1d5d`.

## Interfaces and behavior

- `hhReconstruct.minimize` resolves premise theorem values once, performs
  timed kernel-checked greedy minimization, and returns an opaque receipt with
  the exact final premise theorem pairs and background oracle tags.
- `checked_reconstruct` replays the receipt's exact final premise set under
  the reconstruction timeout and rejects disabled, unresolved, stale, or
  rebound premises.
- `hhLearnSession` admits only source-fenced checked captures. Admission
  validates the goal, hypotheses, premise theorem/tag identity, revision
  closure, oracle authorization, alias identity, and sealed/provisional
  policy. Supplied-premise evidence carries no kernel dependency IDs.
- Empty named premise sets produce observations without dependency-use
  counts; nonempty arithmetic fixtures exercise final-premise admission.

## Validation

`bin/build -t --seq=tools/sequences/upto-parallel` passed on Linux, including
the HolyHammer selftest. macOS persistence tests remain dropped by decision.
