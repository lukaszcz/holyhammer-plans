# Retained registration source001 and helper002 review

CHANGES REQUIRED: two root-confirmed fixture defects; product helper002 is
approved within this standalone scope. No additional product issue found.

Source00157aaeb75bbcf6b2770cd197609200a5cef137cc64eb63639a764a987716851ad,
helper0028f3d63f54a11313331daefc514e0f8f58658fca3c182df6331395c706a994050.
All source/helper file pins read back; full product e821d583 matches helper002
byte-exactly. Original352 selftest body remains exact before its final end.

Helper002 closes both prior findings. Optional admission, capture and release
are inside no_interrupts; initialization/replay restore caller attributes.
Any action/getter/init exception unwinds before protected release. Array.array
and ID bounds preserve charged8N+288 storage without optional-only extra
index fuel; mandatory admission debits and remaining actual comparison charges
are unchanged. Literal V1 path, source-ID domain, checked raw-row alignment,
first-success-only marking and singleton registration remain sound.

1. RetainedFixture.mode's single ID->text map spans multiple decoded owners.
   Binding IDs restart per owner, so legitimate ID0=b then ID0=a falsely marks
   the two-owner fixture invalid. Reset correspondence at each actual helper
   owner scope; keep accumulated validity strict and retain both owners.
2. retained_bytes sums payload across two owners but test_lookup_limits is a
   per-owner bound. aggregate-1 can fit every owner; active-stage hooks also
   reset the temporary limit after the first owner. Keep multi-owner semantic
   coverage but use a dedicated single-owner wire/baseline for exact and−1
   quota assertions. Do not weaken the expected rejection or compare only
   successful states. Root independently validated both defects.

The remaining unit controls exercise actual dictionary comparisons/calls,
312-byte exact admission and311/0 fallback, same-phase first registration
Fail/IRQ retry before marking, escaping getter cleanup, public full-state/
retained-wire/pure/inactive/alias/provenance parity, literal V1 behavior and
fixed restore-debit traces. Public abort probes test first-cause propagation
and fresh retry. Corrected fixtures must be re-reviewed before native357.
No native execution or product/source mutation was performed by this review.
