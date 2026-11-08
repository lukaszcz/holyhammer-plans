# Independent structured-codec design review

Status: approved for implementation, design only. No blocking findings.

Reviewed DESIGN.md SHA256
`30f28568810da8202338614cf8cfa801197662602af7c9dddac7e1718b0955d2`,
then the explicit ID-domain clarification in revision SHA256
`df5b45fa177730e030543a4fe1bb8bf1a32e80fa1205c98b4e27f20398d978a7`,
against integration revision
`92bfb24e97a69b0c03f2793bea3a87e34a13abbc`, specifically Codec encoding,
goal validation, owner restoration, grouped encoding and snapshot decoding.
Read root and holyhammer AGENTS.md. No product files changed and no native
execution or build was performed.

## Exact quota equations

The equations match the existing encoder. A row has nine mandatory u32
fields, including its three vector counts: 36 bytes, plus the saved-subject
reference when present, numeric-feature text frames and premise/origin
references. A descriptor occupies 16 bytes plus an optional witness reference.
The owner envelope is 20 bytes, and each of its three tables contributes a
four-byte count. The grouped envelope plus groups marker and owner/stamp
counts occupies 32 bytes; each owner adds its four-byte text length and each
stamp occupies 16 bytes.

Using exactly the existing gather set, with cross-category exact equality,
is necessary and sufficient for the logical v1 wire length. Summing category
sizes separately would overcount. Per-owner work reconciliation must use the
individual logical owner length, and outer comparison accounting must use
the logical snapshot length. The design explicitly retains consumed work,
aggregate limits and physical-input limits, avoiding compressed-size budget
inflation and per-owner resets.

## Certificate and admission boundary

The proposed private arena and neutral/live certificates are workable.
Exact recipe identity can discharge context-independent shape/type checks;
bound-variable scope/type still depends on the root binder environment.
The design preserves that distinction, root boolean/hypothesis checks,
descriptor-specific arity registration, exact kernel readback and complete
captured saved-binding identity comparison. Context/generation/namespace
fences remain required at use and publication.

Convergence after frontend row validation is an appropriate boundary. The
existing retained/active folds and admission decisions can be shared without
moving v1 row validation or changing its error/debit order. One concrete
implementation detail was sent to the implementer: carry separate source-ID
and rebound-ID dimensions. Existing staged_by_source uses the source string
table dimension, whereas seen_premises uses the rebound intern dimension;
the shared interface must preserve these distinct index spaces and its
ordered rebound intern map. The implementer incorporated this clarification
into the reviewed revision; it requires no further design change.

## Implementation acceptance still outstanding

This review does not approve source or execution results. Source review must
verify private constructor reachability, certificate invalidation, precharge
before allocation, saturating unfolded work, and v1 operation order at the
actual extracted seam. Focused tests must cover the stated v1/v2 compatibility,
malformed inputs, quotas and stale-context cases before performance evidence
or default-v2 consideration. No performance gain is inferred from this design.
