structure selftest = struct
open HolKernel boolLib aiLib testutils
structure D=hhLearnDelta
fun check label okay=(tprint label;if okay then OK()else die label)
val _=check "packed reads: literal endian, all bytes and invalid index parity"
  (D.test_packed_read_values())
val _=check "packed reads: filled/closed fences and IRQ abort/refund"
  (D.test_packed_read_fences())
val _=check "packed reads: complete old decimal/work/output/IRQ ledgers"
  (D.test_packed_read_ledgers())
val _=check "packed reads: public V2 counts, projection and bytes stay exact"
  (D.test_packed_read_public())
val _=check "packed reads: malformed numeric payload keeps exact failure"
  (D.test_packed_read_malformed())
val _=if OS.Process.getEnv "HHDELTA_PACKED_READ_MICRO"=SOME "1" then
  D.test_packed_read_micro() else ()
val _=print "PACKED_READ_COMPLETE 5\n"
end
