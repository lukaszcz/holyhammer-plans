(* Qualification only: no corpus or timed matrix. Run via hol run selftest. *)
open HolKernel testutils;
fun check label p = (tprint label; if p then OK () else die label);
val before_clock = HHRefreshClock.snapshot ();
val environment = Context.snapshot ();
val _ = check "neutral clock starts with saved positive bootstrap / no imports"
  (#bootstrap_seconds before_clock > 0.0 andalso
   Real.isFinite (#bootstrap_seconds before_clock) andalso
   #hook_calls before_clock = 0 andalso
   Real.compare (#hook_seconds before_clock,0.0) = EQUAL);
val _ = check "neutral clock image is code only"
  (CodeOnlyEnd.unprepared () andalso
   not (Option.isSome (!CodeOnlyStart.witness)));
val _ = List.app (fn _ => ignore (HHRefreshClock.snapshot ()))
  (List.tabulate (1000,fn i => i));
val after_reads = HHRefreshClock.snapshot ();
val _ = check "snapshots are inert and do not capture contexts or libraries"
  (PolyML.pointerEq (environment,Context.snapshot ()) andalso
   CodeOnlyEnd.unprepared () andalso
   Real.compare (#bootstrap_seconds before_clock,
     #bootstrap_seconds after_reads) = EQUAL andalso
   #hook_calls after_reads = 0 andalso
   Real.compare (#hook_seconds after_reads,0.0) = EQUAL);
val timer = Timer.startRealTimer ();
val _ = load "gcdTheory";
val import_seconds = Time.toReal (Timer.checkRealTimer timer);
val after_import = HHRefreshClock.snapshot ();
val _ = check "imports publish only incremental witness and index clocks"
  (#hook_calls after_import > 0 andalso
   #hook_seconds after_import > 0.0 andalso
   #hook_seconds after_import <= import_seconds andalso
   Real.compare (#bootstrap_seconds before_clock,
     #bootstrap_seconds after_import) = EQUAL andalso
   CodeOnlyEnd.unprepared ());
val _ = print ("HHREFCLOCK bootstrap=" ^
  Real.toString (#bootstrap_seconds after_import) ^ " hook=" ^
  Real.toString (#hook_seconds after_import) ^ " calls=" ^
  Int.toString (#hook_calls after_import) ^ "\n");
