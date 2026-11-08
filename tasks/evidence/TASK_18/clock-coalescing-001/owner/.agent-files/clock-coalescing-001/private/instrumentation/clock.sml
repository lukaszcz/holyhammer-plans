(* Benchmark-only QUse declarations, inserted after uninterruptible.
   The Foreign clock and thread fields require retained native-probe coverage. *)
val benchmark_clock = ref (NONE : Time.time option)
val benchmark_main = ref (NONE : PolyThread.Thread.thread option)
val benchmark_last = ref Time.zeroTime
val benchmark_excluded = ref Time.zeroTime
val benchmark_ordinary_time = ref Time.zeroTime
val benchmark_depth = ref 0
val benchmark_mask = ref 0
val benchmark_begins = ref 0
val benchmark_ends = ref 0
val benchmark_charge_begins = ref 0
val benchmark_charge_ends = ref 0
val benchmark_valid = ref true
val benchmark_pools = ref ([] : (unit -> bool) list)
val benchmark_pool_names = ref ([] : string list)
fun benchmark_registered_pools () = rev (!benchmark_pool_names)
fun benchmark_register_pool name check =
  if List.exists (fn n => n=name) (!benchmark_pool_names) then
    raise Fail "duplicate benchmark pool guard"
  else (benchmark_pool_names := name :: !benchmark_pool_names;
        benchmark_pools := check :: !benchmark_pools)
fun benchmark_threads () = #threadsTotal (PolyML.Statistics.getLocalStats ())
fun benchmark_runtime_idle (total,signals) = total=2 andalso signals=1
fun benchmark_is_main () = case !benchmark_main of
    NONE => false
  | SOME thread => PolyThread.Thread.equal (thread, PolyThread.Thread.self ())
fun benchmark_quiet () =
  let val stats = PolyML.Statistics.getLocalStats ()
  in benchmark_runtime_idle (#threadsTotal stats,#threadsWaitSignal stats)
     andalso PolyThread.Thread.benchmark_no_children () andalso
     List.all (fn check => check ()) (!benchmark_pools) end
fun benchmark_guard () = benchmark_is_main () andalso benchmark_quiet ()
fun benchmark_can_export () = benchmark_quiet () andalso
  not (Option.isSome (!benchmark_clock)) andalso
  !benchmark_depth=0 andalso !benchmark_mask=0 andalso !benchmark_valid
fun benchmark_begin () = uninterruptible (fn _ =>
  case !benchmark_clock of SOME _ => raise Fail "clock already started"
  | NONE =>
    (benchmark_main := SOME (PolyThread.Thread.self ());
     if benchmark_guard () then () else raise Fail "nonquiescent entry";
     benchmark_clock := SOME (hhPostColdMonotonic.now ())))
fun benchmark_tick_impl () =
  let val now = case !benchmark_clock of
          NONE => raise Fail "missing benchmark clock"
        | SOME clock => Time.- (hhPostColdMonotonic.now (),clock)
      val _ = if benchmark_is_main () andalso
                     not (Time.< (now,!benchmark_last)) then ()
              else (benchmark_valid := false;
                    raise Fail "concurrent/nonmonotonic benchmark clock")
      val delta = Time.- (now,!benchmark_last)
      val _ = if !benchmark_depth > 0 then
        benchmark_ordinary_time := Time.+ (!benchmark_ordinary_time,delta)
        else ()
      val _ = if !benchmark_depth > 0 andalso !benchmark_mask = 0 then
        benchmark_excluded := Time.+ (!benchmark_excluded,delta) else ()
  in benchmark_last := now end
fun benchmark_tick () = benchmark_tick_impl () handle exn =>
  (benchmark_valid := false; PolyML.Exception.reraise exn)
(* A positive mask stays charged across nested charge boundaries. Check
   ownership there without sampling an unchanged accounting predicate. *)
fun benchmark_require_main () =
  if benchmark_is_main () then ()
  else (benchmark_valid := false;
        raise Fail "concurrent/nonmonotonic benchmark clock")
fun benchmark_scope_with_tick finish_tick ordinary f =
  uninterruptible (fn restore =>
  if not (Option.isSome (!benchmark_clock)) then restore f
  else let
    val _ = if ordinary orelse !benchmark_mask=0 then benchmark_tick ()
            else benchmark_require_main ()
    val _ = if ordinary then
        (benchmark_depth := !benchmark_depth + 1;
         benchmark_begins := !benchmark_begins + 1)
      else (benchmark_mask := !benchmark_mask + 1;
            benchmark_charge_begins := !benchmark_charge_begins + 1)
    val result = (Result (restore f) handle exn => Raised exn)
    val closed = (Result
      (if ordinary orelse !benchmark_mask=1 then finish_tick ()
       else benchmark_require_main ()) handle exn =>
      (benchmark_valid := false; Raised exn))
    val _ = if ordinary then
        (benchmark_depth := !benchmark_depth - 1;
         benchmark_ends := !benchmark_ends + 1)
      else (benchmark_mask := !benchmark_mask - 1;
            benchmark_charge_ends := !benchmark_charge_ends + 1)
    val _ = case result of Raised _ => benchmark_valid := false | _ => ()
  in case result of Raised exn => PolyML.Exception.reraise exn
     | Result value => (case closed of Result () => value
         | Raised exn => PolyML.Exception.reraise exn) end)
fun benchmark_scope ordinary f =
  benchmark_scope_with_tick benchmark_tick ordinary f
fun benchmark_ordinary f = benchmark_scope true f
fun benchmark_charge f = benchmark_scope false f
fun benchmark_snapshot () = uninterruptible (fn _ =>
  let val _ = benchmark_tick ()
      val stats = PolyML.Statistics.getLocalStats ()
      val threads = #threadsTotal stats
      val signals = #threadsWaitSignal stats
      val main = benchmark_is_main ()
      val pools = List.all (fn check => check ()) (!benchmark_pools)
      val active = !benchmark_depth + !benchmark_mask
      val valid = !benchmark_valid andalso active=0 andalso
        !benchmark_begins = !benchmark_ends andalso
        !benchmark_charge_begins = !benchmark_charge_ends andalso
        benchmark_runtime_idle (threads,signals) andalso main andalso pools andalso
        PolyThread.Thread.benchmark_no_children ()
  in {elapsed= !benchmark_last, excluded= !benchmark_excluded,
      ordinary= !benchmark_ordinary_time, valid=valid, active=active,
      begins= !benchmark_begins, ends= !benchmark_ends,
      charge_begins= !benchmark_charge_begins,
      charge_ends= !benchmark_charge_ends,
      threads=threads, signals=signals, main=main, pools=pools} end)
