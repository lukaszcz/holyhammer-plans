val expected_count = valOf (Int.fromString (env "HHNB_STATE"))
open HolKernel aiLib
val _ = if hhNBData.capture_count () = 0 then ()
  else raise Fail "NB library unexpectedly captured"
val _ = Task12HeapFixture.handoff (fn
  {context = saved_context, facts = saved_facts, state = saved_state} =>
  holyHammer.mash_initialize (fn current =>
  let
    val _ = List.app (fn (name, theorem) =>
      case mlThmData.thm_of_name name of
          SOME (_, restored) =>
            if PolyML.pointerEq (theorem, restored) andalso
               uptodate_thm restored andalso
               hhLearnDelta.fact_identity current name =
                 hhLearnDelta.fact_identity saved_context name
            then () else raise Fail ("restored binding differs: " ^ name)
        | NONE => raise Fail ("restored binding missing: " ^ name))
      saved_facts
    val transition = hhLearnDelta.recontext current saved_state
    val usage = hhLearnDelta.usage (#state transition)
    val _ = if #observations usage = expected_count andalso
      #documents usage = expected_count andalso #active usage = expected_count
      andalso null (hhLearnDelta.inactive_reasons (#state transition))
      then () else raise Fail "restored evidence incompatible"
  in #state transition end))
val _ = if Option.isSome (!(Task12HeapFixture.payload)) then
  raise Fail "fixture handoff retained its old payload" else ()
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
    val selection = holyHammer.select_mash goal [("mash", 128)]
    val names = case holyHammer.selection_rankings selection of
        [("mash", 128, names)] => names
      | _ => raise Fail "invalid public MaSh selection"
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
val _ = print "TASK12_RESTORED_STATE_OK\n"
val sharing_requests = [("mepo", 128), ("mash", 128), ("mesh", 128),
                        ("knn", 128), ("mesh", 128)]
val shared_result = holyHammer.select_current_with_work (snd (hd goals)) sharing_requests
val _ = if #work shared_result =
    {features = 1, knn = 1, mepo = 1, mash = 1, mesh = 1} then ()
  else raise Fail "real request did not share completed legs"
val _ = List.app (fn (method, n, values) =>
  let val singleton = holyHammer.selection_rankings
      (holyHammer.select_current (snd (hd goals)) [(method, n)])
  in if singleton = [(method, n, values)] then ()
     else raise Fail ("batch/singleton mismatch for " ^ method) end)
  (#rankings shared_result)
val _ = print "TASK13_SHARING_OK\n"
val sharing_rows = #rankings shared_result
val left = #3 (List.nth (sharing_rows, 0))
val right = #3 (List.nth (sharing_rows, 1))
val direct = #3 (List.nth (sharing_rows, 2))
fun conclusion name = Option.map (concl o #2) (mlThmData.thm_of_name name)
(* Reconstruct the full model from the actual public pool, after timing.
   Definitions affect training metadata, not the ordered candidate names. *)
val full_selection = holyHammer.select_current (snd (hd goals))
  [("mesh", 128), ("none", ~1)]
val full_names = case holyHammer.selection_rankings full_selection of
    [_, ("none", ~1, names)] => names
  | _ => raise Fail "missing full public pool"
val full_facts = holyHammer.selection_resolve full_selection full_names
val (full_context, _) = hhNBData.reserve_context
  {compatibility = "holyHammer.nb/session-v1",
   schema = "mlFeature.sfea_of_goal/true", facts = full_facts}
val (full_library, full_rows) = hhNBData.make_full
  {context = full_context, facts = full_facts, definitions = []}
val _ = holyHammer.selection_check full_selection
val _ = if map #1 full_rows = full_names andalso
           hhNB.names (hhNBData.baseline full_library) = full_names then ()
        else raise Fail "full public pool has unknown candidates"
val oracle = hhMesh.mesh (hhMesh.conclusion_equivalence conclusion)
  {max_facts = 128, mepo = left, mash = right, unknown = []}
val _ = if direct = oracle then ()
  else raise Fail "public MeSh differs from independent completed-leg blend"
val _ = print "TASK13_ORACLE_OK\n"
