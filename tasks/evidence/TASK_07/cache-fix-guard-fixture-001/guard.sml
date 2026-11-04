fun task07_check task07_loaded = let
val _ = if List.all (fn name => List.exists (fn x => x = name) task07_loaded)
  ["mlFeature", "mlThmData", "mlNearestNeighbor", "Reference",
   "TrackedLoad", "TieWitness", "Qualification", "testutils", "numLib"]
  then () else raise Fail "protected module missing before dynamic loads"
in () end
val task07_all = ["mlFeature", "mlThmData", "mlNearestNeighbor", "Reference", "TrackedLoad", "TieWitness", "Qualification", "testutils", "numLib"]
val _ = task07_check task07_all
val _ = List.app (fn missing =>
  let val kept = List.filter (fn name => name <> missing) task07_all
      val rejected = (task07_check kept; false) handle Fail _ => true
  in if rejected then () else raise Fail ("guard accepted missing " ^ missing) end)
  task07_all
val _ = let
  val path = case OS.Process.getEnv "TASK07_DIAG_BOOTSTRAP" of
      SOME x => x | NONE => raise Fail "missing diagnostic output"
  val _ = if OS.FileSys.access (path, []) then raise Fail "output exists" else ()
  val out = TextIO.openOut path
  val sources = rev (!QualificationBootstrap.used)
  val row = Reference.object [
    ("initial_loaded", Reference.array Reference.quote
       QualificationBootstrap.preQualificationLoaded),
    ("sources", Reference.array Reference.quote sources),
    ("canonical_sources", Reference.array Reference.quote
       (map Qualification.canonicalLogical sources))]
  in TextIO.output (out, row ^ "\n"); TextIO.closeOut out end
val _ = print "TASK07 protected-module guard cases OK\n"
val _ = print "TASK07 private reference loader typecheck OK\n"
