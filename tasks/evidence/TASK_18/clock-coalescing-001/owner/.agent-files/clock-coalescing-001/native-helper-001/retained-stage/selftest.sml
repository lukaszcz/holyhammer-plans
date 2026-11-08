(* Actual private clock helper with deterministic time/stats fixtures.
   No runtime ABI, thread-pool or heap qualification is claimed here. *)
open testutils
structure ClockCoalescingSelftest =
struct
  structure RuntimePolyML = PolyML
  structure RuntimePolyThread = PolyThread
  structure PolyML =
  struct
    structure Exception = RuntimePolyML.Exception
    structure Statistics =
    struct
      fun getLocalStats () = {threadsTotal=2,threadsWaitSignal=1}
    end
  end
  structure PolyThread =
  struct
    structure Thread =
    struct
      open RuntimePolyThread.Thread
      fun benchmark_no_children () = true
    end
  end
  exception TickFault
  val timestamp = ref 0
  val reads = ref 0
  val fault : int option ref = ref NONE
  structure hhPostColdMonotonic =
  struct
    fun now () =
      (reads:= !reads+1;
       if !fault=SOME (!reads) then raise TickFault
       else Time.fromSeconds (IntInf.fromInt (!timestamp)))
  end
datatype 'a result = Result of 'a | Raised of exn
fun uninterruptible action =
  let
    val original = PolyThread.Thread.getAttributes ()
    fun interrupt (PolyThread.Thread.InterruptState _) = true
      | interrupt _ = false
    val deferred = PolyThread.Thread.InterruptState
      PolyThread.Thread.InterruptDefer ::
      List.filter (not o interrupt) original
    (* AsyncOnce prevents a second delivery while the exception handler
       restores the deferred state.  It preserves normal interruptibility. *)
    fun safe (PolyThread.Thread.InterruptState
        PolyThread.Thread.InterruptAsynch) =
          PolyThread.Thread.InterruptState PolyThread.Thread.InterruptAsynchOnce
      | safe attr = attr
    val restored = map safe original
    fun release (Result value) = value
      | release (Raised exn) = PolyML.Exception.reraise exn
    fun restore f =
      let val result =
            ((PolyThread.Thread.setAttributes restored;
              let val value = f ()
                  val _ = PolyThread.Thread.setAttributes deferred
              in Result value end)
             handle exn =>
               (PolyThread.Thread.setAttributes deferred; Raised exn))
      in release result end
    val result = ((PolyThread.Thread.setAttributes deferred;
                   Result (action restore)) handle exn => Raised exn)
    val _ = PolyThread.Thread.setAttributes original
  in release result end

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
  fun check label value =
    (tprint label; if value then OK () else die ("FAILED: " ^ label))
  fun balanced () = !benchmark_depth=0 andalso !benchmark_mask=0 andalso
    !benchmark_begins = !benchmark_ends andalso
    !benchmark_charge_begins = !benchmark_charge_ends
  fun reset () =
    if not (balanced ()) then raise Fail "test reset with active scope"
    else (timestamp:=0; reads:=0; fault:=NONE;
      benchmark_clock:=SOME Time.zeroTime;
      benchmark_main:=SOME (PolyThread.Thread.self ());
      benchmark_last:=Time.zeroTime; benchmark_excluded:=Time.zeroTime;
      benchmark_ordinary_time:=Time.zeroTime;
      benchmark_begins:=0; benchmark_ends:=0;
      benchmark_charge_begins:=0; benchmark_charge_ends:=0;
      benchmark_valid:=true)
  fun seconds value = Time.toSeconds value
  fun snapshot at = (timestamp:=at; benchmark_snapshot ())
  fun failure test = case Exn.capture test () of
      Exn.Exn error => SOME error | Exn.Res () => NONE
  fun tick_fault (SOME TickFault) = true | tick_fault _ = false
  exception BodyFailure
  fun body_failure (SOME BodyFailure) = true | body_failure _ = false
  fun interrupted (SOME Interrupt) = true | interrupted _ = false
  val entry_attributes = PolyThread.Thread.getAttributes ()

  val _ = reset ()
  val _ = benchmark_ordinary (fn () =>
    (timestamp:=1; benchmark_charge (fn () =>
      (timestamp:=2; benchmark_charge (fn () => timestamp:=3);
       timestamp:=4)); timestamp:=5))
  val first = snapshot 6
  val _ = check "coalesced helper nested charges retain exact union"
    (seconds (#excluded first)=2 andalso seconds (#ordinary first)=5)
  val _ = check "coalesced helper keeps all scopes while reducing samples"
    (#begins first=1 andalso #ends first=1 andalso
     #charge_begins first=2 andalso #charge_ends first=2 andalso
     !reads=5 andalso #valid first)

  val _ = reset ()
  val _ = benchmark_charge (fn () =>
    (timestamp:=1; benchmark_ordinary (fn () =>
      (timestamp:=2; benchmark_charge (fn () => timestamp:=3);
       timestamp:=4)); timestamp:=5))
  val second = snapshot 6
  val _ = check "coalesced helper samples ordinary inside nested masks"
    (seconds (#excluded second)=0 andalso seconds (#ordinary second)=3
     andalso !reads=5 andalso #begins second=1 andalso
     #charge_begins second=2 andalso #valid second)

  val _ = reset ()
  val _ = benchmark_ordinary (fn () =>
    (timestamp:=1; benchmark_ordinary (fn () => timestamp:=2);
     timestamp:=3))
  val third = snapshot 4
  val _ = check "coalesced helper preserves nested ordinary union samples"
    (seconds (#excluded third)=3 andalso seconds (#ordinary third)=3
     andalso !reads=5 andalso #begins third=2 andalso #valid third)

  val _ = reset ()
  val _ = benchmark_charge (fn () =>
    (timestamp:=1; benchmark_charge (fn () => timestamp:=2);
     timestamp:=3))
  val fourth = snapshot 4
  val _ = check "coalesced helper charges masks outside ordinary scopes"
    (seconds (#excluded fourth)=0 andalso seconds (#ordinary fourth)=0
     andalso !reads=3 andalso #charge_begins fourth=2 andalso #valid fourth)

  val _ = reset ()
  val skipped_close = ref 0
  val _ = benchmark_charge (fn () =>
    benchmark_scope_with_tick
      (fn () => (skipped_close:= !skipped_close+1; raise TickFault))
      false (fn () => ()))
  val _ = check "nested positive-mask boundary does not call clock hook"
    (!skipped_close=0 andalso !reads=2 andalso balanced ()
     andalso !benchmark_valid andalso !benchmark_charge_begins=2)

  val _ = reset ()
  val ordinary_close = ref 0
  val ordinary_fault = failure (fn () => benchmark_charge (fn () =>
    benchmark_scope_with_tick
      (fn () => (ordinary_close:= !ordinary_close+1; raise TickFault))
      true (fn () => ())))
  val _ = check "ordinary close tick faults inside a mask are retained"
    (tick_fault ordinary_fault andalso !ordinary_close=1 andalso balanced ()
     andalso not (!benchmark_valid) andalso !benchmark_begins=1)

  val _ = reset ()
  val close_fault = failure (fn () => benchmark_scope_with_tick
    (fn () => raise TickFault) false (fn () => ()))
  val _ = check "outer close tick fault always unwinds logical scope"
    (tick_fault close_fault andalso balanced ()
     andalso not (!benchmark_valid) andalso !benchmark_charge_begins=1)

  val _ = reset ()
  val primary = failure (fn () => benchmark_scope_with_tick
    (fn () => raise TickFault) false (fn () => raise BodyFailure))
  val _ = check "body failure retains priority over close tick failure"
    (body_failure primary andalso balanced () andalso
     not (!benchmark_valid))

  val _ = reset ()
  val primary_interrupt = failure (fn () => benchmark_scope_with_tick
    (fn () => raise TickFault) false (fn () => raise Interrupt))
  val _ = check "Interrupt retains priority and restores entry attributes"
    (interrupted primary_interrupt andalso balanced () andalso
     not (!benchmark_valid) andalso
     PolyThread.Thread.getAttributes () = entry_attributes)

  val _ = reset ()
  val _ = fault:=SOME 1
  val entry_fault = failure (fn () => benchmark_charge (fn () => ()))
  val _ = check "entry tick failure invalidates before opening a scope"
    (tick_fault entry_fault andalso balanced () andalso
     !benchmark_charge_begins=0 andalso not (!benchmark_valid))

  val _ = reset ()
  val _ = fault:=SOME 2
  val exit_fault = failure (fn () => benchmark_charge (fn () => ()))
  val _ = check "actual synthetic close clock fault unwinds balanced counts"
    (tick_fault exit_fault andalso balanced () andalso
     !benchmark_charge_begins=1 andalso not (!benchmark_valid))
  val _ = fault:=NONE
  val _ = benchmark_charge (fn () => ())
  val _ = check "later success cannot clear the failed epoch invalid flag"
    (balanced () andalso not (!benchmark_valid))

  val _ = reset ()
  val saved_main = !benchmark_main
  val wrong_entry = failure (fn () => benchmark_charge (fn () =>
    let
      val _ = benchmark_main:=NONE
      val result = Exn.capture (fn () => benchmark_charge (fn () => ())) ()
      val _ = benchmark_main:=saved_main
    in Exn.release result end))
  val _ = check "unsampled nested entry still rejects nonmain ownership"
    (Option.isSome wrong_entry andalso balanced () andalso
     !benchmark_charge_begins=1 andalso not (!benchmark_valid))

  val _ = reset ()
  val wrong_exit = failure (fn () => benchmark_charge (fn () =>
    let
      val result = Exn.capture (fn () => benchmark_charge
        (fn () => benchmark_main:=NONE)) ()
      val _ = benchmark_main:=saved_main
    in Exn.release result end))
  val _ = check "unsampled nested exit still rejects and unwinds counters"
    (Option.isSome wrong_exit andalso balanced () andalso
     !benchmark_charge_begins=2 andalso not (!benchmark_valid))

  val _ = reset ()
  val _ = benchmark_ordinary (fn () => timestamp:=2)
  val recovered = snapshot 3
  val _ = check "fresh synthetic epoch recovers without retained active scope"
    (#valid recovered andalso seconds (#excluded recovered)=2
     andalso balanced () andalso !reads=3)
end
