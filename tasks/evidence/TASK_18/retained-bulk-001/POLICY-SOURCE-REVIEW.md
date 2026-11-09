# Shared retained-admission policy source review

APPROVED for this early extraction only; no findings. Bulk storage/accounting,
its caller adapter, fixtures and actual execution remain outside this review.

Reviewed immutable policy-001/SOURCE.json 2af7ed953063069cfc9d3c1c6d039b46874fed09ade46b802382740751f820d2.
Read back all five source pins. Admission helper4a33860f/fullD623276eb and
BASE b535/Dc724 are exact. Independently removing the shared helper and
replacing only the generic wrapper prefix with original-admission.sml
reconstructs the full BASE source byte-exactly; the complete commit tail,
Reject handler and ordinary API wrappers are unchanged.

The ordinary adapter supplies only inert closures/immutable fields before
entering the shared helper. Demand remains: stale token; fixed restore debit;
old observation; provenance membership; duplicate-aware premise registration;
document lookup; payload bound; observation/document/incidence bounds; then
classification. Short-circuit document membership and duplicate paths retain
old order. The register adapter returns the old premise map on duplicates
without calling the injected register. Observation/document counts are thunked
and demanded at the original quota positions. No document-entry lookup is
forced merely by returning old_document. Exceptions propagate into the same
outer Reject handling; provenance/map/document/count updates and work-record
entry-demand remain in the unchanged ordinary tail.

Future bulk adapters must retain these lazy callback contracts and duplicate
registration behavior. This review does not approve mutable authority,
allocation charges, adjacency assumptions, fallback, cleanup or publication.
No native execution, source mutation or broad inventory was performed.
