# Independent direct V2 serializer source review

Status: APPROVED standalone serializer and numeric oracle for final owner
integration/review. No findings. Actual compilation/execution remain pending.

Verified SOURCE.json
`81b24b4d9c7691dface2a430bcc82f62200bd6ae0455eee2c9894b62e99458af`,
serializer `798c1e381e3a39a94a1fc52196759aa49a9309e3e13439e4723d3583223503e9`,
numeric hook `c067b3828ddd3a849f580f3aa615e84113dc1cbb1d97e1033120318d616ca233`
and assertion `cc4127d5a5de5d6ece2263bda3d81deb6eb0848b0f0d442f7cf38502a3ef394d`.
The V2Encoding type/API matches the owner's current header; copied earlier
builder bodies are provenance, not acceptance of unfinished ownership code.

The serializer retains original eight-table order and constructor/scalar
grammar. Exactly atom-bearing fields pass through atom_id; bound/type/term/
goal/binding/document/descriptor IDs retain their own domains. No second
arena, per-node string/list collection or remapping copy is created.

The checked owner size includes the 52-byte minimum envelope/table counts.
spend_bytes precedes the exact CharArray allocation and separately precedes
the final immutable string copy. Writes check their bounds; planned prefix
and final positions must agree exactly. The CRC table receives the existing
4096-byte scratch reservation and is released after captured success or
failure. CRC polynomial/init/final complement and eight lowercase hex digits
match the existing decoder. Close runs only after the final string exists;
an exception aborts the unpublished plan, rather than promising plan reuse.
Owner integration must preserve its known CRC headroom.

Signed feature emission uses '~' and Word magnitude, avoiding negating
Int.minInt in the signed Int domain. Zero, positive/negative digit counts
and backward emission stay inside the checked interval. UInt32 field bounds
use IntInf; no oversized default-Int literal is required. Atom remapping is
performed while writing, without changing table/reference order.

The numeric fixture feeds the actual serializer zero, signed decimal digit
transitions and available Int.minInt/maxInt. It compares each actual framed
numeric field against Int.toString, verifies the independently summed 127-byte
fixed layout and exact total size, and invokes the existing syntax parser
for CRC and numeric roundtrip. Its nonidentity atom map is checked in
descriptor, type and free-term fields; close must run exactly once. The arena
is deliberately syntax-only and does not assert semantic goal/admission trust.

This adds one actual serializer oracle to the untouched 298 checks and five
approved helper checks, for 304 expected assertions. No production public
signature, admission rule, limit or corpus changes. No native, build, extra
compile stage or qualification was performed during this review.
