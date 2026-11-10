  fun original_increment_cached_features reclaim (pool:count_hint_pool)
      meter prior_total counter fs = let
    val invalid=case numeric_core counter of NumericUniform _=>true
      | NumericClosed=>true | _=>false
    val _ = if invalid then
      ignore(clear_numeric_hints (SOME meter) counter) else ()
  in if prepare_count_features prior_total counter fs then
      List.app (fn _=>(!codec_restore_step) 50) fs
    else let
      val _ = ensure_numeric_hints reclaim pool meter counter (length fs)
      fun feature [] _ = () | feature(f::rest) i = let
        val _ = (!codec_restore_step) 50
        (* A callback can clear a hint or close a counter. Check the CURRENT
           authority kind; a hint never bypasses its ordinary error. *)
        val invalid=case numeric_core counter of NumericUniform _=>true
          | NumericClosed=>true | _=>false
        val _ = if invalid then
          ignore(clear_numeric_hints (SOME meter) counter) else ()
        val _ = if increment_hint counter i f then () else let
          val cell=increment_numeric_cell reclaim (SOME meter) counter f
        in remember_hint counter i f cell end
      in feature rest (i+1) end
    in feature fs 0 end end
