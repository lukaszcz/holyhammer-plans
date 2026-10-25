(* Independent boundary qualification against the same copied clock source.
   The deliberate reader delay is NOT a corpus/profile timing observation. *)
open HolKernel testutils;
fun check label p = (tprint label; if p then OK () else die label);
val _ = List.app (fn path => print ("HHREFPARENT " ^ path ^ "\n"))
  (PolyML.SaveState.showHierarchy ());
val original_reader = !TheoryReader.load_thydata_fn;
val reader_delays = ref 0;
val _ = TheoryReader.load_thydata_fn := (fn args => let
  val dict = original_reader args
  val _ = OS.Process.sleep (Time.fromMilliseconds 500)
  val _ = reader_delays := !reader_delays + 1
  in dict end);
val context_dir = valOf (OS.Process.getEnv "HHREF_CONTEXT_DIR");
val _ = loadPath := context_dir :: !loadPath;
val _ = load "hhDeltaContext";
val initial = HHRefreshClock.snapshot ();
val _ = check "fresh ordinary loading installs clocks before imports"
  (#bootstrap_seconds initial > 0.0 andalso #hook_calls initial = 0);
val _ = load "gcdTheory";
val final = HHRefreshClock.snapshot ();
val _ = check "hook call count follows the actual imported reader"
  (!reader_delays > 0 andalso #hook_calls final = !reader_delays);
val _ = check "clock excludes the deliberately delayed original reader"
  (#hook_seconds final > 0.0 andalso
   #hook_seconds final < Real.fromInt (!reader_delays) * 0.25);
val _ = check "bootstrap remains the module construction duration"
  (Real.compare (#bootstrap_seconds initial,
     #bootstrap_seconds final) = EQUAL);
val _ = print ("HHREFBOUNDARY delayed_readers=" ^
  Int.toString (!reader_delays) ^ " charged_hook_seconds=" ^
  Real.toString (#hook_seconds final) ^ "\n");
