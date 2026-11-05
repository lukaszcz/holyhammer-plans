open HolKernel
fun env name = valOf (OS.Process.getEnv name)
fun lines path = let
  val input = TextIO.openIn path
  fun loop acc = case TextIO.inputLine input of NONE => List.rev acc
    | SOME s => loop (String.tokens (fn c => c = #"\n" orelse c = #"\r") s @ acc)
  val result = loop []
  val _ = TextIO.closeIn input
  in result end
fun preload name = Meta.loadPlan Meta.qquse
  (OS.Path.concat (env "HHNB_MODULE_ROOT", name))
val _ = List.app preload ["mlFeature", "mlThmData", "mlNearestNeighbor"]
val _ = load "numLib"
val _ = loadPath := lines (env "TASK07_PATHS") @ !loadPath
val theories = lines (env "TASK07_THEORIES")
val _ = if length theories = 279 then () else raise Fail "theory list"
val _ = List.app (fn thy => load (thy ^ "Theory")) theories
val _ = new_theory "Task12CostFixture"
fun timed label count f = let
  val timer = Timer.startRealTimer ()
  fun loop 0 = () | loop n = (f (); loop (n - 1))
  val _ = loop count
  val elapsed = Time.toReal (Timer.checkRealTimer timer)
  val _ = print ("TASK12_COST\t" ^ label ^ "\t" ^ Int.toString count ^
                 "\t" ^ Real.toString elapsed ^ "\n")
  val _ = TextIO.flushOut TextIO.stdOut
  in () end
val holder : hhNBData.library option ref = ref NONE
val _ = timed "compact-library-setup" 1
  (fn () => holder := SOME (holyHammer.nb_library ()))
val library = valOf (!holder)
val context = hhNBData.context library
val empty = hhLearnDelta.empty context
val truth = boolTheory.TRUTH
fun make_obs theorem = case hhLearnDelta.human context
  {subject = hhLearnDelta.Anonymous, theorem = theorem,
   features = mlFeature.sfea_of_goal true (dest_thm theorem),
   dependencies = SOME ["boolTheory.TRUTH", "arithmeticTheory.ADD1"],
   original_count = 2, definition = false, provenance = "cost fixture"} of
    hhLearnDelta.Verified obs => obs
  | _ => raise Fail "observation rejected"
fun populate 0 theorem state = (theorem, state)
  | populate n theorem state = let
      val next = Thm.CONJ truth theorem
      val obs = make_obs next
      val added = hhLearnDelta.add
        {epoch = hhLearnDelta.epoch state, observation = obs} state
      val _ = if #outcome added = hhLearnDelta.Accepted then ()
              else raise Fail "add failed"
    in populate (n - 1) next (#state added) end
val (theorem, state) = populate 32 arithmeticTheory.ADD1 empty
val next_obs = make_obs (Thm.CONJ truth theorem)
val _ = timed "add-one-to-32" 100 (fn () => ignore (hhLearnDelta.add
  {epoch = hhLearnDelta.epoch state, observation = next_obs} state))
val _ = timed "reset-32" 100 (fn () => ignore (hhLearnDelta.reset state))
val model_ref : hhNB.model option ref = ref NONE
val _ = timed "attach-32" 10
  (fn () => model_ref := SOME (hhNBData.attach library state))
val model = valOf (!model_ref)
val query = map (fn f => (f, 1.0))
  (mlFeature.fea_of_goal true (dest_thm theorem))
val pool = hhNB.names (hhNBData.baseline library)
val _ = timed "numeric-nb-rank-128" 20
  (fn () => ignore (hhNB.rank model {pool = pool, goal_features = query, n = 128}))
val _ = timed "public-mash-setup" 1
  (fn () => holyHammer.mash_initialize (fn ctx => hhLearnDelta.empty ctx))
val _ = timed "public-mash-rank-128" 20
  (fn () => ignore (holyHammer.mash 128 (dest_thm theorem)))
val _ = if #active (hhLearnDelta.usage state) = 32 then ()
        else raise Fail "active state count"
val _ = print ("TASK12_COST\tpool-count\t" ^ Int.toString (length pool) ^ "\n")
