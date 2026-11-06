(* Fixed TASK04 workload, run by the HOL selftest harness. *)
open HolKernel
fun env name = valOf (OS.Process.getEnv name)
fun lines path = let
  val input = TextIO.openIn path
  fun loop acc = case TextIO.inputLine input of NONE => List.rev acc
    | SOME s => loop (String.tokens (fn c => c = #"\n" orelse c = #"\r") s
                       @ acc)
  val result = loop []
  val _ = TextIO.closeIn input
  in result end
(* Load the designated natural or candidate modules before any provider can
   pull in a different implementation. Charge these loads at the cold gate. *)
val method = env "HHNB_METHOD"
val preload_clock = Timer.startRealTimer ()
val module_root = env "HHNB_MODULE_ROOT"
fun preload name =
  if List.exists (fn loaded => loaded = name) (Meta.loaded ()) then
    raise Fail ("reference module already loaded: " ^ name)
  else Meta.loadPlan Meta.qquse (OS.Path.concat (module_root, name))
val _ = List.app preload ["mlFeature", "mlThmData", "mlNearestNeighbor"]
val preload_time = Timer.checkRealTimer preload_clock
val _ = print ("TASK12_PRELOAD\t" ^ Real.toString (Time.toReal preload_time) ^ "\n")
val _ = TextIO.flushOut TextIO.stdOut
(* Match the existing fixed-profile bootstrap before loading theories. *)
val _ = load "numLib"
val _ = loadPath := lines (env "TASK07_PATHS") @ !loadPath
val theories = lines (env "TASK07_THEORIES")
val _ = if length theories = 279 then () else raise Fail "bad theory list"
val _ = List.app (fn thy => load (thy ^ "Theory")) theories
val _ = new_theory "Task07Profile"
fun goal row = case String.fields (fn c => c = #"\t") row of
    [id, thy, name, _] => (id, dest_thm (DB.fetch thy name))
  | _ => raise Fail "bad goal"
val original_goals = map goal (lines (env "TASK07_GOALS"))
val _ = if length original_goals = 8 then () else raise Fail "bad goal count"
val rotation = valOf (Int.fromString (env "HHNB_ROTATION"))
val goals = List.drop (original_goals, rotation) @
            List.take (original_goals, rotation)
val _ = print "TASK12_POSTTHEORY\n"
val _ = TextIO.flushOut TextIO.stdOut
val postload_clock = Timer.startRealTimer ()
val _ = if method = "natural" then ()
  else if method = "candidate" then load (env "HOLDIR" ^
    "/src/holyhammer/holyHammer")
  else raise Fail "bad method"
fun measured f = let val t = Timer.startRealTimer () val x = f ()
  in (x, Time.toReal (Timer.checkRealTimer t)) end
fun record phase id (names, seconds) =
  (print ("TASK12_RESULT\t" ^ phase ^ "\t" ^ id ^ "\t" ^
    Real.toString seconds ^ "\t" ^
    Time.toString (Time.+ (preload_time,
      Timer.checkRealTimer postload_clock)) ^ "\t" ^
    String.concatWith "," names ^ "\n"); TextIO.flushOut TextIO.stdOut)
val _ = PolyML.use (if method = "natural" then "natural.sml"
                    else "candidate.sml")
val _ = List.app (fn path => List.app (fn line =>
  if List.exists (fn prefix => String.isPrefix prefix line)
    ["VmHWM:", "VmRSS:", "rchar:", "wchar:", "read_bytes:",
     "write_bytes:"]
  then print ("TASK12_RESOURCE\t" ^ line ^ "\n") else ()) (lines path))
  ["/proc/self/status", "/proc/self/io"]
