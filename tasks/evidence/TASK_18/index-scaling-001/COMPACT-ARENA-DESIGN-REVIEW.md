# Compact decoder arena architecture review

Status: PRINCIPLED focused representation repair. Frozen implementation and
actual retained-M decoding remain required; no cap or semantic change is
approved by this architecture review.

Actual M accounting proves raw parse crosses scratch before materializer.
Wire-backed raw atom-reference spans remove duplicated numeric reference
vectors, while retaining numeric feature vectors. A private OwnedRefs versus
WireRefs view can support existing count/sub/iteration operations and the
serializer without changing atom IDs, ordering, physical grammar or output
bytes. Parsing must still consume and validate every count, bounds/reference
and strict-order condition up front. The immutable owner wire must remain
owned by the arena throughout every view use.

Replacing parsed fixed-shape term records with an indexed offset table is
also sound. Parse each term once to check tag, fixed fields, atom/type bounds
and backward term references before publishing the arena. Allocate the known
offset table directly after its count precharge; carrying forward the old
56*n list/reversal staging would defeat much of the peak saving. Later get
operations may reconstruct only the checked fixed-shape value, with metered
read work and scoped transient reservation. In recursive callers that value
can remain live while children run, so its charge cannot be released at get
return or before the caller stops borrowing it. Avoid eager conversions back
to a complete typed vector in layout, materializer or certificate adapters.

These views must remain private representations of one already checked
arena, with no wire-selectable certificate, cross-owner ID authority or
unmetered entry point. Existing uniqueness, first-use/postorder, binder,
canonical/hypothesis/type/live-symbol and logical quota validation must use
the views with their existing exact equality and work accounting. The rich
semantic recipe graph remains a separately admitted later representation;
wire views do not constitute certificates.

The compact scalar marks and sentinel caches are semantically justified as
recorded in MATERIALIZER-MEMORY-DESIGN-REVIEW.md. All array headers must be
precharged; the shared per-root epoch behavior, output/depth/work checks and
wide-parent temporary reservations remain intact. No arbitrary smaller
charge is justified without the corresponding removed allocation.

Allocating the known mandatory owner arrays before optional symbol caching,
after the explicit current-context guard, fixes their current reservation
order. One remaining peak condition needs evidence or implementation support:
the present optional_cells symbol cache keeps 32*(types+terms) charged when
it fits, with no later eviction path. Reordering fixed arrays alone does not
prove room for later per-goal field/node temporaries. Check actual-M later
highwater, or let mandatory reservation release this optional cache before
claiming it cannot monopolize scratch. Exact uncached validation must remain
the fallback.

The required source scope is these two private arena views, their existing
callers/serializer seam, scalar caches and the owner allocation order. The
unchanged retained005 M bytes can supply the next actual decoder check; no
corpus regeneration, producer rebuild per iteration or whole parser platform
is needed. This review made no product edit or native run.

Root's follow-up decision closes the optional-cache architecture condition:
retain SymbolCertificate semantics, but put the array behind an evictable
reference registered with the existing meter. A miss must recheck capacity
after activation, because activation can evict; hits keep their existing
fences. Drop every old array reference before releasing its charge. A private
proof-scope close clears storage and unregisters the callback before an owner
is no longer needed, avoiding retained prior-owner arrays.

Root also chose a fixed per-arena term-view transient reservation of
64*(min(termcount,4096)+2), avoiding reservation in get/hash/equality. Source
review must substantiate simultaneous getter-value lifetime: term traversal
accepts d<=4096 from root0, hence potentially4097 active term levels. The +2
allowance must cover that inclusive bound and any additional operand shape;
two-operand comparisons disjoint from recursive traversal need only their
own two-value maximum. This is a source-proof detail, not approval to remove
the existing depth check. Actual-M aggregate highwater remains required.
