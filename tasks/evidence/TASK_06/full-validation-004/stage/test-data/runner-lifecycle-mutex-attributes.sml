val _ = Thread.setAttributes [Thread.EnableBroadcastInterrupt false];
val mutex = Mutex.mutex ();
val ready = ref false;
val stop = ref false;
val finished = ref false;
val interrupted = ref false;
val consistent = ref true;
fun attrs_match () =
  let val attrs = Thread.getAttributes () in
    List.exists (fn Thread.EnableBroadcastInterrupt b => b = test_broadcast
                  | _ => false) attrs andalso
    List.exists (fn Thread.InterruptState s => s = test_state | _ => false)
      attrs
  end;
val worker = Thread.fork (fn () =>
  let
    val _ = Thread.setAttributes [Thread.InterruptState test_state,
                                 Thread.EnableBroadcastInterrupt test_broadcast]
    val _ = consistent := attrs_match ()
    fun loop () =
      if !stop then ()
      else (Thread.testInterrupt ();
            OS.Process.sleep (Time.fromMilliseconds 10); loop ())
    val _ =
      (with_mutex mutex (fn () =>
        (consistent := (!consistent andalso attrs_match ()); ready := true;
          loop ()))
       handle Thread.Interrupt => interrupted := true)
    val _ = consistent := (!consistent andalso attrs_match ())
  in finished := true end, []);
fun await _ 0 = raise Fail "attribute test timed out"
  | await pred n = if pred () then () else
      (OS.Process.sleep (Time.fromMilliseconds 10); await pred (n-1));
val _ = await (fn () => !ready) 200;
val _ = Thread.broadcastInterrupt ();
val _ = OS.Process.sleep (Time.fromMilliseconds 150);
val _ = if test_broadcast then await (fn () => !finished) 200
        else (if !finished orelse !interrupted then
                raise Fail "disabled broadcast was delivered"
              else (); stop := true; await (fn () => !finished) 200);
val available = Mutex.trylock mutex;
val _ = if available then Mutex.unlock mutex else ();
val _ = if !consistent andalso available andalso
           (!interrupted = test_broadcast)
        then print "mutex attributes and broadcast verified\n"
        else raise Fail "mutex attributes or delivery changed";
