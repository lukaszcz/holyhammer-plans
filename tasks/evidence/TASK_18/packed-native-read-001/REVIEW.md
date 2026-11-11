# Independent packed-reader review

FUNCTIONAL PASS for component5a787fe831857fe5cf352981f78c485d11b96f0e,
base3769726aedd45026b497a2555cbece6c8ae690f7 (product seam matches A c424).
No correctness, task-boundary or maintainability finding remains. Integration
is a separate performance decision: the measured micro is slower.

Reviewed all five changed files and actual staged source. The unsigned32-bit
native read is selected only when fixed Int can represent every result. Narrow
or unbounded Int selects the literal old implementation. Vector bounds are
checked before native access; invalid indices retain the exact old multiply/
byte path, preserving Overflow versus Subscript. Stream closed/bounds checks
remain in the original order before reads. Endianness, unsigned conversion,
ledger/debit points, lifecycle fences, allocation ownership and public API are
unchanged. No FFI, ambient cache, quota or acceptance-schema change.

The existing staged fixture adds the old literal oracle and forces fallback
only in test copies. Actual five groups pass: value/endian/all-byte/invalid-index
parity, stream close/bounds/IRQ/refund, complete ledger outcomes under budgets
and interrupt cuts, public V2 bytes/projections, and malformed failure parity.
Independently hashed all20 frozen inputs and20 retained inputs and checked the
five committed source blobs against the component. Native exit0,11.654687511s,
RSS807356KiB; exactly five dotted OK labels and one COMPLETE5. Direct command
uses4096MiB/GC1 and the existing rebuilt core. The initial fixture syntax failure
is retained; it contributes no test credit. A real narrow-Int host was not run;
the conservative gate and literal fallback were reviewed, and forced fallback
parity was tested.

Fixed micro checksum agrees for2097152 reads. Native0.030081s versus literal
old0.019680s is slower; neither this result nor functional PASS establishes an
acceptance performance gain. No broad build/cohort or prefix rebuild is implied.

RESULT0c3db66e71f6802dd421c27a8dc348017c6fd0ebe9e8a6d8dc2d3d47c6a3a5d2
raw792ac2ea5978d747b6db7cee5641ff4a94b1b24bd3f51f97c144034d88ec08a7
SOURCEb5fd23512d1140b51f0e59d26af3a403fc26b487d0ab043475424708bd2492a4
EXITea7a5c8a143f2cfd717c9e799eb61635c4a0bfe0b21944dc0367742dc347c16f

No additional native run was used for independent review.
