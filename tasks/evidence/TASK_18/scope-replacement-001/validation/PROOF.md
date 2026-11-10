Replacement is proof availability only. Each immutable record retains the
exact graph-global term ID, successful closed (loose=0) nonleaf n/h summary,
and the existing logical node/depth guards. A collision replacement requires
strictly larger n; equal/smaller proofs retain the old entry. Publication
rereads the actual current slot after children finish. No failure/open term
publishes, and no current-world, type, callback or logical bound is removed.

Lookup returns only immediate status0/1/2, copying hit n/h into the already
prepaid refs. Its SOME/triple callee has fully unwound before recursive miss
or literal cap frontier. Status and hit scalars die before those tail calls.
The existing three saved Apply scalars across the second child are unchanged;
this patch does not assign their per-depth stack allowance to fixed2048.
Publish is nonrecursive and callback-free. The candidate immutable tuple/SOME
is complete before the atomic array update; an interruption leaves the old
entry or a complete valid new one, and retry is safe.

Steady per slot is56B: pointer8+SOME16+triple32, below existing96/slot. Only
ONE additional48B candidate overlaps all steady slots, within existing2048
helper/frontier credit (alongside headers/refs/lookup/publish dispatchers).
No former entry borrower survives recursion, so replacements cannot retain
an extra old record per recursive depth. Capacity/fee/registrations stay
unchanged, as do absence/custom-hook/literal fallback and eviction lifetime.

Two focused assertions reuse the old graph constructor/literal oracle:
capacity1 forces5-node→8-node replacement, strict smaller/equal retention,
true reuse and lower actual work; before/after publication Interrupts prove
atomic retained states and exact8-node retry. Existing486+4 retain all cap,
custom trace, pressure/factory queued IRQ and owner-lifetime coverage.
