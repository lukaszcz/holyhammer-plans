# Exact group selectors and ordinal ordering metadata: review required

This fixture-only candidate addresses both fast-017 findings. An update can name
an exact group ID, and an unspecified selector rejects ambiguous matching
same-witness groups rather than choosing by iteration order. Selection also
checks that the group's exact witness/descriptor pair is authorized. A
metadata query exposes the IDs and authority pairs; a true authority-pair
flag does not assert that every record in the group is active. IDs are
snapshot discriminators, not authority or production lineage tokens.

Accepted updates get a logical ordering stamp when inactive evidence exists,
so reactivating a historic inactive group cannot override a later accepted
representative. Duplicate/new-provenance updates also preserve their latest
representative. HH16G004 stores each stamp as exact bounded group ID, canonical
record ordinal, provenance ordinal and logical sequence. Base representative
and extension-latest metadata likewise use checked provenance ordinals; an
extension uses a checked original record ordinal. The original learned payload
retains full exact identities and provenance; no digest authorizes equality.
All references, ordering, origin membership and duplicate/sequence rules are
validated before publication. This is one grouped snapshot, not an append
journal, service or baseline serialization. Earlier formats remain unsupported.

The focused suite passed exact group selection and unspecified/unknown rejection
for independently revocable (same-witness, old-A/old-B) groups, each selector
and separate revocation, Accepted-before-reactivation ordering, crossed-witness
updates and untouched shared records. It also passed the previous max-bound
duplicate and new-provenance restart cases, affected-only add-call checks,
inactive/authorized same-key separation, stale owner and namespace, malformed
CRC-valid ordinal references and owned-temp failure/interrupt tests. A 16 MiB
provenance update succeeded and saved in less than the prior snapshot plus that
single provenance and 1 MiB overhead, showing that stamp/representative fields
did not duplicate the value. It was reloaded with exact entries and counts.
The separate namespace.log passed the real observed global rebinding test.

The first fast-019 run failed the large-provenance size assertion because the
extension's representative was still serialized as a second full string.
That failure and historical failed-pretest receipt are retained; the corrected
format stores the checked ordinal instead. Source pretest/posttest checks pass.
Runtime identities are post-run receipts, not a full pre-run dependency seal.

The grouped caller must still provide a complete trusted namespace/context
witness; this serialized fixture does not establish arbitrary concurrency,
raw-bypass resistance, production owner fencing or phase-aware publication.
The 64-group, semantic, wire and ordering-control limits are explicit; failure
preserves the prior owner and does not drop evidence. No M timing or claimed
13-second startup improvement exists for this source. Independent review and
the outstanding TASK17/18 production lifecycle and performance work remain.
