# Independent consumer implementation review

**PASS — no change-required findings. Source review only; runtime pending.**
Final commit `0b3f5127f4e1764454e16fa66b38cf0047c2e922` was reviewed against
selective exact-A531e seam `563f76a4bf2935ab8f0fb0fe393f58e71611a27b`.
The follow-up from semantic commit9ae3a7 changes only one comment wrap.
Combined patch SHA256 `0fa72388182517fd34eb82ef9effa457edd2feed32cc912f0b9bbb66864a49f8`.
All five retained files match SOURCE.json and the frozen committed worktree.

Scope and instructions: TASK18 lifecycle/compatibility acceptance, PLAN31's
small local invalidation and learning-independence requirements, user-provided
current AGENTS instructions, worktree AGENTS and applicable HolyHammer build/
test conventions. No product edits, native/build/tests, profile, corpus/source
inventory or new evidence framework were performed by this reviewer.

DirectKnn captures DB theorem payloads and required SOME IDs from one pinned
Context. Same-name/ID/order equality replaces immutable DB theorem-pointer
authority; the collection order, stale-first duplicate handling, aliases,
feature computation and dependency coverage are unchanged. Scored and
names-only paths share the same helper. DB resolution fetches value and ID
from one current snapshot, requires exact captured ID plus theorem uptodateness,
and retains outer before/after context/namespace fences. Namespace source and
resolver checks retain their original theorem-value behavior and reserved-name
protection. Missing IDs fail closed. No ID is adopted by arbitrary caller name.

LocalWitness consumes the existing optional-ID journal and requires SOME IDs
for puts and NONE for deletion. Name domains, event order/deltas, metadata,
unsupported events, weak-payload-loss behavior, current/restore/command/bootstrap
fences and theorem uptodateness remain. IDs are compared only inside same-domain
current/expected inventories. Exact lineage bytes still render theorem/name/info
and omit the process-local ID, preserving portable evidence semantics. All
Context.t authority comparisons in start/current now use stable snapshot keys;
serial and restore-serial fences remain unchanged.

NB revision/reservation witnesses capture current-theory DB IDs from the same
snapshot as the session key. Weak snapshot history retains its existing view,
binding and name-byte limits; IDs do not retain Context/model objects. Same-value
puts receive a distinct revision and exact Context restoration can reuse the
old revision under the unchanged namespace fence. Stable snapshot-key equality
also replaces Context wrapper identity in preparation/attachment fences while
keeping mutation checks and opaque library/delta-context provenance. Supplied
fact/proof/slot reuse predicates and their ordinary fallback remain unchanged.
No model bank, storage access or learning work was introduced into DirectKnn.

The core API types were checked against the completed producer signature
(ca09e9eaebdbafb6191eb20b213cd7a498f035e7): binding_id reads/equality and the
journal's ((event,optionalID),delta) shape agree with these consumers. Core
implementation correctness is independently reviewed by a different agent;
this verdict relies on the approved producer contract that every replacement
mints a fresh ID and restores recover the stored ID map.

Added six direct assertions cover same-value local/dependency replacement,
scored/names resolver invalidation, rows/weights parity, exact restore/alias
order, pending reservation rejection and restored session identity. One
Authority replay assertion rejects unjournaled same-value replacement. Existing
assertions remain intact. Scoped h4pedant/diff-check0 are retained by the owner.
These seven assertions and changed runtime behavior are **UNEXECUTED** here;
merged-core integration, original public workflow and TASK18's full performance
gates remain required. In particular, this review neither relabels normal016
nor claims its observed-import failure has been repaired in a running process.

Final SOURCE.json SHA256 c8cd7f51b8a87b6bf753aba7d9477ab0c43940b9a77a7fb1b71190fb78832fa0.
Final RESULT.json SHA256 cac23e317c7f7d347917934e983595f4c40dc8fa8ddf630bfc5a4a0200e207be.
HANDOFF and exact five-file patch/source packet are retained alongside this
report. No unresolved source finding remains.
