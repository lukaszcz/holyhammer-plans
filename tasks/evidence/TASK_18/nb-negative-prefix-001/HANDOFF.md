# NB exact negative prefixes

Final source16927dca49 vs selective6da seam8f300bac38; NB plus its existing
independent selftest only. Final corrected functional003 PASS1553=1498existing+55new, primitive0;
independent review PASS, no findings.

Each model projects its existing immutable weighted-negative cells and stores
the exact0.0 left-fold prefix at every boundary, once per exact recipe class.
Empty/attach both rebuild prefixes from current DF. Additional payload is
8*(distinct-class feature cells+classes) bytes, plus vector headers/outer
pointers; aliases share it. Existing model input bounds remain unchanged.

Ascending prepared query terms seek the first exact row match with monotone
binary lower bounds. Original missing terms accumulate in their original
order. At the first match, the untouched old merge starts with positive0,
that exact missing-query accumulator, and the stored negative prefix. A
no-match row uses its full stored negative fold. No prefix subtraction,
suffix reuse or floating reassociation occurs; no unused query-absent sum is
eagerly computed. All classes are still scored before pool/filter/top-sort.
Public numeric APIs, row/tie/order semantics and parallel shards are unchanged.

The independent frozen old merge reconstructs coefficients from batch oracle
counts/DF, then compares all five components with required BasisPackRealBig
bytes.54 queries cover prefix0/middle/end, no matches, empty rows, trailing
missing terms, duplicate/signed weights, huge values/infinities/NaNs; another
assertion checks row order/aliases/duplicate pools. Existing1498 checks remain.

Private harness001 failed before compilation because borrowed .uo dependency
basenames were treated as local targets; corrected only to absolute A paths.
002 compiled product, then failed compiling the test-only optional Basis
namePackReal64Big. Corrected to required availablePackRealBig, preserving
byte-level assertions and original source/log. No numerical failure or
performance claim. Final1553 run closed0; all9 declared pins unchanged, lane released.
Retained validation/raw, stage-003 textinputs and PATHMAP resolve old paths.
