val mutex = Mutex.mutex ();
val _ = Mutex.lock mutex;
val started = ref false;
val finished = ref false;
val interrupted = ref false;
val worker = Thread.fork (fn () =>
  ((Thread.setAttributes [Thread.InterruptState Thread.InterruptAsynch];
    started := true;
    with_mutex mutex (fn () => ()))
   handle Thread.Interrupt => interrupted := true;
   finished := true), []);
fun await _ 0 = raise Fail "blocked mutex test timed out"
  | await pred n = if pred () then () else
      (OS.Process.sleep (Time.fromMilliseconds 10); await pred (n-1));
val _ = await (fn () => !started) 200;
val _ = OS.Process.sleep (Time.fromMilliseconds 100);
val _ = Thread.interrupt worker;
val _ = Mutex.unlock mutex;
val _ = await (fn () => !finished) 200;
val available = Mutex.trylock mutex;
val _ = if available then Mutex.unlock mutex else ();
val _ = if !interrupted andalso available then print "blocked mutex released\n"
        else raise Fail "blocked mutex lost on interrupt";
