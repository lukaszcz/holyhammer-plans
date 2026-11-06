(* Acquisition is done once inside the first measured public boundary. *)
open boolLib aiLib
structure D = hhLearnDelta
val initialized = ref false
fun initialize () = if !initialized then () else
  let
    val count = valOf (Int.fromString (env "HHNB_STATE"))
    val _ = if count = 0 then () else
      holyHammer.nb_initialize (fn context =>
      let
        val state = ref (D.empty context)
        val input = TextIO.openIn (env "HHNB_INPUT")
        fun fetch name = #2 (valOf (mlThmData.thm_of_name name))
        fun next 0 = ()
          | next left =
            let
              val row = valOf (TextIO.inputLine input)
              val fields = String.fields (fn c => c = #"\t")
                (String.substring (row, 0, size row - 1))
              val (names, expected) = case fields of
                  [names, ints] =>
                    (String.tokens (fn c => c = #",") names,
                     map (valOf o Int.fromString)
                       (String.tokens (fn c => c = #",") ints))
                | _ => raise Fail "invalid fixed observation"
              val proof = LIST_CONJ (map fetch names)
              val features = mlFeature.sfea_of_goal true (dest_thm proof)
              val actual = mk_fast_set Int.compare (map hash_string features)
              val _ = if actual = expected then ()
                else raise Fail "fixed observation feature mismatch"
              val obs = case D.human context
                  {subject = D.Anonymous, theorem = proof, features = features,
                   dependencies = SOME names, original_count = length names,
                   definition = false, provenance = "fixed LIST_CONJ"} of
                    D.Verified obs => obs
                  | D.Unverified _ => raise Fail "fixed observation rejected"
              val change = D.add {epoch = D.epoch (!state),
                                  observation = obs} (!state)
              val _ = if #outcome change = D.Accepted then ()
                else raise Fail "fixed observation not accepted"
              val _ = state := #state change
            in next (left - 1) end
        val _ = next count
        val _ = TextIO.closeIn input
      in !state end)
    val _ = initialized := true
  in () end
fun selected goal =
  let
    val selection = holyHammer.select_mash goal [("mash", 128)]
    val names = case holyHammer.selection_rankings selection of
        [("mash", 128, names)] => names
      | _ => raise Fail "invalid public MaSh selection"
    val _ = holyHammer.selection_check selection
    val _ = holyHammer.selection_resolve selection names
  in names end
fun run phase (id, goal) = record phase id (measured (fn () =>
  (initialize (); selected goal)))
val _ = run "first" (hd goals)
val _ = List.app (fn _ => List.app (run "warm") goals)
  (List.tabulate (20, fn i => i))
(* Untimed integration comparison after the full observed workload. *)
val library = holyHammer.nb_library ()
val model = holyHammer.nb_model ()
val (data, _, _) = hhDirectKnn.capture ()
val dependency_cache = ref (dempty String.compare)
fun dependencies name = case Redblackmap.peek (!dependency_cache, name) of
    SOME value => value
  | NONE =>
      let val value = Option.map (fn _ => mlThmData.validdep_of_thmid name)
            (mlThmData.thm_of_name name)
          val _ = dependency_cache := dadd name value (!dependency_cache)
      in value end
val context = hhMash.make
  {data = data, facts = hhNBData.facts library,
   statures = hhStature.create_statures (),
   known = hhNB.names (hhNBData.baseline library),
   dependencies = dependencies}
val _ = List.app (fn (_, goal) =>
  if selected goal = hhMash.rank context model {goal = goal, n = 128} andalso
     holyHammer.mash 128 goal = selected goal
  then () else raise Fail "public MaSh differs from composite model") goals
val _ = print "TASK12_PUBLIC_PARITY OK\n"
