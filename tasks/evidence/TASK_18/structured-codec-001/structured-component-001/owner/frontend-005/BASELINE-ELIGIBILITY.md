# Rank fixture baseline eligibility correction

The fixture's captured fact universe is a, alias, b and pure. Both a-bearing
proofs use the COMPLETE dependency set [a, alias]. hhNB.targets rejects a
proof if any complete premise lacks a baseline identity, before filtering
pure logic. The earlier fixture supplied only a/b, so attach_count_rows
correctly removed the a counts for those ineligible proofs.

The corrected baseline includes each exact D.fact_identity from the fresh
v2c_target capture. Alias retains its own name/identity and shares a's baseline
document because both names bind ADD_CLAUSES. The known pure TRUTH fact has a
separate baseline document and pure=true. Candidate a/b remain nonpure.
Pool [a,b], query y, source observations/dependencies and supplied count rows
remain unchanged. The original strong assertion still requires V1rank=V2rank
and exact [a,b]. All complete fixture premises are now resolvable, so the
learned y incidence for a survives admission; b has no y incidence.

Product, NB code, source observations, count/DF values and authority policy
are unchanged. The original public-native001 failure and all prior frozen
epochs remain immutable. No diagnostic/native run was performed for this fix.
