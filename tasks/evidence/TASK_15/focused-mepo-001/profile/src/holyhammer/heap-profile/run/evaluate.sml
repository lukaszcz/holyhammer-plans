val expected_count = valOf (Int.fromString (env "HHNB_STATE"))
open HolKernel aiLib
val _ = if hhNBData.capture_count () = 0 then ()
  else raise Fail "NB library unexpectedly captured"
fun goal row = case String.fields (fn c => c = #"\t") row of
    [id, thy, name, _] => (id, dest_thm (DB.fetch thy name))
  | _ => raise Fail "bad goal"
val original_goals = map goal (lines (env "TASK07_GOALS"))
val rotation = valOf (Int.fromString (env "HHNB_ROTATION"))
val goals = List.drop (original_goals, rotation) @
            List.take (original_goals, rotation)
val _ = if length goals = 8 then () else raise Fail "bad goal count"
fun selected goal =
  let
    val selection = holyHammer.select_mepo goal [("mepo", 128)]
    val names = case holyHammer.selection_rankings selection of
        [("mepo", 128, names)] => names
      | _ => raise Fail "invalid public MePo selection"
    val _ = holyHammer.selection_check selection
    val _ = holyHammer.selection_resolve selection names
  in names end
fun measured f = let val timer = Timer.startRealTimer () val value = f ()
  in (value, Time.toReal (Timer.checkRealTimer timer)) end
fun run phase (id, goal) =
  let val (names, seconds) = measured (fn () => selected goal)
  in print ("TASK12_RESULT\t" ^ phase ^ "\t" ^ id ^ "\t" ^
            Real.toString seconds ^ "\t" ^ String.concatWith "," names ^ "\n");
     TextIO.flushOut TextIO.stdOut end
val _ = run "first" (hd goals)
val _ = List.app (fn _ => List.app (run "warm") goals)
  (List.tabulate (20, fn i => i))
val _ = List.app (fn path => List.app (fn line =>
  if List.exists (fn prefix => String.isPrefix prefix line)
    ["VmHWM:", "VmRSS:", "rchar:", "wchar:", "read_bytes:",
     "write_bytes:"]
  then print ("TASK12_RESOURCE\t" ^ line ^ "\n") else ()) (lines path))
  ["/proc/self/status", "/proc/self/io"]
val _ = if hhNBData.capture_count () = 0 then ()
        else raise Fail "ordinary MePo initialized learning"
val _ = print "TASK15_MEPO_ISOLATION_OK\n"
