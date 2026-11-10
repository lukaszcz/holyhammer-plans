Final848f95b757b9 vs exactcf349 seam917bee5b9a7e; three owned source files.
Scalar lookup writes prepaid n/h then returns0/1/2 before recursion/frontier.
Post-success publish rereads current slot and replaces only strictly larger
closed nonleaf proof. No retained prior slot record crosses recursion. Steady
56B/slot plus ONE pending48B candidate is covered by existing96/slot+2048;
existing three saved Apply scalars/per-depth allowance is unchanged.
See validation/PROOF.md. Capacity/caps/fences/arity/public API unchanged.

ONE600s-bounded existing codec chain completed488main=486prior+2target,
plus save2/restart2, all three primitive0. New targets prove5→8-node collision
replacement, strict smaller/equal retention, true reuse/work saving and
before/after atomic Interrupt publication with exact retry. Existing cap,
custom-hook/fallback/queued-IRQ/eviction tests retained. All27 frozen pins
read back unchanged. Source-only preparation0/style/diffPASS; no failed
native attempt or performance claim. Raw/commands and required generated
source are retained; no heap/runtime copies. WT/stage wait rootintegration.
