The frozen result field `peak_temporary_above_retained` is the global parser
peak minus the final retained charge: 4,718,686 - 4,669,462 = 49,224 bytes.
It is not the maximum transient allocation during parsing or within a phase.
The original script and result are preserved unchanged.

The terms phase establishes a new recorded peak of 3,287,710 bytes and ends
with 2,301,694 bytes retained. Its peak-minus-postphase-retained difference is
986,016 bytes, matching the explicit `48 * 20,542` temporary table-list
reservation released by `many`. This is the largest such phase-local
difference directly supported by the recorded table snapshots. It does not
claim a maximum physical heap allocation or a complete transient trace.

The exact global peak (4,718,686), final retained charge (4,669,462), counts,
and parse-only scope remain valid. Later preparation/certificate allocations
and actual Poly/ML heap residency are outside those figures.
