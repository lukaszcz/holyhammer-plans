(* Append inside the existing selftest; preserve all original assertions. *)
val _ = check "exact index: collisions preserve exact equality and work"
  (D.test_exact_index_collision ())
val _ = check "exact index: zero capacity and registration failure scan all"
  (D.test_exact_index_zero ())
val _ = check "exact index: cap1 preserves first unindexed suffix duplicate"
  (D.test_exact_index_suffix ())
val _ = check "exact index: mandatory reserve evicts and enforces its limit"
  (D.test_exact_index_eviction ())
val _ = check "exact index: indexed and suffix Interrupt recover safely"
  (D.test_exact_index_interrupt ())
