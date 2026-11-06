(* Record the executable's declared dependency plan without executing sources,
   then record its fixed 279-theory load plan. This derives expected import
   order independently of TheoryReader's ledger. *)
structure planSelftest = struct
fun env name = case OS.Process.getEnv name of
    SOME s => s | NONE => raise Fail ("missing " ^ name)
fun lines path = let
  val f = TextIO.openIn path
  fun loop acc = case TextIO.inputLine f of NONE => rev acc
    | SOME s => if size s > 0 andalso String.sub (s,size s-1)= #"\n"
      then loop (String.substring (s,0,size s-1)::acc)
      else raise Fail "input lacks newline"
  val result = loop []
  val _ = TextIO.closeIn f
in result end
fun record path = if String.isSuffix "Theory.sml" path then let
  val name = OS.Path.file path
  val n = size name - size "Theory.sml"
in print ("PLAN\t" ^ String.substring (name,0,n) ^ "\n") end else ()
val _ = Meta.loadPlan record "startupSelftest"
val _ = loadPath := lines (env "HHDELTA_PATHS") @ !loadPath
val theories = lines (env "HHDELTA_THEORIES")
val _ = if length theories=279 then () else raise Fail "theory count"
val _ = List.app (fn name => Meta.loadPlan record (name ^ "Theory")) theories
end
