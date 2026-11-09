# Retained source-ID registration: early source review

CHANGES REQUIRED for helper001. Root validated the two issues below and
instructed the implementer to repair them in a new immutable epoch. No other
identity/order/semantic defect was found in this bounded early source review.

Reviewed helper-001/SOURCE.json2a1d20fc2b7a2b4d3d924cf8e34249d8455218cc53f39c451f1e7b1177aacc46.
All four frozen file pins were independently read back. Full product423deae9
and patch8c3bba51 exactly match the frozen BASEb535/Dc724 source consumed by
final352native001 (its source/hhLearnDelta.sml), without reading mutable A.

1. optional_cells charges8N+288 before the outer no_interrupts/capture.
   An asynchronous Interrupt in that gap bypasses the helper release. The
   whole production decode currently abandons its local meter, but this
   violates the helper's scoped cleanup contract and same-meter ownership.
   Root requires admission/capture/release protected, with caller attributes
   restored only for initialization/action, preserving first exception.
2. New V2Syntax.step charges for every initialized flag and premise edge can
   reject only the optimized optional path. Root requires Array.array and no
   added index steps: existing mandatory1+50*p+50*f logical restore charge
   already pays admission traversal. Fixed source/count/storage bounds and all
   actual remaining string-comparison charges stay unchanged. This matches
   existing active seen-premise and feature-hash flag-array policy; it grants
   no comparison credit or larger resource allowance.

The source ID domain is the original binding table nb, never rebound IDs.
Raw immutable premise vectors are reused without per-edge retained objects;
checked_rows preserves their exact order with original observation premises.
The private callback checks expected-list identity and arity/ID bounds. It
marks a source only after ordinary singleton register_premises and byte
accumulation succeed. Duplicate admission skips the injected callback through
ordinary shared policy. Any rejected admission aborts the unpublished decode,
so provisional marks cannot escape. The source hint optional/meter guard and
literal V1 wrapper/fold preserve its old path; fallback registration is exact.
The stated8N+288 fee covers pointer flags/header plus conservative fixed
factory metadata, with no separate allowance. Final fixture/caller/bulk merge
review and actual execution remain required. No native run was performed.
