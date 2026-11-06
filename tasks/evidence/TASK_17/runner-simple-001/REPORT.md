# Simple benchmark runner smoke test

From `task17-current`, run:

```sh
BENCH_RUNNER="$PWD/src/holyhammer/delta-persistence-bench/run.sh" \
  "$ROOT/.agent-files/tasks/evidence/TASK_17/runner-simple-001/selftest.sh"
```

`result.log` records a deliberately failed synthetic invocation, a successful
fresh restart in a different retained directory, matching pre/post input
receipts and the same heap override supplied to both fake build and run
commands. The test invokes no HOL runtime and establishes no performance,
durability or interrupted-process cleanup claim. The earlier supervisor test
is historical; the production benchmark runner no longer supervises or
cleans up child processes.
