(* Test-only exact metrics. task07_score is derived from the pinned original
   scorer body, with only its name and timing refs changed. These sidecars
   replay that score on retained inputs; actual rank outputs remain separate. *)
fun task07_real x = let
  val _ = if Real.isFinite x then () else raise Fail "nonfinite metric"
  val encoded = Real.fmt (StringCvt.GEN (SOME 17)) x
  val decoded = case Real.fromString encoded of SOME r => r
    | NONE => raise Fail "real roundtrip parse failed"
  val _ = if Real.== (x, decoded) andalso Real.signBit x = Real.signBit decoded
          then () else raise Fail "real roundtrip changed value"
  in encoded end
val _ = List.app (fn value => ignore (task07_real value))
  [0.0, ~0.0, 1.0, ~1.0, 0.1, ~0.1]
fun task07_metrics path (weights, rows) = let
  val _ = if OS.FileSys.access (path, []) then
    raise Fail "metric output exists" else ()
  val out = TextIO.openOut path
  fun put fields = TextIO.output (out, Reference.object fields ^ "\n")
  fun weight (feature, value) = put [("kind", Reference.quote "weight"),
    ("feature", Reference.integer feature), ("real", Reference.quote (task07_real value)),
    ("negative", Bool.toString (Real.signBit value))]
  fun scores (id, goal) = let
    val query = mlFeature.fea_of_goal true goal
    fun one ((name, features), index) =
      (put [("kind", Reference.quote "score"), ("goal", Reference.quote id),
        ("index", Reference.integer index), ("name", Reference.quote name),
        ("real", Reference.quote (task07_real (task07_score weights query features)))];
       index + 1)
    in ignore (foldl one 0 rows) end
  in
    ((List.app weight (Redblackmap.listItems weights);
      List.app scores goals; TextIO.closeOut out)
     handle error => ((TextIO.closeOut out handle _ => ()); raise error))
  end
val _ = task07_metrics (env "TASK07_REFERENCE_METRICS") reference
val _ = task07_metrics (env "TASK07_DIRECT_METRICS") direct
val _ = print "TASK07 exact metric sidecars exported\n"
