# TASK_24 review fixes

## Reconstruction ownership

The minimizer now owns an opaque receipt. It resolves theorem values once,
checks candidate subsets with timed kernel replay, and stores the exact final
premise pairs. The final receipt replay uses `mk_metis_call` over that exact
set, without a second minimization pass.

## Admission and identity

Checked captures retain their originating source token. Session admission
compares replay theorem conclusions, hypotheses, tags, freshness, revision
closure, and durable identities. Alias names are reduced to one fact identity
before witness and dependency accounting.

## Evidence encoding and tests

Supplied-premise evidence no longer encodes theorem names as kernel dependency
IDs. Tests cover kernel replay, empty and nonempty final premise sets,
disabled minimization, unresolved identities, and checked HammerSuccess
observations.
