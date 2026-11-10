# No-hint publication fast path

After the unchanged 50-unit callback and invalid-core hint cleanup, inspect
CURRENT !counter. If it has no NumericCellHints wrapper, invoke the exact old
increment_numeric_cell reclaim (SOME meter) counter f, discard its cell, and
omit remember_hint. Growth can replace Tree/Fixed/Buckets or clear hints via
reclaim; no function reachable from that ordinary increment installs hints.
The omitted setter therefore previously entered its protected empty branch.
The wrapper branch is literal old lookup/increment/protected-current-setter;
it retains reclamation and reacquires the owner after possible eviction.
Uniform fast path, callbacks, debits, error positions and quota are unchanged.
No new state, allocations, registry, limit or public interface is introduced.

Four existing-harness groups compare a frozen literal pre-change function:
ordinary values and exact close/refund plus zero empty setter calls; callbacks
clearing/installing/closing current ownership and growth/reclamation; every
work/direct-IRQ cut and fresh retry; queued IRQ under a masked outer owner,
with successful updates/refunds before delivery. Machine-level asynchronous
instruction timing is not asserted. Baseline 494 main plus 6 child checks are
reused within the single expected 498-main/6-child composed invocation.

Actual001 passed494 baseline and the first3 new groups (497 main) plus6 child
checks, but failed the fourth fixture: restoring unknown ambient attributes
need not poll a pending interrupt (Thread_Attributes.set_attributes tests
only asynchronous modes; with_attributes also skips unchanged modes).
The corrected test explicitly exposes the queued interrupt AFTER saving
successful numeric state and exact cleanup. Product bytes are unchanged.
The final focused run must execute ONLY that corrected fourth group; no
prior assertion or runtime check is claimed rerun.
