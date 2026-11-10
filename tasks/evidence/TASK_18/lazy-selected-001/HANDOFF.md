Source-only4f49265f1736 vs exact323 D seam19b38dca5d7c.
The original List.concat/List.mapPartial/map expression moved unchanged
inside generic_active. It has no callbacks, mutation, reads outside rows
or admission arithmetic. The same foldl insert_active receives exactly the
same row/origin order whenever fallback runs, at most once. Bulk success
no longer constructs unused observation tuples/list spines. No policy,
quota, callback, numeric or schema change; no speedclaim.

h4pedant/strict80/diffcheck pass. NO native test run for this patch.
Independentreview then next_diagnostic applies it BEFORE the single final
combined type-ID codec batch, whose actual receipt is required for closure.
WT/branch task18-lazy-selected retained until final combinedA integration.
