(* Untimed boot and import-order check; does not restore the M snapshot. *)
val _ = load "PublicMain";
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
val _ = print ("PRE_THEORY_COUNT=" ^ Int.toString
  (length (TheoryReader.bootstrap_names ())) ^ "\n")
val _ = load "numLib"
val _ = loadPath := lines (env "TASK07_PATHS") @ !loadPath
val theories = lines (env "TASK07_THEORIES")
val _ = if length theories=279 then () else raise Fail "theory count"
val _ = app (fn name => load (name ^ "Theory")) theories
val _ = print ("POST_THEORY_COUNT=" ^ Int.toString
  (length (TheoryReader.bootstrap_names ())) ^ "\n")
val expected = lines (env "HH_ALL_IMPORT_ORDER")
val boot = case TheoryReader.bootstrap_seal expected of SOME b => b
  | NONE => raise Fail "bootstrap seal unavailable"
val digest = TheoryReader.bootstrap_digest boot
val _ = print ("BOOTSTRAP_ROOT=" ^ digest ^ "\n")
val _ = if digest = env "HH_ALL_BOOT_DIGEST" then ()
        else raise Fail "trusted bootstrap root differs"
