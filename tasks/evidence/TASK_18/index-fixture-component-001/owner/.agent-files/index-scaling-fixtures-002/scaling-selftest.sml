val _ = check "exact index: full hashes filter hints, collisions stay exact"
  (D.test_exact_index_hints ())
val _ = check "exact index: growth, bounded failure and Interrupt recovery"
  (D.test_exact_index_growth ())
