(* Selection-only develop adapter. Never load holyHammer or a learner. *)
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
fun emit fields = (print ("HHREF " ^ object fields ^ "\n");
                   TextIO.flushOut TextIO.stdOut)
fun elapsed t = Time.toReal (Timer.checkRealTimer t)
fun timed f x = let val t = Timer.startRealTimer () val r = f x
               in (r, elapsed t) end
fun int s = case Int.fromString s of SOME n => n
  | NONE => raise Fail ("invalid integer: " ^ s)
fun fields s = String.fields (fn c => c = #"\t") s
fun optional_io f = f () handle Interrupt => raise Interrupt | _ => "null"
fun process_io () = optional_io (fn () => object (map (fn row =>
    case String.tokens Char.isSpace row of
      [key,value] => (String.substring (key,0,size key - 1),value)
    | _ => raise Fail "invalid proc io") (lines "/proc/self/io")))
fun candidates path = map (fn s => case fields s of
    [name,fs] => let
      val fea = map int (String.tokens (fn c => c = #",") fs)
      in if fea = mk_fast_set Int.compare fea
            andalso all (fn n => n >= 0) fea
         then (name,fea) else raise Fail "invalid sorted feature vector" end
  | _ => raise Fail "candidate row needs name<TAB>sorted integer features")
  (lines path)

(* Public selection boundary from hh_goal/main_hh, with ATP work omitted.
   Every warm call includes create_thmdata, not just the scoring kernel. *)
fun natural n g = let
  val (data,setup) = timed mlThmData.create_thmdata ()
  val (fea,features) = timed (mlFeature.fea_of_goal true) g
  val (result,ranking) = timed (mlNearestNeighbor.thmknn_wdep data n) fea
  in (result,data,fea,setup,features,ranking) end

(* Exact caller-supplied sequence; no canonicalisation or alias removal.
   TFIDF preparation is charged on each public call, just as in develop. *)
fun matched rows n g = let
  val (weights,setup) = timed mlFeature.learn_tfidf rows
  val data = (weights,rows)
  val (fea,features) = timed (mlFeature.fea_of_goal true) g
  val (result,ranking) = timed (mlNearestNeighbor.thmknn_wdep data n) fea
  in (result,data,fea,setup,features,ranking) end

fun fixture () = let
  val _ = new_theory "ReferenceFixture"
  val _ = new_constant ("fixture_p", bool)
  val p = prim_mk_const {Thy="ReferenceFixture", Name="fixture_p"}
  val _ = save_thm ("dep", REFL p)
  val _ = save_thm ("main", CONJ (DB.fetch "ReferenceFixture" "dep")
                                boolTheory.TRUTH)
  val _ = save_thm ("alias", DB.fetch "ReferenceFixture" "main")
  (* A unique namespace goal plus two aliases; evaluated by the real develop
     namespace inspector, not supplied to create_thmdata by this adapter. *)
  val _ = if smlExecute.quse_string
    ("val reference_namespace = ASSUME (mk_var (\"namespace_p\", bool));" ^
     "val reference_namespace_alias = reference_namespace;")
    then () else raise Fail "namespace fixture setup"
  in () end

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

fun run () = let
  fun env s = case OS.Process.getEnv s of SOME v => v
    | NONE => raise Fail ("missing " ^ s)
  val arm = env "HHREF_ARM"
  val _ = if arm = "natural-develop" orelse arm = "matched-candidate"
          then () else raise Fail "unknown reference arm"
  val entry = Timer.startRealTimer ()
  val _ = emit [("event",quote "entered"),("arm",quote arm)]
  val loadtimer = Timer.startRealTimer ()
  val _ = case OS.Process.getEnv "HHREF_PATHS" of NONE => ()
    | SOME p => loadPath := lines p @ !loadPath
  val theories = lines (env "HHREF_THEORIES")
  val _ = app (fn thy => load (thy ^ "Theory")) theories
  val _ = if env "HHREF_FIXTURE" = "true" then fixture ()
          else new_theory (env "HHREF_CURRENT")
  (* Input parsing/attachment is in loading AND process-to-result. *)
  val supplied = if arm = "matched-candidate"
    then candidates (env "HHREF_CANDIDATES") else []
  val goals = map (fn s => case fields s of
      [id,thy,name,n] => (id, dest_thm (DB.fetch thy name),int n)
    | _ => raise Fail "goal row needs id/theory/theorem/limit")
    (lines (env "HHREF_GOALS"))
  val loadtime = elapsed loadtimer
  val postload = Timer.startRealTimer ()
  val call = if arm = "natural-develop" then natural else matched supplied
  val lastdata = ref mlThmData.empty_thmdata
  fun one phase (id,g,n) = let
    val (value,wall) = timed (call n) g
    val (result,data,fea,setup,features,ranking) = value
    val post = elapsed postload
    val entrytime = elapsed entry
    val _ = lastdata := data
    in emit [("event",quote "result"),("arm",quote arm),
      ("phase",quote phase),("goal",quote id),("limit",integer n),
      ("ranking",array quote result),("goal_features",array integer fea),
      ("public_seconds",realnum wall),("setup_seconds",realnum setup),
      ("feature_seconds",realnum features),
      ("score_dependency_seconds",realnum ranking),
      ("theory_load_attach_seconds",realnum loadtime),
      ("post_load_seconds",realnum post),
      ("entry_seconds",realnum entrytime),
      ("process_io_cumulative",process_io ())] end
  val _ = if null goals then raise Fail "empty goals" else ()
  val _ = one "first" (hd goals)
  val batchtimer = Timer.startRealTimer ()
  val _ = app (one "batch") goals
  val batchtime = elapsed batchtimer
  val _ = app (fn i => app (one ("warm-" ^ Int.toString i)) goals)
              (List.tabulate (int (env "HHREF_WARM"),I))
  val _ = dump (env "HHREF_AUDIT") goals (!lastdata)
  val _ = emit [("event",quote "complete"),("arm",quote arm),
    ("batch_seconds",realnum batchtime)]
  in () end
end
