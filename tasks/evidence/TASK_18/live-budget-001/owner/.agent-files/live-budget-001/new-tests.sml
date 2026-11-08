(* The allowance is private bookkeeping fuel. Exercise the old boundary
   directly without manufacturing a large goal corpus, and separately
   compare complete mandatory public ledgers on real validated goals. *)
val live_budget_edge = D.test_live_past_fixed 524288
val live_budget_scaled = D.test_live_past_fixed 524289
val _ = check "codec live budget: bounded input scales past old fixed cap"
  (live_budget_edge=(4194304,false,false,true) andalso
   live_budget_scaled=(4194312,true,true,true))
val live_budget_forced = D.test_live_budget 4194304
  (fn () => D.test_live_past_fixed 524289)
val live_budget_zero = D.test_live_budget 0
  (fn () => live_run true live_texts)
val _ = check "codec live budget: explicit old and zero caps still fall back"
  (live_budget_forced=(4194304,false,false,true) andalso
   #types live_budget_zero=3 andalso #constants live_budget_zero=3 andalso
   live_checks(live_budget_zero,live_plain))
val live_budget_plain = live_run false live_texts
val live_budget_plain_debits = D.test_live_debits ()
val live_budget_shared = live_run true live_texts
val live_budget_shared_debits = D.test_live_debits ()
val _ = check "codec live budget: all mandatory public debits stay exact"
  (live_budget_plain_debits=live_budget_shared_debits andalso
   #types live_budget_shared=1 andalso #constants live_budget_shared=1 andalso
   live_checks(live_budget_shared,live_budget_plain))
val (live_budget_index,live_budget_expansion,_,_,_) =
  live_budget_shared_debits
fun live_budget_limit_result budget index expansion =
  ((D.test_live_budget budget (fn () => D.test_live_limits (index,expansion)
      (fn () => live_run true live_texts)); NONE)
    handle D.CodecFailure error => SOME error)
val _ = check "codec live budget: exact public index bound is unchanged"
  (live_budget_index>0 andalso List.all (fn budget =>
    live_budget_limit_result budget live_budget_index 4000000=NONE andalso
    live_budget_limit_result budget (live_budget_index-1) 4000000=
      SOME (D.Resource "index work")) [0,8388608])
val _ = check "codec live budget: exact public expansion bound is unchanged"
  (live_budget_expansion>0 andalso List.all (fn budget =>
    live_budget_limit_result budget 8000000 live_budget_expansion=NONE andalso
    live_budget_limit_result budget 8000000 (live_budget_expansion-1)=
      SOME (D.Resource "expansion work")) [0,8388608])
val live_budget_steps = ref 0
val _ = D.test_live_step_probe (fn () =>
  (live_budget_steps := !live_budget_steps+1;
   if !live_budget_steps=5 then raise Interrupt else ()))
val live_budget_interrupted = Exn.capture (fn () =>
  D.test_live_budget 8388608 (fn () => live_run true live_texts)) ()
val _ = D.test_live_step_probe (fn () => ())
val live_budget_recovered = live_run true live_texts
val _ = check "codec live budget: private-step Interrupt aborts and recovers"
  ((case live_budget_interrupted of Exn.Exn Interrupt => true | _ => false)
   andalso !live_budget_steps=5 andalso #types live_budget_recovered=1 andalso
   #constants live_budget_recovered=1 andalso
   live_checks(live_budget_recovered,live_budget_plain) andalso
   D.test_live_debits ()=live_budget_plain_debits)
val _ = check "codec live budget: scaled memo still permanently fences drift"
  (D.test_live_fence () andalso live_drift ())

