Native framing proof (admitted V2 arenas only)

L = captured_identity_limits.output = 134217728 (128MiB).
Wire cap =285212672; parsed atoms also require <=33554432-64 scratch.
Encoder atom adoption is checked against the physical wire cap. Thus an
atom frame is <=285212682. No node has more than two atom fields.

reserve_fields must succeed before field accumulation. Its existing
192+96*count expression itself is safe for the existing4194304 count cap;
success implies count<=349523, so Oper arity<=349521. Local IDs<4194304
have <=7digits and framed length<=9. A conservative complete node bound is
2*285212682 +349521*9 +3 =573571056 <1073741823 (31-bit signed maximum).
Other constructors have at most two atom fields and one numeric field,
or two numeric fields. Arbitrary Bound integers only affect a decimal
width (<=19 on63-bit); their framed width<=22. The unchanged unsigned
negative-number behavior and decimal step locations are preserved.

Hypotheses cells reserves32+96*count before any traversal, so count<=349525;
its complete framed-ID sum is <=3145730. Every emitted node first passes
the existing <=L guard. Its frame is <=L+10. Only the aggregate nodes sum
can grow past portable Int; it saturates at L+1 using a subtraction guard.
No early exception, skipped lookup, decimal step or reservation is added.
The existing nodes_size check still runs after all nodes and list reversal;
if it succeeds the exact nodes total was retained. Header framing then
fits <=2*L+39, also below31-bit maximum. All output check sites and errors
are unchanged. Renderer and global IntInf helpers remain unchanged.

Tests retain old oracle source files. Their synthetic size-event ledger
now normalizes only rejected (>limit) amounts to limit+1; those amounts
were not public results. Accepted sizes and every ledger position remain
exact. Existing scalar/LengthFixture parity tests cover bytes, callbacks,
limits and IRQs; two added checks force saturation and prove a later bad
child reference and all interruption cuts retain precedence over output.
