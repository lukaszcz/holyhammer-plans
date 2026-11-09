# Compact checked identities and indexed attachment

Decision: implement one internal identity algebra and one admission/scoring
engine. M017 passes semantics but its 16.885 s charged cold result leaves
about 5.745 s above the current reference feasibility ceiling. This design
targets eager identity construction; it establishes no expected speedup.
The plan's numerical gates and public persistence semantics remain unchanged.

## Identity representation

Keep ordinary text identities and add owner-scoped checked V2 identities
inside the opaque delta representation. Document keys, saved subjects,
observation keys/premises and their maps use this single abstraction.
Compatibility, schema, names and provenance remain strings. Central exact
comparison, framed length and rendering operations replace direct string
operations. Existing public signatures continue to accept/return strings.
The same admission, provenance, quota, document and count rules serve both
representations. Do not add a second State or replay engine.

Checked identities retain immutable original-owner recipes and exact length
information. Exact virtual framed-byte cursors can compare without creating
whole goal/binding/document strings. They must reproduce decimal framing,
root-local postorder IDs and lexical bytes, with the existing bounded scan
policy. Hashes, source-ID order, kernel equality and length order are not
substitutes for canonical byte equality/order. Same-owner identity shortcuts
require the checked table's exact injectivity evidence.

After publication comparison/rendering depend only on original immutable
owner data, even when the ambient Context changes. Live authority/currentness
guards remain separate. A deferred renderer constructs already validated
bytes; it performs no postponed compatibility, theorem, canonicality or
load-required resource validation. Preserve bounded cancellation and retry.
Ordinary pure operations may overlap outside codec calls. Protect reusable
cursor workspace with an owner-local lock and exception-safe cleanup.
Cross-owner comparison must not nest owner locks: a conservative fallback
renders one checked key, releases that lock, then compares with the other
owner's virtual key. Workspace admission locks must not cover resolver
callbacks that can themselves compare identities.
Wire-backed term reads distinguish semantic validation from exact virtual
comparison by purpose. One immutable getter implementation supplies a semantic
view charged to the original owner work counter and a cursor view charged to
the current operation's ambient comparison guard. Validation, layout, lengths,
matching and validation-node traversal retain their owner debits. Virtual byte
planning, comparison and emission use the cursor view, including outer stamp
lookups before publication. Eager Text comparisons did not repeat recipe
decoding work. No temporal phase switch, completed-load debit, cap increase or
validation bypass is required. All outer controls, stamps, projection and the
final public-load fence still finish before success.

## Mode and resource ownership

Initially restrict the compact path to one outer V2 owner, one exact current
compatibility/schema descriptor and supported checked key grammar. General
cases retain the text path. Choose the mode before admission, ID marks or
captured-fact memo effects. Optional room denial selects the text path;
once compact work starts, errors abort without partial replay.

Parse/layout and exact length planning stay eager. Before compact side
effects, charge its complete retained arena/view/key/cursor/local-ID/match
metadata and peak overlap to the same 32 MiB meter. Old workspace may be
released only after actual aliases/callees unwind. Retaining parsed data or
mutable traversal workspace is not a semantic-data exemption. Prefer compact
bounded ordinal storage; prove that the intended workload can enter this
path from the actual ownership calculation, not by lowering a fee blindly.
No limit increases, unbounded caches or global selector state.

Canonical order/uniqueness, control-atom collisions, lengths, payload/source/
expanded/depth/work bounds, authority, exact theorem matching, provenance,
stamps and rebind collisions must finish before public load success. Preserve
mandatory admission and incidence callback positions. Removed incidental
construction work follows the already adopted operational-meter policy;
do not invent artificial work or weaken semantic quotas.

Exact checked theorem-match receipts may leave captured statement/identity
Susps cold instead of adopting rendered strings. Their scope, Context,
generation, namespace, authority and final publication fences remain intact.

## Delta-to-NB handoff

D owns opaque identities, exact comparison, validated projection views and
match receipts. D does not import NB or know library numeric IDs. NBData maps
the view into the exact library identity domains, under an opaque receipt
bound to Context/generation/library. Agree the narrow interface before code.

Parameterize the existing NB attachment proof frontend by identity comparison
and fact/document translation. Instantiate the existing string path with its
original lazy resolver/demand order, and an indexed path with certified ints.
Share document union, proof eligibility/deduplication, supplied-count
corrections, sparse merging and floating-point compilation. No second model
or attachment algorithm.

NB's existing proof comparator orders length before bytes. Use the pure
identity size accessor followed by lexical identity comparison to retain that
order without rendering. Preserve lazy fact/document translation at the old
demand points; eagerly resolving mixed Text keys may change first failure.
The pure literal accessor distinguishes original Text from Checked keys so
Text follows the original library resolver before any D metadata force.
An O(1) view-size record supplies exact state counts for workspace admission;
list wrappers and variable maps are constructed only inside that admission.

NBData's transient identity maps and receipt workspace also need ownership.
The view workspace helper optionally reserves their proved complete peak in
the same retained owner meter before callbacks. Denial uses ordinary
attachment before effects. Release after the callee unwinds on every exit;
no transient mapper/resolver may escape into the numeric model. Size bounds
use checked arithmetic and include construction frontiers. The helper is an
internal trusted-caller seam, not a separate budget or model cache.

Fact IDs differ from candidate slots; preserve aliases and complete-premise
resolution before purity filtering. A saved document matches a baseline
document only with exact compatibility/schema, matched saved binding and raw
feature-string-set equality. Equal numeric features do not prove identity.
Anonymous/unknown identities get distinct exact local IDs outside baseline
bounds. Account for ordinary updates/recontext as well as initial restore;
avoid forcing all old strings merely because a new Text identity is added.
Uncertified cases retain ordinary behavior.

Before first ranking the numeric model is complete. Ranking performs no
deferred restore validation, IO or hidden materialization of all identities.
Explicit public string views/save/update may render required identity bytes
from their immutable checked recipes, within the existing bounds.

## Verification and implementation order

Two independent worktrees: D identity/codec/receipts, and NB/NBData indexed
frontend. Agree a concise typed interface first. Independent review covers
the design and every implementation; fix every valid finding. Use developer
compile/test loops for narrow fixtures without repeated pre-launch approval.
Freeze and review the final source and passing execution before integration.

Reuse existing codec/setup/attachment oracles. Cover Text/virtual equality and
order in both directions, all recipe constructors/shared roots, framing and
collisions, exact boundary/fallback/ownership cleanup, interruption/retry,
stale/currentness receipts, public views/save/restart/update/recontext, aliases,
pure premises, raw-feature hash collisions and indexed/string score parity.
Check final user workflow and normal006 at the affected milestone. Then use
one frozen ordinary M diagnostic and the unchanged full acceptance protocol.
No new profiling, workload generation, qualification framework or unchanged
failed timing resampling is authorized by this design.
