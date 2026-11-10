# Independent length-allocation review

Reviewed candidate `b07bb6020ba662531a0b92676791701a91d69363` against seam
`1fdf70cfce553f4aa9df0ffa89199650a6998d31`. Scope was the five-file patch,
applicable repository instructions, TASK_18 requirements, the retained design,
the affected walker/materializer/accounting paths, and bounded receipt audit.
No product source was changed and no native test, profile, corpus walk, or
build was run during review.

**Result: no valid correctness, resource, failure-order, interruption, or
maintainability finding. No correction is requested for this patch.**

## Source review

The inline type and term membership paths preserve the old `marked` sequence:
depth check, work step, reference bounds, epoch lookup, then body only on a
miss. The old `offset+reference` indexing is preserved, with the zero type
offset eliminated. Repeated nodes still execute their work step and retain
the same local IDs. Every successful body records its plan payload before
publishing its local ID and finally its generation mark, in the old order.
An interruption between ID and mark cannot expose an incomplete fresh mark;
retry advances the epoch as before.

Each of the seven type/term constructor forms preserves child order,
`192+96*field_count` reservation, field getter/decimal order, output checks,
node numbering, pending-list order, and final mark publication. Removing the
`emit` thunk and `remember` thunk does not move a callback across a guard or
charge. In length-only mode, the explicit NONE branches avoid constructing
remembered payloads; in render mode the payloads remain after the original
reservation and within the existing constructor-size bound. No wire getter
is newly retained or reread. Existing walk completion, peak accounting,
materializer close, context guards, and caller unwind structure are unchanged.

Both new formatting vectors contain only fixed scalar constants for
0..4096. Their entries are the original unsigned digit and IntInf frame-size
formulas. Lookups are bounds-guarded. Negative values retain the old
`n<10` rule, including the unusual unsigned negative result; larger values
retain the old recursive arithmetic. The new fixed module storage is bounded
and independent of any owner, goal, model, or decode. It adds no input cache,
per-owner scratch authority, changed reservation, or reduced work debit.
Decimal work callbacks remain at their old callers. Existing signed decimal
formatting, rendering, and prefix strings are unchanged.

Inlining duplicates a small membership skeleton and explicit pending branch,
but removes the closures targeted by the repair. The explanatory comment and
identical type/term publication order make this a reasonable local tradeoff;
there is no unrelated architecture change.

## Oracle and coverage review

The new `planned-materializer-ecb.sml` is byte-for-byte the base materializer
slice through `vector_list`, as verified directly against the seam commit.
Its local width/frame calculations remain recursive, so it does not share the
new formatting-table or membership implementation. The injection changes
only its function name and common fixture observability. Original and 75ae
oracles remain in use. Injection anchors assert their replacement counts.

The three new checks compare full observation tuples: result/bytes, ordered
events, scratch and peak, index/expansion/output totals, eviction state,
retry result/trace, and context identity. They exercise length-only mode and
render/validate mode, owned and wire-backed input, shared/repeated nodes,
all seven constructors, binary atoms, negative and decimal-width boundary
values including 4095/4096/4097 and Int.maxInt, strict output/work limits,
wide scratch denial, optional-index eviction, and callback Interrupt cuts
with retry. The existing checks continue to exercise the original public
codec, rendering, ownership, malformed-input and world-fence paths.

The new Interrupt cases inject `raise Interrupt` at first/middle/last
positions of each observed event kind. They compare the old failure state and
retry exactly; they do not establish a new arbitrary-instruction asynchronous
interrupt result or independently prove absolute refund to zero. This is an
accurate coverage limit, not an introduced defect: the affected mutable
publication order and surrounding cleanup remain unchanged.

## Evidence audit

- All 64 retained PATHMAP entries exist and match their SHA256 values. All
  35 RESULT source/runtime pins also match, resolving moved originals through
  PATHMAP. HANDOFF hashes for RESULT, CHANGE.patch, and PATHMAP match.
- The retained CHANGE.patch is exactly the seam-to-candidate git diff, and
  all five live candidate files equal their retained source copies.
- `codec-003.log` contains exactly 426 green OK markers, including all three
  new allocation checks; `codec-003.EXIT.json` records returncode 0.
- `codec-002.log` has 423 green OK markers, followed by the recorded test-scope
  static failure; its overall returncode is 1. The final main result does not
  relabel this earlier failed epoch as successful.
- Epoch 002 child logs each contain two green OK markers, and both child exit
  files are 0. Their product source, fixture authority, child source, injected
  product source, runtime pins, and stage are unchanged for epoch 003. The
  source manifests differ only in selftest scope correction and addition of
  the main-only driver. Reusing these four child assertions is justified.
- The retained Holmakefile explicitly uses the intended lifecycle baseline
  includes. The final STARTED receipt supplies the intended HOLDIR and
  main-only driver; the driver uses explicit holdir/heap and no prerequisites.
- `h4pedant-002.exit` is 0 and its log is empty. The final selftest correction
  only moves the new assertions into the existing local scope. A read-only
  final `git diff --check` passed during this review.

The receipt establishes 426 passing final main checks plus four unchanged
reused child assertions for this candidate/runtime. It does not establish a
performance gain, TASK_18 latency acceptance, or a new kernel/library build.
Any integration build or performance gate remains the responsibility of the
applicable later milestone; no unchanged native work was repeated here.
