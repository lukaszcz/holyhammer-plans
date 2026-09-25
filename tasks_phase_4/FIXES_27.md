# TASK_27 review fixes

## Production execution and sealing

The runner now validates the full sealed manifest against the certified
inventory, captured context, activated evidence, and exact theorem map before
opening stores. It rejects partial inventories, stale revisions, missing or
rebound theorems, inactive/mismatched evidence, nonfresh stores, and nonempty
output journals.

## Captured ranking and exact premises

Explicit training rankers use projected views plus theorem values validated in
the supplied context. Dependencies, conclusions, MePo inputs, and statures are
constructed from captured data. Simp, definition, locality, and induction
classification matches the ordinary selector path. One-shot and schedule
execution resolve every selected premise through the sealed map, preserve
order, and reconstruct with those same theorem values.

The parity corpus uses explicit `listTheory.APPEND` and
`listTheory.list_induction` rows, and carries the `list` owner through IDs,
bindings, DB lookups, captured features, and stature construction. Missing
fixture metadata now reports a descriptive failure instead of raising
`Option`.

Captured goal strings are hashed, integer-sorted, and deduplicated through the
same set constructor as ordinary extraction. The regression compares the two
forms directly before checking selector parity.

## Chronology, isolation, and tests

Static stores require read-only access and incremental stores require
read-write access, with distinct cache/store roots across every episode and
condition. Canonical hashes bind the full chronological stream. Hermetic tests
cover deterministic selection, reduced suites, topology, ancestor-only
initialization, complete unmeasured updates, matched arrivals, withheld target
proofs, production commits/journals, stale outputs, exact resolution, and
selector parity. Whole-run preflight checks every isolation and episode store
before creating the first output, so a bad later episode cannot poison an
earlier fresh root. Synthetic fixtures use distinct local fact identities, so
their sealed resolver names pass the same candidate and allowed-name checks as
production data.

The hermetic ordinary-schedule cell records an exhausted stop reason and total
time, while prover cells keep schedule-only fields absent. This makes every
synthetic row valid under the same typed journal encoder used in production.
