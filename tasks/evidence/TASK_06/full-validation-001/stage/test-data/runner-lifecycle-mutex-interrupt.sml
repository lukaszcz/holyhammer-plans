val mutex = Mutex.mutex ();
val finished = ref false;
val interrupted = ref false;
val worker = Thread.fork (fn () =>
  ((Thread.setAttributes [Thread.InterruptState Thread.InterruptAsynch];
    with_mutex mutex (fn () => ()))
   handle Thread.Interrupt => interrupted := true;
   finished := true), []);
fun await _ 0 = raise Fail "mutex test timed out"
  | await pred n = if pred () then () else
      (OS.Process.sleep (Time.fromMilliseconds 10); await pred (n-1));
val _ = await (fn () => OS.FileSys.access ("mutex-marker", [])) 200;
val _ = Thread.interrupt worker;
val _ = await (fn () => !finished) 200;
val available = Mutex.trylock mutex;
val _ = if available then Mutex.unlock mutex else ();
val _ = if !interrupted andalso available then print "mutex released safely\n"
        else raise Fail "mutex lost on interrupt";
