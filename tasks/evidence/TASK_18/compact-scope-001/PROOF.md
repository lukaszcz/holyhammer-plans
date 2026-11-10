# Compact native Sparse proofs under the existing fee

Dense-first admission, owner lifetime and all scope semantics remain unchanged.
Only the old boxed Sparse representation changes. Let B=min(N,8192), where N is
the current graph's global ID domain. The existing budget is F=2080+96*B. Three
native-int arrays use24 bytes per slot, so the SAME F admits up to4*B slots.
Actual capacity is min(N,4*B,Array.maxLen-1). Exact modulo lookup works for every
positive capacity; power-of-two rounding is unnecessary. Guard B>0 and
B<=(33554432-2080)div96 before multiplication. Therefore 4*B and F cannot
overflow, payload24*C<=96*B, and every array has a supported positive length.
For the observed N178123, B8192 gives32768 slots and the unchanged788512-byte
charge. This is a representation bound, not a measured speed/admission claim.

The three arrays hold exact global keys, completed node counts and heights.
Count0 is unset, so global key0 is valid. Lookup reads only scalar cells inside
its short callee, returns status0/1/2 and copies matching n/h to the existing
prepaid result refs. No slot object or array borrower crosses recursion or a
reserve/callback. After children, publication reacquires the current holder.
It compares new n to old n and retains ties or larger old proofs, exactly as
before. A strictly larger proof commits under the interrupt mask:

1. count=0, invalidating any old key/proof pair;
2. key=new ID;
3. height=new height;
4. count=positive new n, the commit marker.

No allocation/callback occurs between these production writes. Faults before
commit leave unset storage; queued interrupts observe the complete committed
pair. Losing an optional old hint on a failed replacement loses no authority.
Published proofs still require completed success, loose=0 and n>1. Old4m/depth
4096 logical guards and literal failure frontier remain unchanged; custom/wire
fallback, Dense and all namespace/current/owner fences are unchanged. All
actual indexed-work charges remain at their original sites. More hits can
reduce actual work; no exact standard comparison-cache trace parity is claimed.

## Fixed frontier

Steady native payload is fully inside the existing96*B allowance. Array headers
(3x32), Sparse sum wrapper32, owner record48/SOME16 are192 bytes; three scalar
result refs48, root work ref16 and result carrier56 total120. Conservatively
retain the previous scope helper budget872 and allocation320, and allow216 for
active masked publication/argument frames. Total1720<=2080, with360 bytes spare.
This counts separate closure environments using24-byte headers plus8 bytes per
lexical capture, without compiler sharing/inlining assumptions. Native keys,
counts and heights fit tagged int values; there is no boxed tuple/SOME per
stored entry or per lookup. Mask callbacks are ephemeral and included above.
The thin paid flag/holder remain under the same existing controller contract.
No new owner registration, permanent fee, quota or eviction decision is added.

Dense remains attempted first. Its denial reaches this same old fee; old fee
denial still leaves the literal walker. Never retain both. Required pressure
uses the same symbol-owner clear: detach all arrays before refund after active
borrowing callees unwind. No cache escapes restore or survives owner close.

## Regression coverage

Old forced one-slot fixtures force ONE actual slot and their old2176-byte fee;
they are not silently expanded to four. Their exact collision, larger-proof,
tie, work, before/after IRQ and allocation assertions remain. Existing Dense
fallback assertions now check all three native lengths and the unchanged old
fee. New cases test structural capacity boundaries, four distinct global IDs
colliding modulo8192 but distinct in32768 slots, equal literal outcomes and
lower actual work, before/invalidation/key/height/after Fault/IRQ states, queued
interrupt commit and retry, detach/refund and literal use after eviction. No
source query, theorem bank, event tape or kernel API is introduced.
