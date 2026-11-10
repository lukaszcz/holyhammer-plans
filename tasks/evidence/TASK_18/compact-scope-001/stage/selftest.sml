structure selftest=struct
open HolKernel testutils
structure D=hhLearnDelta
fun check label value=(tprint label;if value then OK() else die label)
val _=check "sparse semantics" (D.test_scope_proofs_semantics())
val _=check "sparse collision" (D.test_scope_proofs_collision())
val _=check "sparse work" (D.test_scope_proofs_work())
val _=check "sparse hooks" (D.test_scope_proofs_hooks())
val _=check "sparse limits" (D.test_scope_proofs_limits())
val _=check "sparse allocation" (D.test_scope_proofs_allocation())
val _=check "sparse replacement" (D.test_scope_proofs_replacement())
val _=check "sparse publication" (D.test_scope_proofs_publication())
val _=check "dense semantics" (D.test_dense_scope_semantics())
val _=check "dense admission" (D.test_dense_scope_admission())
val _=check "dense guards" (D.test_dense_scope_guards())
val _=check "dense publication" (D.test_dense_scope_publication())
val _=check "compact capacity" (D.test_compact_scope_capacity())
val _=check "compact work" (D.test_compact_scope_work())
val _=check "compact publication" (D.test_compact_scope_publication())
val _=check "compact lifecycle" (D.test_compact_scope_lifecycle())
end
