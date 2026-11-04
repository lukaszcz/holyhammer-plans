val process = start_process "/bin/true" [] 2.0;
val finished = ref false;
val interrupted = ref false;
val worker = Thread.fork (fn () =>
  ((Thread.setAttributes [Thread.InterruptState Thread.InterruptAsynch];
    ignore (#wait process ()))
   handle Thread.Interrupt => interrupted := true;
   finished := true), []);
fun await _ 0 = raise Fail "reap test timed out"
  | await pred n = if pred () then () else
      (OS.Process.sleep (Time.fromMilliseconds 10); await pred (n-1));
val _ = await (fn () => OS.FileSys.access ("reap-marker", [])) 200;
val _ = Thread.interrupt worker;
val _ = await (fn () => !finished) 200;
val calls_after = !test_reap_calls;
val result = #wait process ();
val _ = if !interrupted andalso #status result = Posix.Process.W_EXITED
           andalso !test_reap_calls = calls_after
        then print "reap status retired before interruption\n"
        else raise Fail "reaped child was waited twice";
