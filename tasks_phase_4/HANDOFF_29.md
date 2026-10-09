# TASK_29 handoff — fresh-process readiness harness

## Result and interfaces

TASK29 landed in Main on 2026-10-09 as
`c229d043eaf48d2df08bd5bd79ddd6a9f5bacc01`, tree
`1d704f6d8940ab48538c61da7758ca8d447ea5f1`. The implementation commit
contains 31 paths: 16 modified and 15 added. This documentation packet
was authored afterward; its independent review and separate `.agent-files`
commit remain pending at preparation.

`hhReadiness.measure` constructs the captured public selection context and
all requested rankings before recording post-theory-load readiness.
`hhReadinessMetrics` records extraction, conversion, sparse counts, MePo,
I/O, counters, and nested timing scopes. `hhReadinessCommand` provides the
fresh native worker. `tools/hammer-readiness` initializes sealed experiments,
runs bounded resumable batches, and reports every raw outcome with median,
nearest-rank p95, RSS, bytes read/written, cache status and cancellation.

The four setups cover base/empty delta, committed delta/compatible cache,
the same evidence with derived integer caches removed, and missing/stale
base fallback. Inputs bind executable/kernel, machine, OS/filesystem,
theories, bases, goals, runtime environment and cache setup. TacticToe is
not exercised; its pre-hook timing is explicitly null. Page-cache conditions
are declared without claiming cold disk or requiring privileged eviction.

See Main's `src/holyhammer/README-readiness.md` for input formats and use:

```sh
tools/hammer-readiness init /absolute/run-root /absolute/config.json
tools/hammer-readiness run /absolute/run-root --batch-size 4
tools/hammer-readiness report /absolute/run-root
```

## Acceptance and validation

All three [TASK29 acceptance items](TASK_29_readiness_harness.md#acceptance)
are satisfied. [REVIEW_29.md](REVIEW_29.md) links the actual evidence:

1. Deterministic fixtures cover timing, setup transitions, cache removal,
   nearest-rank statistics, counters and complete raw output. Real native
   fixtures passed all four public setups and fallback cancellation.
2. Reviewed source and fixtures include full selector construction and
   requested rankings inside readiness timing; ticket return is insufficient.
3. The independent 32-test driver suite passed sealed-input verification,
   bounded batches, resumption and retained failed/interrupted observations.

Final-source ordinary selftest, `bin/build -t
--seq=tools/sequences/upto-parallel`, focused ownership controls and style
checks passed. The final tracked `src/holyhammer/extended-selftest` passed
all five partitions: phase4, task18, task19, task21 and task29. Its terminal
receipt is actual `ad50d9`, exit0, returned 2026-10-09 15:53:50 UTC, with
no running session. No SML was piped into `bin/hol` for validation.

## Next task

TASK30 is unblocked and not started. It owns integrated correctness,
kernel/platform/build checks, pinned smoke and sealed downstream run inputs.
TASK31 owns the actual 80 fresh whole-stdlib measurements and condition1/2
p95 <=10-second gate. Small native fixtures and simulated observations do
not establish that gate or any effectiveness result. TASK32–34 and Phase4
completion remain pending. Only macOS persistence testing was dropped.
