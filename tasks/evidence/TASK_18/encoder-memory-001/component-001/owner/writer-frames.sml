    fun with_fields tag maximum wire use = let
      val count = ref 0
      val charged = ref 32
      val _ = reserve 32
      fun one (owner,start,len) = let
        val _ = step ()
        val _ = if !count <= maximum then () else resource "frame count"
        val _ = count := !count+1
        val _ = reserve 128
        val _ = charged := !charged+128
      in {owner=owner,start=start,len=len}:frame_span end
      val values = scan_frames one wire
      val result = case values of t::rest =>
          if span_compare(t,view tag)=EQUAL then use rest else fail "frame tag"
        | [] => fail "empty frame"
      val _ = V2Syntax.release meter (!charged)
    in result end
    fun span_nat wire = let
      val amount = #len wire+64
      val _ = reserve amount
      val value = span_text wire
      val number = nat value
      val _ = V2Syntax.release meter amount
    in number end
