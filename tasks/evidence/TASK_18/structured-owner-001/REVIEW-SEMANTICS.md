# Independent semantic/compiler integration review

PASS within this review scope; no actionable semantic finding remains.
Reviewed commit `97d27c0a3d07cd06ca28446727829f9035851719` against selective
seam `4ba39dd4a247372806477be263527bfb84756360`. Exact four-file repair patch
SHA256 `3258dde8b204fefecfc5b62b4e6a4b413de0122062856c5691c05a9979cf8a5d`.
Product D SHA256 `87706c4d9d0276ae21ea5d452ee470a391b61cae7aa1116018ecc3a73575051a`.
This review covers compiler/cursor integration, semantic keys, validation,
publication and public attachment coverage. Admission/quota accounting is a
separate independent review. Reviewer ran no native process, profile,
benchmark, corpus walk or requalification.

The retained cursor fragment SHA1981656b... is an exact substring of the
final product. Its original grammar/stack proof and narrow lookup/raw-goal
factoring reviews in PACKED-CURSOR-REVIEW.md are reused unchanged. The
integration honors their trusted-reader boundary: only internally compiled,
fully checked immutable programs reach a published key owner. Transient
builder lookups are used only during logical-size validation and never
installed in final rendering/comparison closures.

The optional capture consumes the existing goal_walk postorder, local IDs,
field order and node body lengths. Header/hypothesis words and the seven
constructors Var/Oper/Free/Bound/Const/Apply/Abs match the legacy canonical
goal grammar. Child IDs come from the same complete generation, and the
existing epoch/local-ID checks remain before node emission. The packed
writer records each node only after its existing validation/emission action;
completion follows all original node, nodes-sequence, hypotheses and total
goal size/output checks. The writer verifies exact final word count and
freeze requires complete immutable programs. No untrusted packed parser or
new meaning for a wire field is introduced.

Unused goals are already INVALID input. check_layout is byte-identical to
the seam: current lines4341 and4363 allocate/mark every goal's used flag;
line4384 requires all flags in ua/ud/ut/um/ug/ub/uk to be true, otherwise
raising Fail "v2 unused table value". This covers atoms, descriptors, types,
terms, goals, bindings and documents. prepare_with invokes it at4700 before
creating the builder. Thus every admitted goal is reachable through a used
binding/document, whose validation logical_size traverses. Packed freeze
cannot turn a previously valid unused-goal wire into an Internal error.

logical_size_by preserves control marking, binding-before-document visits,
atom binary-search ordering and exact legacy size accumulation. Packed
validation runs before that key is compared or looked up. The original
per-goal/per-binding/per-document output and decimal step positions remain;
complete canonical values are virtually charged rather than rendered for
this path. Exact canonical byte comparisons derive ranks; neither local IDs,
Word values nor token identity substitute for lexical order between keys.
The extended existing64-entry comparison cache uses an immutable packed
scope/id only as its exact value handle, preserving bounded scope and
step/prefix debit rules. Text comparison remains the legacy wrapper.

packed_materialized replaces ALL goal/binding/document text getters with
pure immutable-program renderers. Certificate fallback therefore cannot
refill the old materializer string cache. Its retained validate/nodes/close
methods remain private to decoder validation; none are stored in the
published IdentityOwner. checked_identity_owner captures immutable packed
programs/atoms/descriptors/bindings/documents/lengths, rank values, exact
receipt facts and the existing current guard. Fact slots are copied and the
mutable array dropped before packed publication. The workspace factory
captures only a lock and scalar occupancy, not a decode meter, eviction
callback, materializer, arena getter or builder. The owner is returned only
after row validation, replay and sealing succeed; exception paths do not
publish partially compiled owners.

Same-owner comparisons retain exact rank ordering. Mixed text comparisons
use the packed canonical byte stream; the unchanged cross-owner bridge
renders one prevalidated key then invokes the other owner's compare_text.
Explicit text/save operations remain pure after materializer closure and
context invalidation; live-context operations keep their existing guards.
The packed owner intentionally retains immutable WireRefs backing strings,
as documented by the reused cursor review; no claim of their disappearance
is made. Multiowner and compatibility/schema-mismatch input keeps the existing eager
preparation path; ordinary recontext still uses the existing exact identity
boundary.

Actual frozen004 passes439 main assertions:433 existing plus six new. New
component oracles compare all seven constructors, raw goal/binding/document
bytes, ranks, prefix/binary/control collisions and logical size against the
unchanged materializer. The packed three-alias admission fixture checks
eager parity and cold memo behavior; tiny input exercises legitimate denial.
Twenty-seven compiler/directory/fact/quota fault/IRQ cuts retain clean retry.
The public hhNBData.attach fixture uses the same context, compares population,
counts, DF and ranks with independent ordinary/replay models, and raises on
any packed-text render: its actual PASS verifies the indexed numeric route.
Both strengthened save/restart children require actual packed admission and
pass four assertions with primitive exits0/DONE, retaining exact key/save
bytes across reload and context invalidation.

Earlier failed attempts remain preserved. In003 the433 existing checks and
two new byte/rank/logical oracles passed before the two-alias admission
expectation failed. Retained diagnostic003c actually reports names2:
chosen1/packedfalse/coldtrue and names3:chosen1/packedtrue/coldtrue. The004
correction uses that general three-alias fixture without changing product
or admission policy. Earlier sentinel/scope and diagnostic-load failures
are historical validation failures, not claimed successful coverage.

Independently verified exact committed patch bytes; all four frozen source
pins and retained copies plus four declared NB dependency pins; final RESULT
SHA256 and its12 file hashes; exact integrated cursor and unchanged
check_layout;439 actual main OK lines, four child OK lines, all primitive
exits0 and both compact child DONE markers. Final source/dependency bytes
match frozen004. No semantic API or selection-math change was found.

This is a functional/source semantic review, not performance acceptance or
TASK18 completion. The separate admission/quota review and the parent's
combined integration milestone remain their own gates.
