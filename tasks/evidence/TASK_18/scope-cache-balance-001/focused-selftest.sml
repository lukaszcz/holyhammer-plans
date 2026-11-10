structure selftest = struct
open HolKernel testutils
structure D=hhLearnDelta
val checks=ref 0
fun check label value=(checks:= !checks+1;tprint label;
  if value then OK() else die label)
val _=check "old Sparse semantics" (D.test_scope_proofs_semantics())
val _=check "old Sparse collision" (D.test_scope_proofs_collision())
val _=check "old Sparse work" (D.test_scope_proofs_work())
val _=check "old Sparse hooks" (D.test_scope_proofs_hooks())
val _=check "old Sparse limits" (D.test_scope_proofs_limits())
val _=check "old Sparse allocation" (D.test_scope_proofs_allocation())
val _=check "old Sparse replacement" (D.test_scope_proofs_replacement())
val _=check "old Sparse publication" (D.test_scope_proofs_publication())
val _=check "old Dense semantics" (D.test_dense_scope_semantics())
val _=check "old Dense admission" (D.test_dense_scope_admission())
val _=check "old Dense guards" (D.test_dense_scope_guards())
val _=check "old Dense publication" (D.test_dense_scope_publication())
val _=check "packed Dense semantics" (D.test_packed_dense_semantics())
val _=check "packed Dense admission" (D.test_packed_dense_admission())
val _=check "packed Dense guards" (D.test_packed_dense_guards())
val _=check "packed Dense publication" (D.test_packed_dense_publication())
val _=check "packed Dense lifecycle" (D.test_packed_dense_lifecycle())
val _=check "old Compact capacity" (D.test_compact_scope_capacity())
val _=check "old Compact work" (D.test_compact_scope_work())
val _=check "old Compact publication" (D.test_compact_scope_publication())
val _=check "old Compact lifecycle" (D.test_compact_scope_lifecycle())
val _=check "balanced scopes capacity" (D.test_balanced_scope_capacity())
val _=check "balanced scopes semantics" (D.test_balanced_scope_semantics())
val _=check "balanced scopes guards" (D.test_balanced_scope_guards())
val _=check "balanced scopes publication" (D.test_balanced_scope_publication())
val _=check "balanced scopes lifecycle" (D.test_balanced_scope_lifecycle())
val _=print("BALANCED_SCOPE_CHECKS "^Int.toString(!checks)^"\n")
end
