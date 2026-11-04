val config : prover_config =
  {name = "fixture", version_args = ["--version"], parse_version = SOME,
   tested_versions = ["v1"], mk_command = fn path => fn _ => (path, []),
   parse_output = fn _ => (RunFailure "no status", NONE)};
val finished = ref false;
val interrupted = ref false;
val worker = Thread.fork (fn () =>
  ((Thread.setAttributes [Thread.InterruptState Thread.InterruptAsynch];
    test_call config)
   handle Thread.Interrupt => interrupted := true;
   finished := true), []);
fun await _ 0 = raise Fail "public probe interrupt timed out"
  | await pred n = if pred () then () else
      (OS.Process.sleep (Time.fromMilliseconds 10); await pred (n-1));
val _ = await (fn () => OS.FileSys.access ("probe-ready", [])) 200;
val input = TextIO.openIn "probe-ready";
val SOME line = TextIO.inputLine input;
val _ = TextIO.closeIn input;
val SOME pid = Int.fromString line;
val _ = Thread.interrupt worker;
val _ = await (fn () => !finished) 200;
fun gone () =
  ((Posix.Process.kill
      (Posix.Process.K_PROC (Posix.Process.wordToPid (SysWord.fromInt pid)),
       Posix.Signal.fromWord 0w0); false)
   handle OS.SysErr (_, SOME e) => OS.errorName e = "ESRCH");
val _ = if !interrupted andalso gone () then
          print "public interruption reaped probe\n"
        else raise Fail "public probe interruption leaked child";
