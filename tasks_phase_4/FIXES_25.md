# TASK_25 review fixes

## Process isolation and validation

Generation now freezes the certified inventory once and invokes a fresh
native process for each theory. The parent accepts exactly one status for the
selected theory and checks its revision, schema, extractor, artifact path,
content digest, row count, completion counters, and nonnegative metrics.

## Bounded store recovery

The retry helper recognizes only Poly/ML's exact store-exhaustion markers.
It tries the native limit followed by 4096, 8192, and 16384 MiB in fresh
processes. The environment override replaces that plan with one validated
attempt. Tests assert exact argv order, emitted diagnostics, terminal errors,
ordinary-failure behavior, durable partial preservation, and cleanup.

## Temporary ownership and build integration

Worker results and frozen inventories use their exact reserved temporary
paths. Cleanup encloses heap-plan validation and every launch/decode path.
Both build drivers call the same `buildtarget` dispatch module; wrapper,
missing-generator, target, clean, and no-target behavior are covered by the
HolyHammer regression harness and Linux target runs.
