# Independent numeric framing review

PASS; no change-required findings. Reviewed ef757b1c6c against4517e3a368,
all five source changes and retained source/patch/actual receipt identities.
No native process, source edit, profile or corpus inventory by reviewer.

The native arithmetic bound is sound for admitted arenas: atom lengths fit
the285212672 wire cap; successful192+96*field reservations bound Oper fields
under32MiB scratch; local IDs remain below4194304. Complete per-node framed
fields stay below573571056, within a31-bit signed Int. Hypothesis framing
also fits. Negative synthetic Bound numbers retain the old unsigned-width
behavior. Renderer and global IntInf helpers are unchanged.

Only the aggregate nodes sum saturates at output_limit+1. Its guarded update
cannot overflow, remains saturated, and adds no earlier error. Traversal,
child reads, reservations and decimal steps continue; the original post-walk
nodes_size check still raises the same canonical-output error. If that check
succeeds the exact unsaturated sum is retained; later header arithmetic fits.

The fixture ledger changes normalize only rejected (>limit) synthetic size
amounts to limit+1. Accepted lengths, check/event positions, public errors,
debits and IRQ cuts remain exact. Original oracle files are unchanged. New
small-limit tests force saturation and preserve a later bad-reference error
and every interruption cut, so normalization does not conceal early failure.

Actual native.log contains463 main OKs; EXIT.json records0. The unchanged
harness gates strict CRC save/reload before main, supporting its2+2 child
checks through the successful chain. Exact5source files match committed bytes;
patch and all9 declared actual receipt hashes match RESULT. Whole-file style
receipt is clean. This is functional/source review, no performance acceptance.
