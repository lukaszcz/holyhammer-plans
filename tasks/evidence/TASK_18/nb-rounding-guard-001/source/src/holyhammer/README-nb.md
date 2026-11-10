# In-memory NB selection

`holyHammer.nb` uses the compact ordinary kNN candidate population. Public
`holyHammer.mash` uses the full ordered captured binding population, including
same-sequent aliases, for both its NB baseline and kNN leg. Each model is
constructed only when requested. Calling `nb_set_delta` builds a new compact
NB model over its immutable library, then publishes the state and model
together; MaSh projects that state onto its own unchanged full baseline.
The caller owns the persistence path and serializes file access, learning
operations, HOL/namespace mutation, capture, selection and publication. See
[verified observations and explicit persistence](README-observations.md)
for foreground observation and `hh_learning_load`/`hh_learning_save` controls.
No learning worker is retained.

Candidates retain the admission order and have one 1,000-use self prior.
Explicit supplied-data calls preserve their supplied candidate order and
validate the supplied integer features against their captured theorems.
Distinct qualified bindings retain distinct candidates, including aliases.
An eligible non-definition source proof has a complete set of at most 20 raw
dependencies; every dependency must resolve before pure-logic targets are
removed. Each distinct proof contributes once per distinct admitted target.
Baseline proof premises must match admitted saved identities exactly. For
learning-only observations, an exact admitted identity is preferred; a
nonadmitted captured premise may project to an admitted candidate with the
same structural goal. This projection does not change the identity of a
document or its original proof key. Documents
are the exact union of baseline and compatible learned documents, including
saved subject identity or anonymous identity, schema, context and raw feature
set. Thus a saved subject and an anonymous subject with the same statement
remain distinct. Hash collisions do not merge document identities.
N counts distinct active documents, including empty ones, and DF counts each
document containing a numeric feature once. A complete proof key is its
document plus its distinct original saved-premise identities. Duplicate
witnesses do not add uses; distinct complete premise sets do, even when alias
projection gives the same admitted targets. Unknown pool names do not receive
an NB score.

For a candidate with total uses T and count C(f), document population N,
frequency DF(f), query weight w(f), and query set Q, the intended terms are:

```
I(f) = ln(N) - ln(DF(f))
P(f) = ln(5*C(f)/T)
L(f) = ln(1 - (C(f)-1)/T)
score = 30*ln(T) + sum(Q intersect C, w*I*P)
        + sum(Q minus C, w*I*(-18))
        + 0.2*sum(C minus Q, I*L)
```

Unknown query features are ignored. Repeated query weights are summed in
input order; a zero sum remains present. Production uses the legacy positive, absent and negative accumulation order
and preserves its score-only Listsort tie behavior, including rounding ties.
Per-feature traversal is ascending. Exact ranking behavior is
tested separately from a small independent formula/count oracle. MaSh combines
the NB and ordinary kNN rankings with their established steep weights,
normalization and unknown-fact handling. It merges by alpha-equivalent
conclusion, expands one level of admitted dependencies, then excludes induction
facts and takes the requested number. `nb` exposes the NB ranking separately.

For a requested count n, MaSh first asks each raw leg for
`depth = 2 * (n * 51 div 50) + 25` names. Both legs have weight 0.5; rank r
has steep weight `0.62 ^ (ln(r+1) / ln(2))`. The blend normalizes each
channel by its selected-score mean, sums its weighted contributions, applies
`ceil(1e8 * sum) div participating_channels`, and breaks ties in reverse
first-insertion order. The following merge has chained, proximity and learner
weights 0.9, 0.4 and 0.1; proximity considers the first 100 pool names, and
its rank r weight is `1.3 ^ (15.5 - 0.2*r) + 15`. Unknown names abstain in
the learner channel, and equivalent conclusions share a merge identity.
Dependency expansion retains first name occurrence and uses only admitted
names. The final 51/50 over-request is filtered for induction facts before
truncation.

Projection reuses baseline counts and logs. Active evidence is recontextualized
to the captured library when needed; matching immutable contexts need no
rebuild. Accumulated sparse counts are merged by admitted target, then exact
per-proof corrections handle unresolved premises, overlapping aliases and
baseline proof duplicates. Numeric construction may use bounded synchronous
shards; each started task is joined before success or failure is returned.

Each distinct recipe class stores exact left-fold prefixes of its current-DF
weighted negative cells. When the observed build and scoring rounding modes
agree, queries resume the original merge at the first matching feature;
no-match rows use the full left fold. Otherwise the original merge starts
from zero. Aliases in the same class share prefixes, and attachment rebuilds
them for the current DF. Storage adds one real per class feature plus one
real and one optional rounding-mode tag per class, plus vector headers.

`nb_initialize` accepts an acquisition callback. The caller prepares all
HOL-derived data first; numeric baseline compilation may then run in a joined
worker while the caller acquires evidence. The callback must not mutate HOL,
the namespace or selector caches, or retain background work. The caller must
also serialize external HOL mutation. Context and namespace are rechecked and
the completed model is attached before the new capture is published.

`mash_initialize` synchronously captures the complete public binding inventory,
acquires verified evidence through its callback, and publishes the full MaSh
baseline and attached model together after freshness checks. It does not build
the compact NB model or MePo. Reinitializing an unchanged capture retains the
same baseline; NB and MaSh share a compatible context descriptor when switching
methods. The fallback legacy service trained its no-generation model on the
full pool but treated some incomplete dependency lists as complete. This path
retains the adopted complete-evidence and original-count eligibility rules;
it does not claim parity with the legacy retained-generation model.

For large public pools, MaSh computes the numeric NB leg in joined bounded
shards while the caller computes kNN. Goal extraction and theorem operations
stay on the caller; all started numeric tasks finish before return or failure.
The existing kNN timing counters are nontransactional elapsed-work diagnostics:
they may include a kNN attempt even if the concurrent NB leg later fails.
