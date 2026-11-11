structure selftest = struct
open HolKernel boolLib aiLib testutils
structure D=hhLearnDelta
fun check label okay=(tprint label;if okay then OK()else die label)
val _=check "feature hash sets: signed, duplicate and 512-element old parity"
  (D.test_feature_hash_set_values())
val _=check
  "feature hash sets: legacy hashing callbacks and errors stay ordered"
  (D.test_feature_hash_set_callbacks())
val _=check
  "feature hash sets: all three paths preserve public bytes and counts"
  (D.test_feature_hash_set_public())
val _=check "feature hash sets: checked V2 numeric mismatch stays malformed"
  (D.test_feature_hash_set_malformed())
val _=print "FEATURE_HASH_SET_COMPLETE 4\n"
end
