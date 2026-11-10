# Independent packed cursor source review

**SOURCE-CLEAR: no valid source finding; incorporation permitted.**
This is a pre-incorporation fragment review, not component/task acceptance.
The parent's integrated tests and owner admission/retention checks remain
required. No duplicate runtime qualification is requested for this fragment.

Reviewed exact retained `packed-cursor.fragment.sml` SHA256
`1c8da1f6c73c37d0120f8cdbd34fb2a712c05eccdfd5f48fe251255c89defd86`.
Compared against the parent structured-owner design, packed builder/header
and current materializer/goal-plan/framing/comparison code in the selective
D seam, root HOL4 guidance, relevant HolyHammer ownership/testing guidance,
and TASK18/PLAN31's identity, accounting and unchanged acceptance rules.
No source edits, native process, profile, corpus walk or inventory occurred.

## Grammar and exact bytes

The six u32 header fields are read in their declared order: goal byte length,
nodes byte length, hypotheses byte length, hypothesis count, conclusion
local ID, node count. Hypothesis IDs occupy the next H words; node records
start at6+H. Every record advances by3+field_count words, so no DAG traversal
or child-program expansion occurs during rendering/comparison.

All seven constructor cases match goal_plan's writer and old canonical
sequence grammar: opcode0 `v` has one atom;1 `t` has two atoms then numeric
local child IDs;2 `F` has an atom and numeric type ID;3 `B` has two numeric
fields;4 `C` has two atoms then numeric type ID;5 `A` and6 `L` each have two
numeric local IDs. Node prefixes frame the complete tag-plus-fields body.
The node and hypothesis sub-sequences and conclusion are framed in their
original positions. Local IDs remain canonical decimal text, not global
IDs, lexical ranks or wire byte shortcuts.

Saved binding construction is exactly saved-premise(compatibility,name,
goal-dag). Anonymous and saved subjects each frame their tag and complete
body. Document construction frames document, compatibility, schema, subject
and features in the same order as document_text. Feature-body length is
recovered from the validated complete key length after subtracting all
other complete frames; packed_unframe_length finds the unique inverse of
n+decimal_width(n)+1. The current canonical output limit134217728 keeps
all lengths well inside its ten-digit search and bounded integer arithmetic.

Atoms are borrowed string spans with explicit lengths, preserving empty,
colon-containing, NUL and arbitrary byte values. OwnedRefs and WireRefs
produce the same atom IDs in the stored raw-feature order. The cursor does
not sort, normalize or hash atom text and does not confuse raw strings with
numeric feature hashes. Explicit packed_text checks every output span's
bounds and the exact final byte count.

## Ordering and callback debit semantics

packed_compare_streams compares the same byte lexicographic order as the
existing codec_compare_ranges. Its logical chunk boundary is every2048
bytes from the start of the compared key, independent of atom/frame spans.
Equal fragments advance both span cursors; only a completed logical chunk
charges its amount. A mismatch charges consumed_prefix+j+1, exactly the
inclusive mismatch position inside that same logical chunk. After an equal
shorter-key prefix, length comparison supplies the original final order.
Empty comparisons charge no bytes. Mismatch rescanning is bounded by the
current equal-length fragment, at most2048bytes, as in the old comparator.

Both packed/packed and packed/text entry points use the existing
codec_key_compare step/cache policy. Their opaque token+ID identity is a
safe equality shortcut only within one owner; text comparisons retain exact
byte fallback. Neither comparator invents numeric lexical ordering or a
second cache. Callback exceptions/Interrupt propagate directly. Decoder
work/output charges remain the parent's existing validation responsibility;
this pure cursor introduces no meter or hidden work callback.

## Stack, ownership and invariant boundary

Pending tasks retain only a next node/field/hypothesis/raw index. Each
iteration consumes one task and installs a bounded number of fixed nesting
continuations. Goal nodes never recursively follow child IDs, so DAG depth
and table cardinality do not grow the cursor stack. Tail calls cross task
and span boundaries; yielded prefixes are bounded decimal strings and atom
payloads remain borrowed spans.

packed_keys contains only immutable programs, atom/recipe vectors, lengths
and an opaque unit-ref token. The cursor closes over those values and its
private pending state. No table getter, arena record, materializer, decode
meter, eviction callback or builder is captured. WireRefs deliberately
retain their explicit owner string; the parent must account that immutable
backing owner within its existing retention/admission proof. This review
does not assert a smaller retained-byte total merely from the cursor type.

The fragment is a trusted INTERNAL program reader, not a new untrusted
wire decoder. Incorporation must keep programs reachable only after the
existing checked constructor/goal validation and complete writer freeze.
The invariant includes exact header/record lengths, valid opcodes/arities,
atom/descriptor/binding/document indices, canonical local IDs, valid raw
reference ranges, and exact directory lengths. Under that boundary the
unchecked packed_word/vector accesses and positive-span assumptions are
appropriate. No requirement for a duplicate parser/validation pass was
introduced. Publication must not expose partially written programs.

## Required integrated closure

The parent's planned old-byte equality, all constructors, binary/control
collisions, lexical rank ordering, exact budget/IRQ debit cuts and retry,
explicit text/save/public attachment/restart, and owner escape/admission
checks are the correct closure for incorporation. No such checks are claimed
by this source-only verdict. Numerical TASK18 and plan gates remain open
until their existing complete acceptance workflow passes.


## Narrow builder-lookup factoring review

**SOURCE-CLEAR for the lookup delta; no source finding.** Reviewed only the
48-line diff from the preserved pre-lookup fragment to current fragment
SHA256 `34eec9ca2d97ff01c87aaae972dea35ad24471f0816833179e7859a23e4ea448`.
The retained patch exactly matches those two files; the earlier full grammar
review remains applicable without repetition or a native run.

packed_cursor_from substitutes one program lookup callback for Vector.sub;
its task grammar, traversal, spans, frame construction and lengths do not
otherwise change. packed_compare_text_from routes that lookup through the
same existing codec_key_compare/stream comparator, preserving its steps,
2048-byte debit semantics and constant cursor-stack behavior.

The existing packed_cursor and packed_compare_text wrappers supply only
`fn g => Vector.sub(#programs keys,g)`. Their closure retains the immutable
packed_keys record, not any builder, meter or transient lookup. packed_text,
packed_compare and final-owner callers retain those immutable wrappers.

The explicit `_from` cursor intentionally holds its supplied lookup only for
its transient lifetime. Parent integration must keep the builder lookup local
to validation, with complete validated immutable program bytes stable for
each lookup, and discard it before publication. It must not install a partial
application of an `_from` function in the published owner. This is the stated
integration boundary, not a new parser, qualification or source correction.


## Narrow raw-goal renderer factoring review

**SOURCE-CLEAR for the goal delta; no source finding.** Reviewed only the
53-line retained diff, verified exact between pre-goal34eec9ca and current
fragment SHA256
`1981656b935d0f7387c4f52469cc67b5e118b775d23f9bc03558f8d18c095fcb`.

packed_cursor_start changes only the supplied initial task. The existing
packed_cursor_from still computes the identical document/binding initial
task and delegates to it. packed_render contains the unchanged span-copy,
per-span bounds and exact final-length checks previously in packed_text.
The existing packed_text passes its same directory length and cursor.

packed_goal_text reads header word0 from the immutable program vector and
starts directly with PackedGoal. That task emits the raw canonical goal-dag
sequence, including its own internal tag/nodes/hypothesis/conclusion frames;
it adds NO outer frame around the whole goal. Thus its supplied length is
the same complete raw-goal byte length as the validated program header,
without duplicating the outer frame used only by a saved/document recipe.
Its lookup captures only immutable packed_keys. It neither invokes nor
repopulates a materializer string cache.

Comparison functions and their byte/step callbacks are untouched. No grammar,
stack-growth, retained lookup or decoder-work callback change is introduced
by the factoring. This remains a source-only approval; parent integrated
fallback/byte/save/budget/IRQ tests are the runtime milestone. No repeated
full review, native execution or qualification was performed.
