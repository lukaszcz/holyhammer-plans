val raw_refs_recipe = v2c_change_docs v2c_raw
  [(0,V2CAnonymous 0,["f","g"],
    mk_fast_set Int.compare [hash_string "f",hash_string "g"])]
  (#rows v2c_raw)
val raw_refs_wire = v2c_owner raw_refs_recipe
val _ = check "V2 raw references: owned/wire hash, text and wire agree"
  (D.test_raw_refs_equivalence raw_refs_wire)
val _ = check "V2 raw references: checked view and owned bounds agree"
  (D.test_raw_refs_bounds raw_refs_wire)
val _ = check "V2 raw references: malformed IDs/count/order fail upfront"
  (D.test_raw_refs_prevalidation raw_refs_wire)
