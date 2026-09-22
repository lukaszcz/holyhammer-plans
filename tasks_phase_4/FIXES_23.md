# TASK_23 review fixes

## Namespace and feature capture

Namespace bindings bypass the database-only freshness predicate and use
qualified `namespace_tagTheory.` identifiers. Captured selector rows hash
`mlFeature.captured_sfea` strings into the integer feature representation.

## Freshness and generation fencing

Ranking is lazy and guarded by source freshness, with a second gate before
scheduling/export. Captured contexts also fence retained model generations;
explicit theorem-data paths validate names and theorem freshness before model
construction.

## Lifecycle and concurrency

Public service initialization and learning startup use the service registry
mutation gate. Heap save preparation explicitly retains an unmanaged public
service in the detached set so restore can reattach it.

## Test coverage

The public surface selftest checks qualified namespace candidates, confined
rankings, source freshness, and rejection of pool/rank use after a theory
revision.
