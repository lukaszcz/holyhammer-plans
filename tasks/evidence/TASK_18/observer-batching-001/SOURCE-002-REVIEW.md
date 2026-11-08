Independent FIX002 source review: API correction approved; no blocker found.

Reviewed SOURCE.json SHA-256:
`efb3c0fe7eab48d36686daec0ebe2ed684b76ed3b4bb3a31c526d237a6c05b7f`.
All declared hashes/sizes pass. Source001 snapshots match their retained
pins; the narrow patch exactly matches the source001-to-source002 changes.
This supersedes source001 approval for the failed weak-record design.
I missed Weak.weak's ref-only constraint in that review. Native001 remains
the authoritative failed attempt: zero assertions executed, not a pass.

The failure log gives Weak.weak : 'a ref option -> 'a ref option ref.
The corrected target is observer option ref, matching that API. The
installed immutable record retains its token through command_open; the
token retains that exact installed record. The registry weakly references
the token, so it adds no strong root to an otherwise unreachable cycle.
A live installed record keeps its token live. Weak.touch preserves local
liveness during policy resolution; the wrapper delegates command_open
once. All remaining callbacks and namespace fields are direct aliases.

Policy resolution compares the actual installed record identity. The
supplied original record remains unregistered. Eager/clear, observed
mismatch/NONE and documented unobserved installed-record ABA semantics
are consistent with the corrected signature and updated policy fixtures.

Token initialization precedes weak registration, with observer publication
last, under source_transition inside source_setup. Existing interrupt
protection covers that commit. Allocation failure before publication
cannot authorize the previously installed different record. Setup and
command_open wrapper work remain within the existing accounting seams.
No new dependency/import is introduced by the corrected representation.

Core through reject_open, public defaults, first-cause/cleanup/drain paths,
HH caller and HH chunk fixture are byte-identical to approved source001.
The old QUse fixture prefix is unchanged; only the added policy tests
adapt to generated-owner identity. Added lines satisfy whitespace/width
rules. The six bare probe checks cover identity, delegation, copied fields,
ABA and collection. The 76 frontend/HH checks plus six bare checks remain
unrun. No native/profile, inventory, generator or qualification was run
by this review; actual bootstrap compilation and execution remain pending.
