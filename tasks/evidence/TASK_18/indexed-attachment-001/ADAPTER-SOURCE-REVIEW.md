# Indexed attachment component source review

Verdict: APPROVED for Norm's six-file handoff, no open component finding.
This does not approve the separate D004 dependency's publication boundary.
That D finding and its correction/tests must close before final integration.

Reviewed coherent SOURCE005c5551ea62734b683098cba407619847e6c5ac7eb82d5f412fd40636f97869b46,
reusing the shared NB core review and exact source003 own implementation.
Own NB.sig/NB.sml/NBData.sml are byte-identical between those snapshots.
HANDOFFc711d19198aec9e920fdd801413808b9f4d0913df6d06ec0d6293ab7e9d094a6
and patch90d1ce2c45824c343c95cd8c9fca72d9dd90f26d8c0ae099a2c958b7abdfdb37
contain exactly NB signature/body, NBData body, captured-test runner/selftest
and the finite Holmake prerequisites. All six base hashes were checked
against d13cb4c6 and all six tested hashes against the consumed snapshot.
Counts' D/sig, unchanged Feature/HH/authority and old NBData reference are
not this handoff. Resolved HH AGENTS052e60f was reused/read in this review.

The one attach_frontend/internal engine retains existing document union,
DF/proof correction, complete-premise eligibility before purity filtering,
full fact IDs versus candidate slots, deduplication, numeric construction
and scoring. The ordinary empty guard and serial document/count translation
stages remain; proof fields are translated lazily at the original demands.
The explicit outer polymorphic binder corrects the earlier compile-only
failure without introducing another algorithm. Int parity adapters reject
negative demanded IDs while leaving inactive/irrelevant fields untouched.

NBData's opaque-key comparator preserves NB's length-first then byte order;
literal Text uses the original resolver at actual demand, without asking D
for a binding first. Checked keys use only the matched owner evidence and
library's exact name/winning-theorem pointer. Candidate fact IDs stay distinct
from alias slots. Saved-document baseline identity additionally compares the
original raw feature strings; equal numeric hashes alone cannot merge it.
The library retains requested theorem semantics separately from actual
captured winners. with_reserved shares the same immutable index/domains.

The local receipt binds library, context, snapshot/generation and exact
baseline domain sizes, with D current fences before/after construction.
Initial unsupported/stale views and denied workspace use the ordinary path
before adapter callbacks. After admission exceptions propagate; no partial
fallback/replay occurs. The returned Model contains existing baseline and
materialized numeric arrays/rows, not the temporary mapper/view/fold closures.

Checked IntInf workspace calculation precedes variable view/map allocation:
320D+192O+384P+2048(Hp+Hd+1)+131072. The map allowance covers known/unknown
fact and document maps including path-copy overlap; wrappers cover source
pairs/lists, output records and count-fold closures, while key/premise strings
or opaque keys and numeric feature data are borrowed. Fixed padding covers
receipt/factory closures, two bounded raw feature lists and equality frontier.
The view's prepaid fixed entry covers the incoming action/size record before
admission; D releases only after the entire adapter callee unwinds. Permanent
library tuple/winner/raw-input getter metadata belongs to that library's
existing bounded model preparation, not a newly released codec allocation.
The D-source M feasibility arithmetic was checked separately; no measured
admission or speed claim is inferred here.

Fixtures meaningfully exercise old44 plus metadata3 and actual view4: winning
versus equal-goal theorem pointers, fact/slot aliases, genuine raw-hash
collision, reserved context reuse, overflow/negative fee guards, actual cold
Checked model before render, mixed Text no-force, repeated ordinary reference
views, pre-effect denial, Interrupt unwind/retry and final namespace ABA.
They retain the original oracle and predicates. The one failure-only label
wrapper computes each original operation once; the added repeated oracle
comparisons strengthen the existing mixed check. Private exact Feature and
authority aliases are test consumption mechanisms, not a normal-module/HH
coverage claim. Final normal workflow and D complete/restart gates remain.
