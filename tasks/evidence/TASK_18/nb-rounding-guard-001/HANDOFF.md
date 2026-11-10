# NB rounding-mode guard

Final source ae243892d0 vs selective d670 seam9e438cbc79; production bytes
are tested eba9303b65, followed only by token-identical oracle line wraps. No D change.
Every projection shard observes its actual optional IEEE mode; classes retain
that tag alongside prefixes. Query products are still prepared on the caller.
Both numeric scoring ranges observe their own actual mode once after entry;
scalar parts observe the caller. Prefix seek requires two known equal modes,
otherwise the unchanged old merge starts at zero. Getter failure disables
prefixes (Interrupt propagates); product never changes mode or restricts API.
An extra optional mode tag/class is shared by aliases; docs account for it.

The unchanged1553 suite plus4mode groups completed001 primitive0/1557OK.
The test-only old query/getter is frozen from8f300bac38 and operates on actual
built cells, avoiding assumptions about worker coefficient/projection modes.
002 is a5-mode-group-only followup, primitive0, which also compares
the exact unguarded d670 query and requires a finite divergent witness.
It reuses1553 from001; unique coverage is1553+5=1558, never1557+5.
Both scorer copies change only private names; no production API exports them.
The private staged signature and short selftest expose them only for tests.
Mode setters exist only in selftests and restore on failures under masking.
No performance/qualification/profile/runtime-inventory claim.

Final002 finite witness: NB_ROUNDING_WITNESS finite=true name=a old_negative=C0109FA957E45DE3 unguarded_negative=C0109FA957E45DE2
001/002raw,15+15frozeninputs,pre-style originals and tiny stages are retained.
Unique1553+5=1558; no whole-suite rerun. Static line wraps close review style
finding without changing tokens or requiring native rerun.
