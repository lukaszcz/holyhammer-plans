(* Actual singleton public-file-restore qualification. This is NOT an oracle
   and has no timer. Run sixteen fresh processes, one state/method per process.
   HHSEM_INPUTS/OUTPUT, HHREF_PATHS, HHREF_STATE, HHREF_METHOD are required.
   The guarded candidate code-only image must already be qualified separately.
   Exact expected states/ranks come from semantics.py + qualification.sml. *)
val _ = load "holyHammer";
val _ = use "qualification-common.sml";
val _ = use "oracle/ProductDump.sml";
structure QualificationCandidate =
struct
open HolKernel boolLib aiLib Qualification
structure H = holyHammer
structure D = hhLearnDelta
fun run () = let
  val input = env "HHSEM_INPUTS"
  val output = env "HHSEM_OUTPUT"
  val state = env "HHREF_STATE"
  val method = env "HHREF_METHOD"
  val n = case state of "E" => 0 | "R" => 1024 | "G" => 4096
    | "M" => 8192 | _ => raise Fail "state"
  val _ = need "method" (mem method ["knn","mepo","nb","mesh"])
  val learned = method="nb" orelse method="mesh"
  val _ = need "no prior learned capture" (hhNBData.capture_count ()=0)
  val _ = loadPath := lines (env "HHREF_PATHS") @ !loadPath
  val theories = lines (input ^ "/theories.txt")
  val _ = need "full279" (length theories=279)
  val _ = app (fn thy => load (thy ^ "Theory")) theories
  val _ = new_theory "ReferenceContext"
  val goals = map (fn row => case fields row of [id,thy,name,"128"] =>
      (id,dest_thm (DB.fetch thy name),128)
    | _ => raise Fail "goal") (lines (input ^ "/goals.tsv"))
  val _ = need "full8" (length goals=8)
  val out = TextIO.openOut (output ^ "/" ^ state ^ "-" ^ method ^ ".jsonl")
  fun put fields = TextIO.output (out,object fields ^ "\n")
  val result = H.hh_learning_load [(method,128)]
    (input ^ "/" ^ state ^ ".delta")
  fun cause c = case c of hhDeltaStore.Io s => "Io: " ^ s
    | hhDeltaStore.Format s => "Format: " ^ s
    | hhDeltaStore.Unsupported s => "Unsupported: " ^ s
    | hhDeltaStore.IncompatibleActivation s => "Incompatible: " ^ s
    | hhDeltaStore.Limit s => "Limit: " ^ s
    | hhDeltaStore.Interrupted => "Interrupted"
  val diagnostic = case result of
      H.LearningLoaded {active,inactive_reasons} => object
        [("result",quote "loaded"),("active",Int.toString active),
         ("inactive_reasons",array (fn (a,b) => array quote [a,b])
           inactive_reasons)]
    | H.LearningSkipped => object [("result",quote "skipped")]
    | H.LearningMissing => object [("result",quote "missing")]
    | H.LearningLoadError {stage,cause=c,...} => object
        [("result",quote "error"),("stage",quote stage),
         ("cause",quote (cause c))]
  val diag = TextIO.openOut
    (output ^ "/" ^ state ^ "-" ^ method ^ "-restore.json")
  val _ = TextIO.output (diag,diagnostic ^ "\n")
  val _ = TextIO.closeOut diag
  (* Post-load diagnostic only: reproduce the public capture's actual inputs.
     This cannot grant authority or alter the checkpoint/public result. *)
  val view = hhThmData.current_view ()
  fun qualify thy = map (fn (name,th) => (thy ^ "Theory." ^ name,th))
  val certificate_facts = List.concat (map (fn thy =>
      qualify thy (DB.thms thy)) (ancestry (#current view))) @
    qualify (#current view) (#locals view) @
    qualify mlThmData.namespace_tag (#namespace view)
  val cert = hhDeltaContext.capture {schema="mlFeature.sfea_of_goal/true",
    facts=filter (uptodate_thm o #2) certificate_facts}
  val d = hhDeltaContext.descriptor cert
  val descriptor = object [("schema",quote (#schema d)),
    ("current",quote (#current_theory d)),
    ("closure",array (fn (a,b) => array quote [a,b]) (#closure d)),
    ("namespace",array (fn (a,b,c) => array quote [a,b,c]) (#namespace d)),
    ("session",case #session d of NONE => "null" | SOME s => quote s),
    ("portable",Bool.toString (case hhDeltaContext.portability cert of
      hhDeltaContext.Portable => true | _ => false))]
  val diag = TextIO.openOut
    (output ^ "/" ^ state ^ "-" ^ method ^ "-descriptor.json")
  val _ = TextIO.output (diag,descriptor ^ "\n")
  val _ = TextIO.closeOut diag
  val _ = need ("actual public restore: " ^ diagnostic) (case result of
      H.LearningLoaded {active,inactive_reasons} => learned andalso
        active=n andalso null inactive_reasons
    | H.LearningSkipped => not learned | _ => false)
  val _ = put [("kind",quote "restore"),("state",quote state),
    ("method",quote method),("result",quote (if learned then "loaded"
      else "skipped")),("active",Int.toString (if learned then n else 0))]
  val _ = app (fn (id,goal,n) => let
    val actual = H.select_current [(method,n)] goal
    val ranking = case actual of [(m,r)] =>
        (need "returned requested method" (m=method); r)
      | _ => raise Fail "singleton public selection"
    in put [("kind",quote "public-ranking"),("goal",quote id),
      ("features",array Int.toString (mlFeature.fea_of_goal true goal)),
      ("ranking",array quote ranking)] end) goals
  val expected_rows = map (fn line => case fields line of [name,fs] =>
      (name,map integer (String.tokens (fn c => c = #",") fs))
    | _ => raise Fail "candidate TSV") (lines (input ^ "/candidates.tsv"))
  (* Diagnostic setup is outside public restore/ranks. Ordinary arms must
     remain capture-free; never call nb_library/info/state to inspect them. *)
  val actual_rows = if learned then hhNBData.rows (H.nb_library ())
    else #2 (mlThmData.create_thmdata ())
  val _ = need "exact product features/admission/order"
    (actual_rows=expected_rows)
  val _ = if state="E" andalso method="knn" then
      ProductDump.dump (output ^ "/corpus.jsonl") goals
        (mlFeature.learn_tfidf actual_rows,actual_rows)
    else ()
  fun int n = Int.toString n
  fun sparse xs = array (fn (f,c) => array int [f,c]) xs
  fun count (name,{total,frequencies}) = array I
    [quote name,object [("total",int total),("frequencies",sparse frequencies)]]
  fun observation {document,premises,effective,active} = object
    [("document",quote document),("premises",array quote premises),
     ("effective",array quote effective),("active",Bool.toString active)]
  val _ = if learned then let
    val info = H.hh_learning_info ()
    val _ = need "all active, unchanged state"
      (#observations info=n andalso #active info=n andalso
       null (#inactive_reasons info))
    val current = H.hh_learning_state ()
    val u = D.usage current
    val df = D.document_counts current
    val projection = object [
      ("usage",object [("observations",int (#observations u)),
        ("documents",int (#documents u)),("active",int (#active u)),
        ("incidences",int (#incidences u)),
        ("payload_bytes",int (#payload_bytes u))]),
      ("df",object [("total",int (#total df)),
        ("frequencies",sparse (#frequencies df))]),
      ("counts",array count (D.premise_counts current)),
      ("documents",array (fn {identity,features} => object
        [("identity",quote identity),("features",array int features)])
        (D.document_entries current)),
      ("observations",array observation (D.observation_entries current))]
    in put [("kind",quote "state"),("projection",projection)] end
    else (need "ordinary isolation" (hhNBData.capture_count ()=0);
      put [("kind",quote "isolation"),("captures","0")])
  val _ = put [("kind",quote "complete")]
  val _ = TextIO.closeOut out
  val _ = testutils.tprint
    "singleton public-file-restore semantic qualification"
  val _ = testutils.OK ()
  in () end
end
val _ = (QualificationCandidate.run (); OS.Process.exit OS.Process.success)
  handle e => (TextIO.output (TextIO.stdErr,General.exnMessage e ^ "\n");
               OS.Process.exit OS.Process.failure);
