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
