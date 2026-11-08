The standalone `replay.sml` belongs inside Codec before the V1 decode
function. `V1-adapter.patch` replaces only the old replay section with the
literal no-op-current checked-table call. `driver-adapter.patch` updates only
the two array-dimension anchors and their fixture replacement strings. The
existing driver has no rebound-intern freeze anchor requiring an update.

The extracted backend uses source_id_count for effective count-row staging
and rebound_id_count for all-premise admission membership. The supplied
rebound_intern map is the same exact ordered canonical map. It retains the
inert/active separation, fresh inert descriptor policy, all charge sites,
Thread_Attributes/Exn hook scope and restoration, lazy staging, freeze order,
source keys and witness construction. Codec.loaded is unchanged.

The current callback runs at entry and before return, after the temporary
restore hook has been restored. V1 passes `fn () => ()`; V2 supplies its real
certificate/context/generation/namespace fence. Neither call adds a V1 debit
or validation. V1's grant_incidence, trailing, used_strings and
used_descriptors checks remain at their original caller point before replay.

`prepare.py` verifies every frozen seam/source identity, extracts the body,
undoes exactly three dimension/map substitutions and two current calls, and
asserts byte equality with the original body. It also reconstructs the full
original source byte-for-byte and separately checks the complete V1 parser
prefix. `INVERSE-PROOF.json` and `RECEIPT.json` record the proof and hashes.

The finite overlay keeps the signature and legacy195 fixture unchanged.
Source-only preprocessing exercises the driver's existing transformations,
including their unique-anchor assertions. No SML/HOL runtime, heap, build or
native test is invoked by prepare.py. The source is not yet compiled. Root
review and a coordinated native lane grant must precede the focused195 run.
