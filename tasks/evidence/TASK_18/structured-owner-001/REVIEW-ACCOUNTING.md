# Packed owner admission/lifetime review

Status: **PASS; F1 closed, no unresolved accounting findings**. The original
review below records the confirmed finding and is followed by its final closure.
Read-only
review of97d27c0a3d07cd06ca28446727829f9035851719 against exact selective
d247 seam4ba39dd4a247372806477be263527bfb84756360. Scope is admission,
quota/lifetime and failure/IRQ cleanup; semantics is reviewed independently.
No native work, source inventory or product edit was performed.

**Historical F1 — pre-admission controller had no established prepaid fee.**
`prepare_with` constructs `new_program_builder` before creating the materializer
and running payload/source preflights. Its six refs, closures and returned
record remain live before the later packed factory/cursor/fixed reservation,
and are also allocated on eager/denied paths. The new1024B packed-fixed fee is
conditional and too late to establish this lifetime. Existing128B materializer
array-header fees and the late8192B factory allowance do not prove coverage.
The implementation owner independently confirmed this gap. Root/owner are
choosing the smallest explicit prepay/fallback/lifetime repair; earlier scratch
admission must preserve generic fallback and boundary error order. No final
accounting acceptance until that repair and its actual focused checks close.

The remaining inspected invariants are consistent: retained dominance uses
unframed old complete-key characters (source_preflight subtracts4K); sumP plus
program directory, lengths and fixed retained components is compared with L.
Each one-goal writer prepays2P for array plus immutable copy. Both pointer
directories and final fact-vector copy are separately reserved; scalar summaries
avoid per-goal option/header arrays. The immutable program is adopted only after
old ordered goal/output validation. Active buffer abort and receipt close are
masked/idempotent; failure callees unwind before their scratch can be reused.

Directory/fact copies publish under the appropriate ownership boundaries, and
refund only after obsolete aliases unwind. Packed getters render immutable
programs rather than refilling the old cache; final owner closures retain no
materializer, builder lookup, term getter or decoder meter. Current/freshness
guards remain independent. The final standalone quota is seeded from actual
successful scratch/peak only after row/publication helpers and final copy/cursor
refunds. Outer decode reserves stamps before owner decode and performs no later
successful meter allocation/refund, so it does not invalidate this seed.

Actual frozen004 receipts were checked:439main=433old+6new, both child exits0
and four save/restart assertions. The new controller/final-seal27 Fault/IRQ cuts,
standalone quota exact capacity, eager denial and no-text indexed attachment
checks passed. Earlier001/002/003 histories remain correctly classified; the
three-alias correction changes no product/admission logic. These functional
results do not close F1 or claim performance acceptance.

Pinned inputs: RESULT.json SHA256 9f680f4578a5c8471241bb64cc6e7dc63b12322d97bc8d93d167a856cbfc2e3b; repair.patch
SHA256 3258dde8b204fefecfc5b62b4e6a4b413de0122062856c5691c05a9979cf8a5d; frozen-004.json
SHA256 bb64ff0a620dc9e043f66a0ab551954f759f82de37bc970e93122728a7a1110a. All finite RESULT-listed retained
files matched their declared hashes. Final review will append the exact F1
resolution/source/receipt pins without repeating unchanged source review.

## Final narrow F1 closure

Reviewed final commit a22e55a79390880afee2eafb0644e3083be5254f relative to the
otherwise-reviewed97d27c0a3d07cd06ca28446727829f9035851719. The exact four-file
commit delta equals F1-CONTROLLER-FINAL.patch, SHA256
37f2db50e7000a4320ed81c8d2a311dd6a7a361f9bde595bb54e28b99e32b383.
Product D SHA25689ca76b953ed94cf231a2ac3482d3739cb843bcd10622dbe8a3c9885bc9c556e
matches frozen006. No broader semantic review was repeated.

The separate1024B controller reservation now precedes new_program_builder.
It covers its six scalar refs, fixed returned/capture records and fixed closure
frontier, plus receipt bookkeeping. No per-goal retained controller data is
introduced. Packed admission observes this charge in live B; it is independent
of the sealed-owner fixed1024B dominance allowance. The unchanged33554432 cap
is enforced. Success, including eager fallback, intentionally keeps this fee
in the conservative final quota baseline while Prepared.view retains capture
closures; there is no early refund, later registry or unproved borrowed credit.
The documented consequence is that real new fixed metadata can reject an exact
scratch boundary earlier. This is the root-approved conservative policy.

The owned flag is armed immediately after successful reserve within the mask.
The outer Exn.capture covers the whole masked callee, action and caller-attribute
restoration. Thus allocation/action failure and a queued IRQ delivered during
restoration both unwind every controller/capture frame before refund. Close is
masked and idempotent: it disarms before releasing exactly1024. Cleanup itself
is captured before the primary exception is re-raised, so a second IRQ at cleanup
attribute restoration cannot replace the original failure. The earlier005
restoration-window failure is preserved and not treated as passing evidence.

Verified final frozen006 actual440main=433old+7new, main primitive0, both child
primitive0 and four packed save/restart assertions. The narrow diagnostic lines
show room1023 denied before entering action with unchanged occupancy; room1024
success at exact cap; Fault/synchronous IRQ/queued IRQ all unwind the live flag
and refund to the original occupancy; queued cleanup IRQ preserves the original
Fault. The original439 tests and packed attachment/27 fault-cut checks still
pass. The relevant retained source/receipt hashes match RESULT declarations.
No native/build/profile/requalification was run by this reviewer.

Final RESULT.json SHA256f63a1045c44f529f8b1a40fbb9df378880202d48ec547af9e7992ad26cd19307;
full repair.patch SHA256a90ff50fef8aed679ad82ef670e1b21db0c0ec447dcdd0ec1dcf84f8868c3ee9;
frozen006 SHA256f28f1cd183212e9cf21dceb26dc915460df662156e27ffe2de9fc01a41fe95d8;
raw006 SHA256b96695c395e16c5b9a6f6b2933bf08aab93a0a09f8af22202f92c621253634ce.
F1 is fully resolved. Accounting/lifetime review is clear; combined integration
and performance acceptance remain separate pending work.
