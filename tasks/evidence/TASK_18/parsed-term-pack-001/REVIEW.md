# Independent parsed-term packing review

PASS for component25ae89914db300c651f1b7cc43db875fae1f1f22,
the final six-path source frozen by SOURCE.json
70381a57dc86b219a90ac4996c0105f9b3f69d5722bf4dd4d0d71db444140db3,
baseceb73341b9d4d12728c2e886d52be5bca174669e, runtimeA c424adaa3ade058985f76a3e50aef476c37f3757.
No findings remain. Final commit contains the reviewed frozen source unchanged;
it may be integrated without retesting unchanged bytes.

Reviewed all product/test/reference changes and actual consumed source. The
unchanged eight-byte slot stores an immediate native word only when every
constructor fits. Raw Bound indices retain32bits; atom/type/term domains use
separate widths including zero-width domains. Failed whole-table fit stores
absolute offsets and uses the literal original wire decoder. Field reads,
reference validation order, u() debits and reservation frontiers remain exact.
The8573-byte reference parser is byte-identical to c424 except its function name.

Packed native getters replace the old owner capture with one immediate18-bit
layout and keep the same count/vector/tick shape; static field helpers unwind
before borrowed constructors. No new retained record, mask, array, cache, quota
or fee is added. Bounds precede callbacks. Standard getters debit one actual
indexed read; custom cursor hooks are tested at getter invocation and retain
every tag/field callback, dynamic hook replacement and error/Interrupt order.
Work maxima, scope/expansion/public lifecycle and semantic output stay unchanged.

Actual one fixed focused run: primitive0,11.337100375s,RSS803588KiB, five groups
all OK. Independently read all15 frozen inputs and six retained consumed files.
Coverage includes all tags/rawuint32max, width transitions/empty domains/native
fit and forced31 fallback, dynamic observer installation/replacement, field
errors and Interrupts, budget1 success then exhaustion, parse invalid fields/
tags/references/truncation/fuel/IRQ parity, public wire/count/tree and malformed
numeric-feature parity. Native semantic/standard-cursor reads5 versus old16;
forced31 remains16. Parse work/scratch/peak match exactly. Real31-bit host not run;
its conservative noFit and literal fallback were reviewed and forced in tests.

RESULT12c16a6a63df7ed1458c6460ea8f3f13429e5388fdcc3fbb771d3f44f2c0da3a
raw9810dba674dae336f3d706726b7ecd885bddebc8544d9f2632f9b1ba2c61488e
EXIT8aff515650b90f916fcbf93a8798888aa605baa541c79a31be2d3f2ba15cc4cb

This is focused functional approval, not latency/full57/public-workflow
acceptance. Existing passing unchanged component evidence remains reusable;
no new broad build or native run was performed for independent review.
