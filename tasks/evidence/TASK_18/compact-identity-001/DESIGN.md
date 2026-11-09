# Checked identities and indexed attachment

Decision: retain one internal identity algebra and one admission/scoring
engine, with checked receipts backed by their actual canonical identity
strings. The historical coarse probe isolated 4.406 s spent constructing
16,742 complete keys through the virtual emitter. The current bounded repair
reuses the existing materializer and direct goal buffer, then performs logical
size/control comparisons on those complete strings without a virtual cursor.
This repair passed independent review and is integrated privately as
`340abfba5c`. Combined workflow and performance acceptance remain pending. The
plan's numerical gates and public persistence semantics remain unchanged.
Earlier virtual-only designs and their measured results remain in history.

## Identity representation

Keep TextIdentity(string) and CheckedIdentity(owner,int) inside the opaque
delta representation. A checked owner's immutable string vector contains
exactly its complete binding/document semantic identities. These are the
identity values used by the State, not a second cache of retained virtual
keys. During the logical-size pass, the existing materializer renders and
validates each binding/document once before exact control-key comparison.
Checked owners adopt those cached complete strings without a second output
debit. Temporary goal/subject outputs are not published. Existing public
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

Charge the complete parsed arena, materializer, key/fact metadata and
attachment workspace to the same 32 MiB pool. Actual semantic identity bytes
remain subject to the existing cumulative expanded/output/source and state
bounds. The existing materializer's temporary canonical outputs retain their
original cumulative output accounting; its cache closes before publication.
No new cache exemption is introduced. Parsed graph/index metadata and mutable
traversal or resolver arrays have no semantic-data exemption.

Reserve the new text-vector pointer/header fee, 32+8*(bindings+documents),
explicitly before construction and include it in compact preflight. Keep it
separate from the existing 8192-byte factory allowance and row inventory.
Do not pretend it fits an already assigned 256-byte-per-key peak. The final
row retention remains 56 bytes per key plus 24 per binding; the separately
reserved text-vector fee survives exactly once. There are no limit increases
or unbounded caches.

Both modes use the existing logical_size pass: construct and validate each
complete key once, then use exact budgeted canonical-string comparisons for
logical size and control collisions. There is no temporary virtual cursor.
An explicit checked-mode receipt owns the factory fee. The materializer stays
charged through checked_rows validation/certification; close it after those
callees unwind and before replay or outer stamp lookups. Semantic validation
reads keep their work debits; no temporal phase switch is introduced.

Admission uses the actual changed lifetimes. With current scratch already
including materializer storage, let F be factory plus text-vector fees,
P controls/planning peak and R checked-row peak. Conservatively require
F+max(P,R+P) to fit remaining room. Remove only storage that no longer exists;
never subtract materializer or row storage while it is live. The memo's
validated-only control marker cannot be returned as canonical text. Mask storage clearing
and fee refund as one idempotent close transition.

Neutral reachability retains only the type IDs its arity checks consume. It
still traverses and checks every node, with unchanged marks, references, depth,
work and retained type order. Scope, hypothesis ordering and live full-node
validation remain unchanged. Full-render node/planning maxima still bound
later validation; smaller neutral lists do not shrink that reservation.

After the materializer closes, only complete semantic strings remain.
Owner closures must retain actual strings and only required receipt
metadata, never a virtual renderer or its traversal arrays. Remaining proof
callbacks use only their currentness fence. Keep parsed metadata charges
conservative while atoms, bindings, documents or borrowed wire refs remain
reachable. Do not release the whole arena merely because traversal ended.
Failure cleanup releases separately owned fees exactly once, after aliases
and callees unwind, including exceptions and queued interruption.

The identity-preserving checked table also proves strict observation-key
order. An optional same-pool builder may filter that row stream into ordered
source-key pairs and construct the same map directly. Its transient list,
extra nodes and frontier are charged before allocation; denial uses the old
fold before effects. Generic, mixed-descriptor and rebound-alias paths keep
the ordinary fold. This reuses a validated order witness, never numeric-ID
order. Release temporary fees after unwind, including failure and queued IRQ.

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
worktrees after durable readback retention. Use bounded diagnostics only to
resolve an identified uncertainty; never retry an unchanged failed timing
sample. Complete the required normal-runtime workflow and full fresh-reference
engineering protocol after the reviewed repair batch. Reuse the fixed corpus,
independent oracles, ordinary module route and existing runners. No extra activation probes or repeated
source inventories. Full engineering and final public workflow gates remain
required; a feasibility result alone cannot complete TASK18.
