# Parsed term table packing

The table still owns one8-byte cell per term. When all count-derived widths
fit the native word, that cell contains the tag and validated scalar fields.
Raw Bound index retains32bits. A global whole-table noFit selects the literal
old offset decoder; no wide payload is encoded on that branch. Parsing reads
all fields in the old order, checks the same bounds and keeps every u() debit.

Native getter closures replace owner with one immediate18-bit layout; count,
codes and tick occupy the same environment slots. Cursor uses a global dynamic
hook guard. No mask/width record, array, cache, fixed fee or quota is introduced.
Pure static field extraction returns before allocating a borrowed constructor;
the old3-field table view and64*(min(term_count,4096)+2) allowance are unchanged.

Semantic getters and exact owned/noop cursor hooks charge one actual indexed
read. Arbitrary cursor observers keep the old tag and every field callback in
order, including hook replacement and exception/Interrupt precedence. Scope,
expansion, lookup and admission limits remain unchanged. Standard eligibility
is checked on every getter invocation before calling any hook.

One fixed existing codec harness run compiled and passed all five groups in
11.337100375s, primitive0, RSS803588KiB. RESULT lists differential coverage;
SOURCE15 and six retained consumed-file readbacks match. No heap was copied,
no whole suite was repeated, and no latency gate is claimed. Existing unrelated
fixture warnings about infix `before` remain outside the product source.
