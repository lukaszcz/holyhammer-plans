# Independent streaming goal-length helper review

Status: APPROVED frozen implementation scope, no findings. Fixture/full-source
and execution review remain pending; this is not the completed component gate.

Verified HELPER-SOURCE
`83145efa2bc08af6f10e79ef1d846754062be926792947359fcca992dcfda707`,
all three declared pins, whole D14abb5c0 and exact production patchbe2ce587
against pinned A43140287. The original materializer oraclebc82ddb2 is byte
identical to that committed source. Current A's later atom-hash merge is
separate from this helper's baseline and not used to manufacture its diff.

The entire old true renderer body is literally unchanged after removing its
dead materialize selector/false alternative and corresponding argument. Its
SOME wrapper, decimal calls, sequence/output checks and expanded-byte calls
remain exact. The new length-only walk avoids recipe/field/reversal/decimal
string collections; it still performs scalar IntInf arithmetic and does not
claim literally zero heap allocation.

Framing arithmetic matches the old sequence_size: each field contributes its
length plus decimal-length digits and colon; tags, nodes, hyp and goal-dag
frames are included exactly once. All numbers reaching unsigned_digits are
nonnegative checked atom/recipe lengths, local IDs or unsigned Bound indices.
IntInf accumulation preserves large intermediate sums without machine-int
overflow or premature output-limit checks.

The walk uses the same per-root epoch/local-ID domains, marked step before
lookup, ID-before-mark publication, inclusive depth limit and postorder
numbering. Oper reserves parent fields before any child, traverses every
argument in order, then rereads completed local IDs without another typ
visit. Parent atom/decimal fields therefore retain the old step positions.
Other constructors visit children in the old order and reserve before field
size evaluation. Per-node output size still precedes local-ID limit checks.

Virtual scratch exactly retains192+96*field_count per definition, cumulative
until the original success release, plus hypothesis96*n+32 before traversal.
The nodes aggregate cap is delayed until the complete hypothesis/conclusion
walk. Hypothesis decimal steps follow that nodes check; conclusion decimal
step is last, followed by the outer goal frame check. Extra assigned-ID bounds
checks cannot change valid checked-arena behavior; malformed child references
already fail in the same first traversal. No cap, depth/work/output guard,
current fence or true-path behavior is relaxed.

Required final tests should compare against the exact old private materializer
for lengths and true text plus virtual scratch/work/competing failure and
Interrupt order, including shared nodes, hypotheses, wide Oper fields and
numeric digit transitions. This review does not approve uncompleted fixture
coverage or infer speedup from source. No product edit, native child, build,
inventory or corpus qualification was performed.
