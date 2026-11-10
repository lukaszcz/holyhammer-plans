structure selftest = struct
open HolKernel testutils
structure D=hhLearnDelta
val checks=ref 0
fun check label value=(checks:= !checks+1;tprint label;
  if value then OK() else die label)
val _=check "sparse semantics" (D.test_scope_proofs_semantics())
val _=check "sparse collision" (D.test_scope_proofs_collision())
val _=check "sparse work" (D.test_scope_proofs_work())
val _=check "sparse hooks" (D.test_scope_proofs_hooks())
val _=check "sparse limits" (D.test_scope_proofs_limits())
val _=check "sparse allocation" (D.test_scope_proofs_allocation())
val _=check "sparse replacement" (D.test_scope_proofs_replacement())
val _=check "sparse publication" (D.test_scope_proofs_publication())
val _=check "old Dense semantics" (D.test_dense_scope_semantics())
val _=check "old Dense admission" (D.test_dense_scope_admission())
val _=check "old Dense guards" (D.test_dense_scope_guards())
val _=check "old Dense publication" (D.test_dense_scope_publication())
val _=check "packed Dense semantics" (D.test_packed_dense_semantics())
val _=check "packed Dense admission" (D.test_packed_dense_admission())
val _=check "packed Dense guards" (D.test_packed_dense_guards())
val _=check "packed Dense publication" (D.test_packed_dense_publication())
val _=check "packed Dense lifecycle" (D.test_packed_dense_lifecycle())
val _=print("PACKED_DENSE_CHECKS "^Int.toString(!checks)^"\n")
end
