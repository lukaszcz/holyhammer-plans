# Reference compatibility assessment (2026-11-04)

This is an evidence assessment, not a qualification or performance result.
The current-context rule and remaining gates are in the adopted
[population amendment](../../POPULATION_AMENDMENT.md).

The [candidate current-context run](composite-direct-owner-candidate-003/COMPLETED.json)
completed cleanly. Its full 27,672 admitted-row reference and direct audits
are byte-identical (SHA256
`3aa15732a211f4a0882c4012209de2d930aa9caab662ac90ffa3d8650223a92c`),
with matching actual goal/count rankings and dependency expansions. Full raw
and admitted exports for both natural contexts remain in
`population-work-current-{develop,candidate}-001/qualification/`. The old
cross-version replay failed on the unavailable `list$list_bnd` binding and
remains retained in `composite-direct-owner-candidate-002/`.

Both staged `Reference.sml` sources have SHA256
`148ad16df78b2b60c0f74b4093a8479322bc05dc7b689604195564bd0f892b6a`;
`mlNearestNeighbor.sml` and `mlThmData.sml` source hashes also match across
runtimes. `mlFeature`, DB and Context source/semantics differ. For 262 of
264 fixed witness records with identical structural inputs, ordered raw and
hashed features matched. Two theorem bindings differed structurally; the
[strict witness report](extractor-witness-compare-001/REPORT.json) retained
its nonzero status. This is bounded evidence, not universal equivalence.

For the same 256 fixed feature rows, the
[compatibility comparison](reference-compatibility-comparison-001/REPORT.json)
recorded identical TF-IDF frequencies and weights, neighbor names and the
synthetic tie test, but 27 dependency sequences and 23 expanded rankings
changed. Of those 27 theorem names, 25 have identical structural witnesses;
the remaining two are the changed bindings noted above. The two clean
[develop](dependency-trace-owner-develop-001/EXIT.json) and
[candidate](dependency-trace-owner-candidate-001/EXIT.json) trace owners
captured ordered theorem tag IDs, actual dependency selections and ordered DB
inventories. All 27 raw ID sequences differ across runtimes. Numeric IDs are
runtime-local and cannot by themselves establish cross-runtime semantic
identity. Each arm's recorded selected names were checked against its actual
`validdep_of_thmid` and ordered inventory. Equal theorem sequents alone do not
make theorem tags or DB mappings identical.

A separate [fixed-input dependency model](fixed-dependency-model-compare-001/)
completed in both runtimes with identical output. It uses a source-derived,
test-only resolver with synthetic identical inputs; it is supplemental, not
proof that the live runtime contexts are equivalent. Preserve the natural
comparison failure and all raw observations; do not claim cross-version
expanded-dependency equality.

The current-context result is strong scoped evidence, but does not by itself
establish the amendment's complete reference-compatibility gate. Independent
review must assess the trace and fixed model, changed DB/Context behavior under
the declared serialized context, freshness/missing/nonancestor and real-alias
checks, and source-backed setup/frequency/order/tie invariants. Full loader
and dynamic-read scope, four-method dispatch, states, timing/resource/noise
and performance gates remain separate. The independent
[representativeness review](current-representativeness-review-001/REVIEW.md)
accepts the declared serialized kNN workload within its stated limits. Tests
must retain the complete current population and fixed timing boundaries;
observed failures must not be used to tune workload inputs.
