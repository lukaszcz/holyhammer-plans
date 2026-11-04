val gate = Mutex.mutex (); val released = ref false; val entered = ref 0;
fun locked f = with_mutex gate f;
fun work _ _ _ = (locked (fn () => entered := !entered + 1);
 let fun loop () = if locked (fn () => !released) then 7
                   else (OS.Process.sleep (Time.fromMilliseconds 5); loop ())
 in loop () end);
fun make () = owned_async ~1 false 10.0 work;
fun until f n = if f () then () else if n=0 then raise Fail "barrier timeout"
 else (OS.Process.sleep (Time.fromMilliseconds 10); until f (n-1));
val first = List.tabulate (16, fn _ => make ());
val _ = until (fn () => locked (fn () => !entered = 16)) 300;
val handles = first @ List.tabulate (8, fn _ => make ());
val _ = if !owned_slots = 24 andalso !owned_workers = 16 then ()
        else raise Fail "admission bounds";
val queued = List.nth (handles, 23); val _ = #kill queued ();
val _ = if #wait queued () = ~1 then () else raise Fail "queued cancel";
val _ = locked (fn () => released := true);
val values = map (fn h => #wait h ()) handles;
val _ = if length (List.filter (fn x => x=7) values) = 23 then ()
        else raise Fail "queued workers";
val _ = until (fn () => !owned_slots=0 andalso !owned_workers=0) 300;
val _ = locked (fn () => (released := false; entered := 0));
val blockers = List.tabulate (16, fn _ => make ());
val _ = until (fn () => locked (fn () => !entered = 16)) 300;
val timed = owned_async ~1 false 0.05 work;
val _ = if #wait timed () = ~1 then () else raise Fail "queue timeout";
val _ = locked (fn () => (released := true));
val _ = List.app (fn h => ignore (#wait h ())) blockers;
val _ = until (fn () => !owned_slots=0 andalso !owned_workers=0) 300;
val _ = locked (fn () => (released := false; entered := 0));
val saturated = List.tabulate (64, fn _ => make ());
val _ = until (fn () => locked (fn () => !entered = 16)) 300;
val overflow = make ();
val overflow_ok = ((ignore (#wait overflow ()); false)
                   handle Fail msg => msg = "prover owner capacity exhausted");
val _ = if overflow_ok then () else raise Fail "overflow";
val _ = locked (fn () => released := true);
val _ = List.app (fn h => ignore (#wait h ())) saturated;
val _ = until (fn () => !owned_slots=0 andalso !owned_workers=0) 300;
val broken = owned_async ~1 false 2.0
  (fn _ => fn _ => fn _ => raise Fail "injected work failure");
val failed = ((ignore (#wait broken ()); false)
              handle Fail text => text = "injected work failure");
val _ = if failed then () else raise Fail "work exception";
val _ = until (fn () => !owned_slots=0 andalso !owned_workers=0) 300;
val after = owned_async ~1 false 2.0 (fn _ => fn _ => fn _ => 19);
val _ = if #wait after () = 19 then () else raise Fail "readmission";
val _ = until (fn () => !owned_slots=0 andalso !owned_workers=0) 300;
val _ = print "PASS: bounded queue, cancellation, release and overflow\n";
