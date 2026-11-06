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
val module_root = env "HHNB_MODULE_ROOT"
fun preload name =
  if List.exists (fn loaded => loaded = name) (Meta.loaded ()) then
    raise Fail ("module already loaded: " ^ name)
  else Meta.loadPlan Meta.qquse (OS.Path.concat (module_root, name))
val _ = List.app preload ["mlFeature", "mlThmData", "mlNearestNeighbor"]
val _ = load "numLib"
val _ = loadPath := lines (env "TASK07_PATHS") @ !loadPath
val theories = lines (env "TASK07_THEORIES")
val _ = if length theories = 279 then () else raise Fail "bad theory list"
val _ = List.app (fn thy => load (thy ^ "Theory")) theories
val _ = new_theory "Task07Profile"
val _ = load (env "HOLDIR" ^ "/src/holyhammer/hhLearnDelta")
val _ = PolyML.use "build-state.sml"
val forbidden = ["holyHammer", "hhNB", "hhNBData", "hhMash",
                 "hhDirectKnn", "hhMePo"]
val _ = if List.exists (fn x => List.exists (fn y => x = y) (Meta.loaded ()))
  forbidden then raise Fail "selector loaded before snapshot" else ()
val _ = Portable.save_heap (env "HHHEAP_OUT")
val _ = print "TASK12_HEAP_MAX_SAVED\n"
