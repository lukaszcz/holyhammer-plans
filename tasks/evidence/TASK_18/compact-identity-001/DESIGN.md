# Checked identities and indexed attachment

Decision: retain one internal identity algebra and one admission/scoring
engine, with checked receipts backed by their actual canonical identity
strings. M019 passes semantics but takes 17.006 s to restore and 22.937 s
charged cold. Repeated unequal virtual-key planning remains expensive.
The representation change below has no performance acceptance yet. The
plan's numerical gates and public persistence semantics remain unchanged.
Earlier virtual-only designs and their measured results remain in history.

## Identity representation

Keep TextIdentity(string) and CheckedIdentity(owner,int) inside the opaque
delta representation. A checked owner's immutable string vector contains
exactly its complete binding/document semantic identities. These are the
identity values used by the State, not a second cache of retained virtual
keys. Emit each complete key once before publication; do not retain cached
goal strings or intermediate subject/feature encodings. Existing public
string signatures and exact canonical bytes remain unchanged.

Owner length/text/comparison operations read those actual strings. Preserve
same-owner, same-index reflexivity; all unequal and cross-owner comparisons
use exact canonical string order. Numeric IDs, hashes, source order and
kernel equality never substitute for canonical byte equality or ordering.
Indexed binding/theorem/saved-document receipts remain independent of string
comparison. Their Context, generation, namespace and authority fences stay
intact, and captured statement/identity Susps may remain cold.

All parse/layout, root-local postorder canonicality, control collisions,
ordering/uniqueness, payload/source/expanded/depth/work limits, authority,
theorem matching, provenance, stamps and final publication checks finish
before successful load. Construction of each semantic identity obeys the
existing output/expanded limits before allocation. No work cap is reset,
enlarged or bypassed. Ranking receives a complete numeric model and performs
no restore validation, storage access or hidden identity construction.

After publication pure views and comparisons depend on original immutable
values, including after ambient Context changes. Live projection receipts
have separate currentness checks. String operations need no shared cursor
lock or nested owner locks. Ordinary updates/recontext preserve the same
identity algebra and admission engine.

## Workspace and lifetime

The checked path remains optional and initially restricted to one outer V2
owner, one exact current compatibility/schema descriptor and supported key
grammar. Unsupported cases or initial optional-room denial use the existing
Text path before side effects. Errors after checked construction begins abort
without partial replay or captured-fact publication.

Charge the complete parsed arena, temporary cursor, key/fact metadata and
attachment workspace to the same 32 MiB pool. Actual semantic identity bytes
remain subject to the existing cumulative expanded/output/source and state
bounds. Parsed graph data, helper strings and mutable work arrays have no
semantic-data exemption.

Reserve the new text-vector pointer/header fee, 32+8*(bindings+documents),
explicitly before construction and include it in compact preflight. Keep it
separate from the existing 8192-byte factory allowance and row inventory.
Do not pretend it fits an already assigned 256-byte-per-key peak. The final
row retention remains 56 bytes per key plus 24 per binding; the separately
reserved text-vector fee survives exactly once. There are no limit increases
or unbounded caches.

The virtual cursor remains temporary validation/construction machinery.
Semantic validation term reads debit original owner work; cursor reads use
the current comparison guard through a separate accessor over the same wire.
Validation-node traversal retains its semantic accessor. No temporal phase
switch is needed.

Keep cursor workspace charged through every checked_rows validation callee.
After that callee unwinds, close the cursor before replay and outer stamp
lookups. Owner closures must retain actual strings and only required receipt
metadata, never a virtual renderer or its traversal arrays. Remaining proof
callbacks use only their currentness fence. Keep parsed metadata charges
conservative while atoms, bindings, documents or borrowed wire refs remain
reachable. Do not release the whole arena merely because traversal ended.
Failure cleanup releases separately owned fees exactly once, after aliases
and callees unwind, including exceptions and queued interruption.

## Delta-to-NB handoff

D owns opaque identities, exact comparison, validated projection views and
match receipts. It imports no NB implementation or library numeric IDs.
NBData maps that view into the exact library domains under a Context,
generation and library receipt. Ordinary Text follows the original lazy
library resolver before any D metadata forcing.

The existing NB attachment frontend is parameterized by identity comparison
and lazy fact/document translation. Both string and indexed instances share
document union, complete-premise resolution before purity filtering, proof
eligibility/deduplication, supplied-count corrections, sparse merging and
floating-point compilation. There is no second model or attachment cache.
NB's comparator remains length-first, then bytes. A pure literal accessor
returns only original Text; checked metadata is not inferred from hashes.

Fact IDs differ from candidate slots. Preserve aliases, pure premises and
anonymous/unknown exact identities. A saved document matches a baseline
only with exact compatibility/schema, matched saved binding and exact raw
feature-string sequence/set identity. Equal numeric feature hashes are
insufficient. Library metadata shares original maps/features and captured
winner pointers; requested equal-goal theorems do not replace the winner.

The view's O(1) sizes precede variable allocations. Reserve transient mapper
workspace in the same retained owner pool before callbacks; denial selects
ordinary attachment before effects. Admission locks cannot cover callbacks
that compare identities. No transient mapper/resolver escapes into the
numeric model. Release after the callee unwinds on every exit. An initially
stale view returns NONE; attachment consumes view_current at its receipt
boundaries. Pure operations after Context restoration remain supported.

## Verification and integration

Use independent implementation worktrees and independent source/execution
review. Resolve every valid finding. Developer compile/test loops need no
repeated prelaunch paperwork. Freeze consumed source while a harness runs,
then retain its raw exits, actual stage/source correspondence and coverage.

Reuse applicable existing codec, restart, setup and NB math evidence. New
coverage must establish single complete-key construction, real output-budget
exhaustion before emission, explicit metadata ownership, post-close pure
views, mixed Text/checked updates, failure/IRQ cleanup and restart. Batch
related ownership/lifetime edits before the affected full codec/restart and
attachment checks. Retain negative controls where they establish sensitivity.

Integrate only reviewed exact file deltas, commit and remove completed owned
worktrees after durable readback retention. Run a new ordinary fixed-M source
epoch after a meaningful source repair; never retry an unchanged failed
timing sample. Reuse the fixed corpus, independent oracles, ordinary module
route and existing diagnostic runner. No extra activation probes or repeated
source inventories. Full engineering and final public workflow gates remain
required; a feasibility result alone cannot complete TASK18.
