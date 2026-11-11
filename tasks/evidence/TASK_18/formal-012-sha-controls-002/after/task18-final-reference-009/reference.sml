val _ = loadPath := "/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle/.agent-files/task18-coalesced-reader-runtime-004/boundary" :: !loadPath;
(* NEW refreshed-reference natural-kNN harness. UNQUALIFIED until selftests.
   Ordinary heap only. No product code image, TSV selection, learning or batch.
   Post-cold uses entry receipt plus the independent child monotonic duration
   after subtracting the same masked ordinary union as the candidate.
   Parent cold ends when the flushed complete public-first record is received.
   Use the SAME frozen heap limits, theories and ordinary closure as candidate.
   This is a preparation template, not authorization to launch native trials. *)
val _ = QUse.benchmark_begin ();
val _ = (TextIO.output (TextIO.stdOut,
  "HHREF {\"event\":\"reference-entered\"}\n");
  TextIO.flushOut TextIO.stdOut);
val task18ReferenceSetup = hhPostColdTimer.startRealTimer ();
val _ = (case OS.Process.getEnv "HHREF_MODULE_PATH" of
    SOME path => loadPath := path :: !loadPath
  | NONE => raise Fail "HHREF_MODULE_PATH required");
val _ = app load ["mlThmData", "mlNearestNeighbor", "hhPostColdReferenceOrdinary"];
(* Natural mlThmData/mlFeature dependencies supply boolTheory. *)
open boolTheory;

structure Reference =
struct
open HolKernel boolLib aiLib

fun lines path = let
  val s = TextIO.openIn path
  fun loop acc = case TextIO.inputLine s of
      NONE => rev acc
    | SOME row => loop ((if String.isSuffix "\n" row
        then String.substring (row, 0, size row - 1) else row) :: acc)
  in loop [] before TextIO.closeIn s end

fun quote s = "\"" ^ String.translate (fn c => case c of
    #"\"" => "\\\"" | #"\\" => "\\\\" | #"\n" => "\\n"
  | #"\r" => "\\r" | #"\t" => "\\t"
  | _ => if Char.ord c < 32 then raise Fail "control character"
         else str c) s ^ "\""
fun array f xs = "[" ^ String.concatWith "," (map f xs) ^ "]"
fun integer n = if n < 0 then "-" ^ Int.toString (~n) else Int.toString n
fun realnum r = String.translate (fn #"~" => "-" | c => str c)
  (Real.toString r)
fun object fields = "{" ^ String.concatWith ","
  (map (fn (k,v) => quote k ^ ":" ^ v) fields) ^ "}"
fun emit fields = (print ("REFRESH " ^ object fields ^ "\n");
                   TextIO.flushOut TextIO.stdOut)
fun elapsed t = Time.toReal (Timer.checkRealTimer t)
fun timed f x = let val t = Timer.startRealTimer () val r = f x
               in (r, elapsed t) end
fun int s = case Int.fromString s of SOME n => n
  | NONE => raise Fail ("invalid integer: " ^ s)
fun fields s = String.fields (fn c => c = #"\t") s
fun dump path goals (weights,rows) = let
  val out = TextIO.openOut path
  fun put fields = TextIO.output (out,object fields ^ "\n")
  val _ = put [("kind",quote "context"),
    ("kernel",quote Thm.kernelid),
    ("current",quote (current_theory ())),
    ("ancestry",array quote (ancestry (current_theory ()))),
    ("namespace_tag",quote mlThmData.namespace_tag),
    ("feature_schema",quote "develop-sfea-true-hash-v1"),
    ("feature_mode", "true"),("feature_term_cutoff",integer 2000),
    ("dependency_policy",quote
      "one-level ordinary HOL deps; same-order unique; final limit"),
    ("tie_policy",quote "develop score-only heap; input-order-sensitive"),
    (* aiLib hides this constant in its signature; report the pinned
       source rule, not a new hashing implementation. *)
    ("hash_modulus",integer (case Int.maxInt of
        NONE => 792606555396977
      | SOME n => if n > 2147483647 then 792606555396977 else 1002487)),
    ("candidates",integer (length rows)),
    ("weights",array (fn (f,w) => array I [integer f,realnum w])
                    (Redblackmap.listItems weights))]
  val _ = app (fn (name,fea) => put [("kind",quote "candidate"),
    ("name",quote name),("features",array integer fea),
    ("dependencies_intact",Bool.toString
      (if String.isPrefix (mlThmData.namespace_tag ^ "Theory.") name
       then false
       else #1 (mlThmData.intactdep_of_thm
         (#2 (valOf (mlThmData.thm_of_name name)))))),
    ("dependencies",array quote (mlThmData.validdep_of_thmid name))]) rows
  (* Raw traversal retains aliases and duplicates discarded by develop's
     dest_thm-based admission. Audit only AFTER all timed calls. *)
  val raw = List.concat (map (fn thy => map (fn (n,t) =>
    (thy ^ "Theory." ^ n,t)) (DB.thms thy))
    (ancestry (current_theory ()) @ [current_theory ()])) @
    map (fn (n,t) => (mlThmData.namespace_tag ^ "Theory." ^ n,t))
      (mlThmData.unsafe_namespace_thms ())
  val seen = ref (dempty goal_compare)
  val next = ref 0
  fun rawrow (name,th) = let
    val g = dest_thm th
    val group = dfind g (!seen) handle NotFound =>
      (next := !next + 1; seen := dadd g (!next) (!seen); !next)
    in put [("kind",quote "raw"),("name",quote name),
      ("goal_group",integer group),("uptodate",Bool.toString
        (uptodate_thm th)),
      ("string_features",array quote (mlFeature.sfea_of_goal true g))] end
  val _ = app rawrow raw
  val _ = app (fn (id,g,n) => let
    val fea = mlFeature.fea_of_goal true g
    in put [("kind",quote "ranking"),("goal",quote id),
      ("string_features",array quote (mlFeature.sfea_of_goal true g)),
      ("neighbors",array quote
        (mlNearestNeighbor.thmknn (weights,rows) n fea)),
      ("expanded",array quote
        (mlNearestNeighbor.thmknn_wdep (weights,rows) n fea))] end) goals
  in TextIO.closeOut out end

end






structure Task18RefreshReference =
struct
open HolKernel
open Reference
fun elapsed timer = Time.toReal (hhPostColdTimer.checkRealTimer timer)
fun timed f x = let val timer = hhPostColdTimer.startRealTimer ()
  val result = f x
  in (result,elapsed timer) end
fun require name = case OS.Process.getEnv name of
    SOME s => if s <> "" then s else raise Fail (name ^ " is empty")
  | NONE => raise Fail (name ^ " required")
fun ensure message b = if b then () else raise Fail message
val epoch = require "HHREF_EPOCH"
val row = require "HHREF_ROW"
val rotation = int (require "HHREF_ROTATION")
val _ = ensure "rotation must be 0/1/2" (rotation >= 0 andalso rotation < 3)
val _ = loadPath := lines (require "HHREF_PATHS") @ !loadPath
val theories = lines (require "HHREF_THEORIES")
val goalrows = map (fn line => case fields line of
    [id,thy,name,"128"] => (id,thy,name)
  | _ => raise Fail "goal row must have four fields and n=128")
  (lines (require "HHREF_GOALS"))
val _ = ensure "279 theories/eight goals"
  (length theories=279 andalso length goalrows=8)
val setup_seconds = elapsed task18ReferenceSetup
val import_clock = hhPostColdTimer.startRealTimer ()
val _ = hhPostColdReferenceOrdinary.configure theories
val _ = hhPostColdReferenceOrdinary.prepare ()
val _ = app (fn thy => hhPostColdReferenceOrdinary.load (thy ^ "Theory")) theories
val _ = hhPostColdReferenceOrdinary.finish ()
val imports_seconds = elapsed import_clock
val post_clock = hhPostColdTimer.startRealTimer ()
val _ = Theory.new_theory "ReferenceContext"
val goals = map (fn (id,thy,name) =>
  (id,dest_thm (DB.fetch thy name),128)) goalrows
val ordered = List.drop (goals,rotation) @ List.take (goals,rotation)
val lastdata = ref mlThmData.empty_thmdata
(* Exact natural public work. Normal ancestor/goal-feature caches are native
   policy, not a ranking cache. No instrumentation of internal score phases. *)
fun select (_,goal,n) = let
  val data = mlThmData.create_thmdata ()
  val features = mlFeature.fea_of_goal true goal
  val result = mlNearestNeighbor.thmknn_wdep data n features
  val _ = lastdata := data
  in result end
fun common event = [("event",quote event),("epoch",quote epoch),
  ("row",quote row),("method",quote "knn"),("state",quote "E"),
  ("rotation",integer rotation),("n","128")]
val (first,rank_seconds) = timed select (hd ordered)
val post_seconds = elapsed post_clock
val _ = emit (common "public-first" @ [
  ("goal",quote (#1 (hd ordered))),("load_result",quote "none"),
  ("setup_seconds",realnum setup_seconds),
  ("imports_seconds",realnum imports_seconds),
  ("bootstrap_seconds","0"),("hook_seconds","0"),("hook_calls","0"),
  ("post_seconds",realnum post_seconds),("rank_seconds",realnum rank_seconds),
  ("driver_charged_seconds",realnum (setup_seconds + post_seconds)),
  ("ranking",array quote first)])
(* Sample only after the complete first ranking has been flushed. *)
val cold_snapshot = QUse.benchmark_snapshot ()
val _ = ensure "nonquiescent/broken cold accounting" (#valid cold_snapshot)
val ordinary_ledger = hhPostColdReferenceOrdinary.ledger ()
val clock_fields = [
  ("ordinary_ledger","{" ^
    quote "preparation" ^ ":" ^ quote (#preparation ordinary_ledger) ^ "," ^
    quote "preparation_scopes" ^ ":" ^
      Int.toString (#preparation_scopes ordinary_ledger) ^ "," ^
    quote "theory_scopes" ^ ":" ^ Int.toString (#theory_scopes ordinary_ledger) ^ "}"),
  ("domain",quote "linux-clock-monotonic-polyml-foreign-v1"),
  ("elapsed_seconds",realnum (Time.toReal (#elapsed cold_snapshot))),
  ("excluded_seconds",realnum (Time.toReal (#excluded cold_snapshot))),
  ("ordinary_seconds",realnum (Time.toReal (#ordinary cold_snapshot))),
  ("ordinary_begins",Int.toString (#begins cold_snapshot)),
  ("ordinary_ends",Int.toString (#ends cold_snapshot)),
  ("charge_begins",Int.toString (#charge_begins cold_snapshot)),
  ("charge_ends",Int.toString (#charge_ends cold_snapshot)),
  ("active",Int.toString (#active cold_snapshot)),
  ("threads_total",Int.toString (#threads cold_snapshot)),
  ("signal_wait_threads",Int.toString (#signals cold_snapshot)),
  ("main_thread",Bool.toString (#main cold_snapshot)),
  ("pools_empty",Bool.toString (#pools cold_snapshot)),
  ("valid",Bool.toString (#valid cold_snapshot))]
val _ = emit (common "cold-clock" @ [("clock","{" ^
  String.concatWith "," (map (fn (key,value) =>
    quote key ^ ":" ^ value) clock_fields) ^ "}")])

fun warm round goal = let
  val (ranking,seconds) = timed select goal
  in emit (common "warm" @ [("round",integer round),
    ("goal",quote (#1 goal)),("seconds",realnum seconds),
    ("ranking",array quote ranking)]) end
val _ = app (fn round => app (warm round) ordered)
  (List.tabulate (20,fn i => i))
(* Audit only after every timed public call. This calls pinned implementations
   to EXPORT facts; independent checks must not mistake replay for an oracle. *)
val _ = dump (require "HHREF_AUDIT") goals (!lastdata)
(* Untimed qualification derives the actual current population. Timed rows
   require the independently qualified exact count. *)
val _ = ensure "natural full population"
  (case require "HHREF_ADMITTED" of
      "auto" => length (#2 (!lastdata)) > 0
    | expected => length (#2 (!lastdata)) = int expected)
val _ = emit (common "complete" @ [("warm_calls","160"),
  ("cold_calls","1"),("nb_captures","0")])
end
val _ = OS.Process.exit OS.Process.success;
