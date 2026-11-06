# Grouped codec fast paths

The single-owner restore reuses the owner's already validated projection;
empty stamps need no representative remapping. Single-descriptor encoding
uses the original state after the same authority and quota checks. Multi-owner,
multiple-descriptor and nonempty-stamp paths retain the general algorithms.
The owner projection is private and freshly allocated on each decode; reset
preserves its lineage and advances its epoch.

The staged test-only general-path probes compare projections, inactive owners,
lineage/reset behavior, and byte-for-byte encodings including provenance,
witnesses, empty/mixed cases and the observation quota. `fixture.log` records
all tests passing. `restart.log` records the existing real-authority five-process
restart fixture passing, including changed-lineage inactivity and observed ABA.

One controlled 8192-observation sample used the same benchmark, integrated
runtime, 279 theory load paths and frozen data as `../final-perf-001/REPORT.md`.
The latter describes the reused TASK16 theory artifacts and scope. It is one
sample, not a statistical bound or integrated startup measurement.

| Measurement | Baseline | Fast paths |
|---|---:|---:|
| Wire bytes | 108,318,864 | 108,318,864 |
| Encode seconds | 10.332069 | 2.448436 |
| Durable save seconds | 43.126702 | 28.572466 |
| Read and decode seconds | 30.760345 | 24.362993 |
| Reset seconds | 0.000001 | 0.000002 |
| Peak RSS KiB | 4,377,384 | 3,328,732 |

Both samples used 27,672 facts, 92,220,658 semantic bytes and 9,842,098
incidences; 8192 is the observation quota, not all independent maxima. The
published snapshots compare byte-for-byte equal (`cmp` exit 0); hashes are in
`identities.sha256`. All fixture checks and the measured process exited 0.
`m-command.py`, `m-sample.log`, input receipts and status retain the invocation
and result; save includes durable readback and codec validation.
