(* Recreate the saved base's reader order from the two-event kernel heap. *)
open HolKernel
fun env n = valOf (OS.Process.getEnv n)
fun lines p = let
  val f = TextIO.openIn p
  fun loop acc = case TextIO.inputLine f of NONE => rev acc
    | SOME s => if size s > 0 andalso String.sub(s,size s-1) = #"\n"
                then loop (String.substring(s,0,size s-1)::acc)
                else raise Fail "missing newline"
  val result = loop []
  val _ = TextIO.closeIn f
in result end
val initial=TheoryReader.witness_stats ()
val _ = print ("WITNESS_BASE\t" ^ Int.toString (#files initial) ^ "\t" ^
  IntInf.toString (#bytes initial) ^ "\t" ^ IntInf.toString (#read_us initial) ^
  "\t" ^ IntInf.toString (#hash_us initial) ^ "\t" ^
  IntInf.toString (#decode_us initial) ^ "\n")
val expected = QUse.trace_window "setup" (fn () =>
  lines (env "HH_ALL_IMPORT_ORDER"))
val _ = QUse.trace_window "setup" (fn () =>
  if #files initial = 2 andalso
     TheoryReader.bootstrap_names () = List.take (expected,2) then ()
  else raise Fail "kernel base reader order differs")
val _ = QUse.trace_window "setup" (fn () =>
  loadPath := lines (env "TASK07_PATHS") @ !loadPath)
val _ = QUse.trace_window "setup" (fn () =>
  app (fn n => let
    val name = n ^ "Theory"
    val paused = QUse.trace_pause ()
    val result = Exn.capture (fn () => load name) ()
    val _ = QUse.trace_resume paused
  in Exn.release result end) (List.take (expected,44)))
val _ = QUse.trace_window "setup" (fn () => print ("REPLAY_COUNT=" ^ Int.toString
  (length (TheoryReader.bootstrap_names ())) ^ "\n"))
val _ = QUse.trace_window "setup" (fn () =>
  if TheoryReader.bootstrap_names () = List.take(expected,44) then ()
  else raise Fail "base reader order differs")
val _ = print "COLD_REPLAY_VERIFIED\t2\t44\n"
val _ = QUse.trace_window "module" (fn () => load "PublicMain")
val _ = QUse.useScript "entry-run.sml"
