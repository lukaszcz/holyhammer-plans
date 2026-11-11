structure selftest = struct
open HolKernel boolLib aiLib testutils
structure D=hhLearnDelta
fun check label result=(tprint label;if result then OK() else die "failed")
val _=check "stream fusion: pure output and bytes exact, actual work reduced"
  (D.test_stream_fusion_pure())
val _=check "stream fusion: foreign/replaced writer methods keep old path"
  (D.test_stream_fusion_foreign())
val _=check "stream fusion: probes retain full old callback/work/IRQ transcript"
  (D.test_stream_fusion_probed())
val _=check "stream fusion: same quotas and failure classes, safe saturation"
  (D.test_stream_fusion_limits())
val _=check "stream fusion: pure-path synchronous/pending IRQ refund and retry"
  (D.test_stream_fusion_interrupts())
val _=check "stream fusion: public wire/counts/projection and malformed checks"
  (D.test_stream_fusion_public())

val _=print "STREAM_FUSION_COMPLETE 6\n"
end
