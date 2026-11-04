open HolKernel boolLib aiLib testutils
val task07_seen = ref (map Qualification.canonicalLogical
  (rev (!QualificationBootstrap.used)))
val task07_provider_output = TextIO.openOut "/dev/null"
fun task07_available name directory =
  let val path = OS.Path.concat (directory, name ^ ".uo")
  in if HOLFileSys.access (path, []) then
       SOME (Qualification.canonicalLogical path) else NONE end
  handle OS.SysErr _ => NONE
fun task07_load_provider (thy, expected, source, _) =
  let
    val name = thy ^ "Theory"
    val already = List.exists (fn item => item = name) (Meta.loaded ())
    val initial = List.exists (fn item => item = name) task07_initial
    fun choices () = mk_fast_set String.compare
      (List.mapPartial (task07_available name) ("." :: !(Meta.loadPath)))
    fun matches NONE = false
      | matches (SOME actual) = Qualification.canonicalLogical actual =
          Qualification.physical expected
    val _ = if choices () = [Qualification.physical expected] andalso
                   matches (Meta.findMod name) andalso not initial then ()
            else raise Fail ("provider resolution mismatch: " ^ thy)
    val observed = TrackedLoad.load name
    val _ = if #alreadyLoaded observed = already andalso
                   choices () = [Qualification.physical expected] andalso
                   matches (#selectedUo observed) andalso
                   matches (#selectedAfter observed) then ()
            else raise Fail ("provider changed during load: " ^ thy)
    val used = map Qualification.canonicalLogical (#usedSources observed)
    val _ = task07_seen := !task07_seen @ used
    val _ = if not initial andalso (already orelse Qualification.sourceAllowed
      (initial, !task07_seen, Qualification.physical source)) then ()
      else raise Fail ("provider source not observed: " ^ thy)
    val _ = TextIO.output (task07_provider_output,
      Reference.object [("theory", Reference.quote thy),
        ("descriptor", Reference.quote (Qualification.physical expected)),
        ("source", Reference.quote (Qualification.physical source)),
        ("already", Bool.toString already),
        ("used", Reference.array Reference.quote used)] ^ "\n")
  in () end
val _ = if not (List.exists (fn x => x = "boolTheory") task07_initial) andalso
  List.exists (fn x => x = "boolTheory") (Meta.loaded ()) then ()
  else raise Fail "bool preload boundary differs"
val _ = task07_load_provider ("bool", "/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task05-integration-002/src/bool/.hol/objs/boolTheory.uo", "/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task05-integration-002/src/bool/.hol/objs/boolTheory.sml", "fresh")
val _ = TextIO.closeOut task07_provider_output
val _ = print "TASK07 bool preload provider preflight OK\n"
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
val _ = print "TASK07 private reference loader typecheck OK\n"
