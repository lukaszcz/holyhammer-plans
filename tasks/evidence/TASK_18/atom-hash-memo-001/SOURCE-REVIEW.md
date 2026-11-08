# Independent atom-hash memo source review

Status: APPROVED source001 and six fixtures, no findings. Actual318 execution
and final retained-M/performance evidence remain separate requirements.

Verified SOURCE1503e240cdbdb77971953c0e4dc1d6f4ae5df09e51288aae1f597f118b712183,
all seven pins, BASE0759c8bc and product6e815a0e. Independently checked the
production diff against A43140287/36983be5: only the private memo, V2 owner
construction/hash call and close are changed. Public signature, V1 path,
canonical numeric-set validation, current/certificate fences and original312
assertion body remain unchanged. Six assertions are appended. Executed only
the frozen driver's finite text transformation on temporary copies; all
actual anchors succeed.

One memo belongs to the checked immutable owner's atom vector. IDs are bounds
checked before lookup; hash results never decide raw atom identity. A miss
uses the existing exact span_hash. Hit/miss behavior therefore preserves full
hash collisions and the unchanged comparison with derived numeric features.
No cross-owner/global identity or new authority proof is introduced.

Two scalar arrays use16*N+64 bytes, including both headers; registration is
a separate96 bytes. Setup checks the maximum before2*N arithmetic and uses
non-evicting optional admission. Failed registration releases the entire
array charge. Actual M43939 costs703184 bytes including registration. A full
or unavailable memo falls back to the same hash without rejecting input for
optional storage. Mandatory reserve can evict it through the existing meter.

Clear drops storage before releasing its exact charge and is idempotent.
Lookup returns only a numeric value; no old array is borrowed across hash
computation. After a miss, publication reacquires current storage, writes the
hash then marks it seen. Interrupts cannot expose an incomplete value, and
eviction prevents later stale publication. Owner success/error capture is
followed by memo close and existing proof close; registration callbacks are
disabled so prior-owner arrays are not pinned. Constructor failure aborts
the whole local meter, as with the existing optional cache.

span_hash has no codec comparison/scan/output/index debit. Existing raw
reference reads and numeric-set work are unchanged; cache hits avoid only
repeated pure hashing CPU. No cap, debit or error classification is relaxed.

The six actual-helper fixtures meaningfully cover independent hash_string
equality and a full numeric collision between distinct atoms; exact hits and
allocation charges; no room, registration failure and exact192-byte room;
mandatory eviction inside the real hash seam with immediate residual96-byte
check; interrupted miss/retry/hit; unchanged logical debit counters; and real
public two-document restore with cached3 versus uncached4 calls, complete
state/retained-wire parity and Interrupt recovery. Hook flags exist only in
the isolated fixture source and restore prior state on captured failures.

No product edit, native child, build, inventory or new qualification was
performed by this source review. Passing focused compilation alone must not
be interpreted as a demonstrated M speedup.
