(* Independent semantic oracle, NEVER a timing driver. No hh* model/scorer.
   Run only through the separately qualified runtime wrapper and selftest.sml.
   HHSEM_INPUTS: fixed retained inputs; HHSEM_OUTPUT: NEW output directory;
   HHREF_PATHS: runtime wrapper's relocated full-theory load paths.
   All 8192 proofs are regenerated from the original eligibility algorithm.
   The slow NB below enumerates proof membership; no product counts/scores.
   OracleMePo/OracleMesh are retained legacy algorithms, narrowed here.
   PREPARATION ONLY until native selftest + Python check have both succeeded. *)
structure Qualification =
struct
open HolKernel boolLib aiLib
fun env s = case OS.Process.getEnv s of SOME v => v
  | NONE => raise Fail ("missing " ^ s)
fun need s b = if b then () else raise Fail s
fun lines path = let val input = TextIO.openIn path
  fun loop acc = case TextIO.inputLine input of NONE => rev acc
    | SOME s => loop ((if String.isSuffix "\n" s then
        String.substring (s,0,size s-1) else s)::acc)
  in loop [] before TextIO.closeIn input end
fun quote s = "\"" ^ String.translate (fn c => case c of
    #"\"" => "\\\"" | #"\\" => "\\\\" | #"\n" => "\\n"
  | #"\r" => "\\r" | #"\t" => "\\t"
  | _ => if Char.ord c < 32 then raise Fail "JSON control" else str c) s ^ "\""
fun array f xs = "[" ^ String.concatWith "," (map f xs) ^ "]"
fun object xs = "{" ^ String.concatWith ","
  (map (fn (k,v) => quote k ^ ":" ^ v) xs) ^ "}"
fun integer s = case Int.fromString s of SOME n => n
  | NONE => raise Fail "integer"
fun fields s = String.fields (fn c => c = #"\t") s
fun take n xs = if n <= 0 then [] else case xs of [] => []
  | x::rest => x::take (n-1) rest
fun pure tm = if is_const tm then let val {Thy,...} = dest_thy_const tm
    in Thy="min" orelse Thy="bool" end
  else if is_comb tm then pure (rator tm) andalso pure (rand tm)
  else if is_abs tm then pure (body tm) else true

(* A deliberately simple, per-goal structural DAG encoder. This is not the
   product's memoized recipe/size encoder. Full framed node text is the key;
   only child IDs are interned, in children-before-parent traversal order. *)
fun goal_text (hs,c) = let
  fun frame s = Int.toString (size s) ^ ":" ^ s
  fun seq tag xs = String.concat (map frame (tag::xs))
  val table = ref (dempty String.compare)
  val definitions = ref ([] : string list)
  fun node tag xs = let val key = seq tag xs
    in case Redblackmap.peek (!table,key) of SOME i => Int.toString i
    | NONE => let val i = Redblackmap.numItems (!table)
      in table := dadd key i (!table); definitions := frame key :: !definitions;
         Int.toString i end end
  fun ty t = if is_vartype t then node "v" [dest_vartype t]
    else let val {Thy,Tyop,Args} = dest_thy_type t
      in node "t" (Thy::Tyop::map ty Args) end
  fun index v [] = NONE
    | index v (x::xs) = if Term.term_eq v x then SOME 0
      else Option.map (fn n => n+1) (index v xs)
  fun term bs t = if is_var t then let val (name,typ) = dest_var t
      val typ = ty typ
    in case index t bs of NONE => node "F" [name,typ]
      | SOME n => node "B" [Int.toString n,typ] end
    else if is_const t then let val {Thy,Name,Ty} = dest_thy_const t
      in node "C" [Thy,Name,ty Ty] end
    else if is_comb t then let val f = term bs (rator t)
      val x = term bs (rand t) in node "A" [f,x] end
    else let val (v,b) = dest_abs t val typ = ty (type_of v)
      val body = term (v::bs) b in node "L" [typ,body] end
  val hypotheses = map (term []) (mk_fast_set Term.compare hs)
  val conclusion = term [] c
  in seq "goal-dag" [frame "nodes" ^ String.concat (rev (!definitions)),
       seq "hyp" hypotheses,conclusion] end
end;

(* Ordinary simp metadata, copied from the narrow retained stature definition,
   NOT a cached provider or a call into the candidate implementation. *)
structure QualStature =
struct
open HolKernel aiLib
 type stature = {simp : bool, local_ : bool}
 val empty_stature = {simp=false,local_=false}
 val _ = BasicProvers.srw_ss
 fun remove removed thmid = case String.fields (fn c => c = #".") removed of
     [name] => #2 (split_string "Theory." thmid)=name
   | [thy,name] => thmid=thy ^ "Theory." ^ name | _ => thmid=removed
 fun create () = let val current = current_theory ()
   fun delta (ThmSetData.ADD ({Thy,Name},_),names) =
         dadd (Thy ^ "Theory." ^ Name) () names
     | delta (ThmSetData.REMOVE removed,names) =
         dfoldl (fn (name,(),result) => if remove removed name then result
           else dadd name () result) (dempty String.compare) names
   val names = foldl (fn (thy,names) => foldl delta names
     (ThmSetData.theory_data {settype="simp",thy=thy}))
     (dempty String.compare) (ancestry current @ [current])
   in (current,names) end
 fun stature_of (current,names) thmid =
   case total (split_string "Theory.") thmid of SOME (thy,_) =>
     if thy=mlThmData.namespace_tag then empty_stature
     else {simp=dmem thmid names,local_=thy=current}
   | NONE => empty_stature
end;

val _ = app use (map (fn name => "oracle/" ^ name ^ ".sml")
  ["QualFeature","OracleNearestNeighbor","OracleMesh","OracleMeshData",
   "OracleMePo","QualDump"]);

structure QualificationOracle =
struct
open HolKernel boolLib aiLib Qualification
fun run () = let
  val input = env "HHSEM_INPUTS"
  val output = env "HHSEM_OUTPUT"
  val _ = loadPath := lines (env "HHREF_PATHS") @ !loadPath
  val theories = lines (input ^ "/theories.txt")
  val _ = need "279 theories" (length theories=279)
  val _ = app (fn thy => load (thy ^ "Theory")) theories
  val _ = new_theory "ReferenceContext"
  val goals = map (fn row => case fields row of [id,thy,name,"128"] =>
      (id,dest_thm (DB.fetch thy name),128)
    | _ => raise Fail "fixed goal row") (lines (input ^ "/goals.tsv"))
  val _ = need "eight goals" (length goals=8)
  fun qualify thy (name,th) = (thy ^ "Theory." ^ name,th)
  val raw = List.concat (map (fn thy => map (qualify thy) (DB.thms thy))
    (ancestry (current_theory ()) @ [current_theory ()])) @
    map (qualify mlThmData.namespace_tag)
      (mlThmData.unsafe_namespace_thms ())
  (* Seen includes stale first representatives, just like the pinned natural
     left fold. A later alias cannot silently repair stale-first admission. *)
  fun admit ((name,th),(facts,seen)) = let val g = dest_thm th
    val facts = if dmem g seen orelse not (uptodate_thm th) then facts
      else (name,th)::facts
    in (facts,dadd g () seen) end
  val admitted = #1 (foldl admit ([],dempty goal_compare) raw)
  val diag = TextIO.openOut (output ^ "/population.json")
  val _ = TextIO.output (diag,object [
    ("raw",Int.toString (length raw)),
    ("admitted",Int.toString (length admitted)),
    ("ancestry",array quote (ancestry (current_theory ()))),
    ("raw_names",array (quote o #1) raw)] ^ "\n")
  val _ = TextIO.closeOut diag
  val _ = need ("exact natural population: raw=" ^ Int.toString (length raw) ^
      " admitted=" ^ Int.toString (length admitted))
    (length raw=29376 andalso length admitted=27587)
  val rows = map (fn (name,th) =>
    (name,QualFeature.fea_of_goal true (dest_thm th))) admitted
  val expected_rows = map (fn line => case fields line of [name,fs] =>
      (name,map integer (String.tokens (fn c => c = #",") fs))
    | _ => raise Fail "candidate TSV") (lines (input ^ "/candidates.tsv"))
  val _ = need "independent pinned extraction/order" (rows=expected_rows)
  val data = (QualFeature.learn_tfidf rows,rows)
  val _ = QualDump.dump (output ^ "/corpus.jsonl") goals data
  val out = TextIO.openOut (output ^ "/oracle.jsonl")
  fun put fields = TextIO.output (out,object fields ^ "\n")
  val facts = Vector.fromList admitted
  val features = Vector.fromList (map #2 rows)
  val names = map #1 admitted
  val byname = dnew String.compare (Portable.mapi (fn i => fn (n,_) => (n,i))
    admitted)
  val bygoal = dnew goal_compare (Portable.mapi (fn i => fn (_,th) =>
    (dest_thm th,i)) admitted)
  fun fetch name = #2 (valOf (mlThmData.thm_of_name name))
  val definitions = mk_fast_set String.compare (List.concat (map (fn thy =>
    map (fn (name,_) => thy ^ "Theory." ^ name) (DB.definitions thy) @
    map (fn {thmname={Thy,Name},...} => Thy ^ "Theory." ^ Name)
      (DefnBaseCore.thy_userdefs {thyname=thy}))
      (ancestry (current_theory ()))))
  val defs = dnew String.compare (map (fn n => (n,())) definitions)
  val pure_flags = Vector.map (pure o concl o #2) facts
  val _ = Vector.app (fn (name,th) => put [("kind",quote "fact"),
    ("name",quote name),("goal",quote (goal_text (dest_thm th))),
    ("pure",Bool.toString (pure (concl th)))]) facts

  (* Resolve raw proof tags directly against FIRST DB binding, before alias
     canonicalization/pure filtering. No hhNBData proof-plan result is used. *)
  val depindices = dnew String.compare (map (fn thy => let
    fun first ((name,th),table) = let val n = mlThmData.depnumber_of_thm th
      in if dmem n table then table else dadd n name table end
    val index = foldl first (dempty Int.compare) (DB.thms thy)
    in (thy,index) end) (ancestry (current_theory ())))
  fun resolve (thy,n) = let
    val name = dfind n (dfind thy depindices)
    val th = DB.fetch thy name
    val _ = need "stale raw dependency" (uptodate_thm th)
    in dfind (dest_thm th) bygoal end
  fun rawdeps (name,th) = if String.isPrefix
      (mlThmData.namespace_tag ^ "Theory.") name then []
    else Dep.depidl_of (Tag.dep_of (tag th))
  fun proof (i,(name,th)) = if dmem name defs then NONE else let
    val deps = rawdeps (name,th)
    in if length deps > 20 then NONE else
      Option.map (fn ps => (i,mk_fast_set Int.compare ps))
        (total (map resolve) deps) end
  fun proof_compare ((i,ps),(j,qs)) = case Int.compare (i,j) of
      EQUAL => list_compare Int.compare (ps,qs) | order => order
  val baseline_proofs = mk_fast_set proof_compare
    (List.mapPartial proof (Portable.mapi (fn i => fn x => (i,x)) admitted))

  (* Original TASK04 eligibility/anonymous construction, independently of
     accepted support TSV: TSV is an equality check, never the generator. *)
  val excluded = map (fn (id,_,_) => let
      val (thy,name) = split_string "/" id
      in thy ^ "Theory." ^ name end) goals
  fun eligible (name,th) = let
    val raw = Dep.depidl_of (Tag.dep_of (tag th))
    val (intact,deps) = mlThmData.intactdep_of_thm th
    val canonical = List.mapPartial (fn dep => total
      (fn () => dfind (dest_thm (fetch dep)) bygoal) ()) deps
    val learned = filter (fn i => not (Vector.sub (pure_flags,i))) canonical
    in if not (mem name excluded) andalso not (dmem name defs) andalso
      intact andalso length canonical=length raw andalso length raw<=20
      andalso not (null learned) andalso not (pure (concl th))
      then SOME (name,length raw) else NONE end
  val pool = Vector.fromList (List.mapPartial eligible admitted)
  val expected = ref (lines (input ^ "/observations.tsv"))
  val seen = ref bygoal
  val accepted = ref 0
  val observations = ref ([] : (int list * int list) list)
  fun construct i = if !accepted=8192 orelse i=Vector.length pool then ()
    else let
      val (_,count) = Vector.sub (pool,i)
      val k = Int.max (2,Int.min (20,count))
      val supports = List.tabulate (k,fn j =>
        #1 (Vector.sub (pool,(i+j) mod Vector.length pool)))
      val checked = LIST_CONJ (map fetch supports)
      val goal = dest_thm checked
      val fs = QualFeature.fea_of_goal true goal
      val strings = QualFeature.sfea_of_goal true goal
      val fits = length fs<=512 andalso length fs*k<=4096
      val fresh = not (dmem goal (!seen))
      val _ = if fits andalso fresh then let
        val actual = String.concatWith "," supports ^ "\t" ^
          String.concatWith "," (map Int.toString fs)
        val _ = case !expected of line::rest =>
            (need "full checked original observation" (line=actual);
             expected := rest) | [] => raise Fail "extra observation"
        val ps = mk_fast_set Int.compare (map (fn n => dfind n byname) supports)
        val _ = need "nonpure anonymous supports"
          (List.all (fn p => not (Vector.sub (pure_flags,p))) ps)
        val _ = put [("kind",quote "observation"),
          ("index",Int.toString (!accepted)),("checked","true"),
          ("anonymous","true"),("goal",quote (goal_text goal)),
          ("premises",array quote supports),("features",array Int.toString fs),
          ("strings",array quote strings)]
        in observations := (fs,ps):: !observations;
           seen := dadd goal 0 (!seen); accepted := !accepted+1 end else ()
      in construct (i+1) end
  val _ = construct 0
  val _ = need "all 8192 independently reconstructed"
    (!accepted=8192 andalso null (!expected))
  val observations = rev (!observations)

  (* Independent complete count enumerator. A candidate gets self prior 1000
     and one use per distinct complete proof, AFTER complete proof resolution.
     Pure candidates keep self prior only. Anonymous docs are distinct from
     all baseline goals, established above, not assumed from feature hashes. *)
  val baseline_counts = Array.tabulate (Vector.length facts,fn i =>
    ref (1000,dnew Int.compare (map (fn f => (f,1000))
      (Vector.sub (features,i)))))
  fun increment fs p = if Vector.sub (pure_flags,p) then () else let
    val cell = Array.sub (baseline_counts,p)
    val (total,counts) = !cell
    fun add (f,counts) = dadd f
      (1+(dfind f counts handle NotFound => 0)) counts
    in cell := (total+1,foldl add counts fs) end
  val _ = app (fn (doc,ps) => app (increment (Vector.sub (features,doc))) ps)
    baseline_proofs
  fun frequencies vectors = foldl (fn (fs,counts) => foldl (fn (f,counts) =>
    dadd f (1+(dfind f counts handle NotFound => 0)) counts) counts fs)
    (dempty Int.compare) vectors
  val metadata = OracleMeshData.make admitted
  val equivalent = OracleMeshData.equivalent metadata
  val induction = OracleMeshData.induction metadata
  val statures = QualStature.create ()
  val mepo_context = OracleMePo.make_context
    {current_theory=current_theory (),facts=map (fn (name,th) =>
      {thmid=name,theory= #1 (split_string "Theory." name),concl=concl th,
       stature=QualStature.stature_of statures name}) admitted}
  fun slow_mepo goal n = OracleMesh.finish induction n
    (OracleMePo.mepo_rank_with_fudge OracleMePo.default_fudge mepo_context
      goal (OracleMesh.over_request n))
  fun dependencies name = SOME (mlThmData.validdep_of_thmid name)
  fun allowed name = dmem name byname
  fun state (state_name,n) = let
    val counts = Array.tabulate (Array.length baseline_counts,fn i =>
      ref (!(Array.sub (baseline_counts,i))))
    val df = frequencies (map #2 rows @ map #1 (take n observations))
    val population = Real.fromInt (length rows+n)
    fun add (fs,ps) = app (fn p => let val cell = Array.sub (counts,p)
      val (total,row) = !cell
      val row = foldl (fn (f,row) => dadd f
        (1+(dfind f row handle NotFound => 0)) row) row fs
      in cell := (total+1,row) end) ps
    val _ = app add (take n observations)
    fun idf f = Math.ln (population / Real.fromInt (dfind f df))
    fun score query i = let
      val (total,row) = !(Array.sub (counts,i))
      val t = Real.fromInt total
      fun cell f = dfind f row handle NotFound => 0
      val known = filter (fn f => dmem f df) query
      val positive = foldl (fn (f,s) => if cell f=0 then s else
        s + idf f * Math.ln (5.0 * Real.fromInt (cell f) / t)) 0.0 known
      val absent = foldl (fn (f,s) => if cell f<>0 then s else
        s + idf f * ~18.0) 0.0 known
      val negative = 0.2 * foldl (fn ((f,c),s) =>
        if mem f known then s else
          s + idf f * Math.ln (Real.fromInt (total-c+1) / t)) 0.0 (dlist row)
      in 30.0 * Math.ln t + positive + absent + negative end
    fun slow_nb fs n = map #1 (take n (Listsort.sort
      (fn ((_,a),(_,b)) => Real.compare (b,a))
      (Portable.mapi (fn i => fn name => (name,score fs i)) names)))
    fun mash fs n = let
      val generous = OracleMesh.over_request n
      val depth = 2*generous+25
      val learner = OracleMesh.mesh_facts_by (op =) depth
        [(0.5,(OracleMesh.weight_facts_steeply (slow_nb fs depth),[])),
         (0.5,(OracleMesh.weight_facts_steeply
           (OracleNearestNeighbor.thmknn data depth fs),[]))]
      val (merged,unknown) = OracleMesh.merge_mash_channels_by equivalent
        {max_facts=depth,suggestions=learner,facts=names,chained=[],unknown=[]}
      val expanded = OracleMesh.add_thmdep_if allowed dependencies
        generous merged
      in (OracleMesh.finish induction n expanded,unknown) end
    fun one (id,goal,n) = let
      val fs = QualFeature.fea_of_goal true goal
      val mepo = slow_mepo goal n
      val (mash,unknown) = mash fs n
      val mesh = OracleMesh.mesh_facts_by equivalent n
        [(0.5,(OracleMesh.weight_facts_steeply mepo,[])),
         (0.5,(OracleMesh.weight_facts_steeply mash,unknown))]
      val ranks = [("knn",OracleNearestNeighbor.thmknn_wdep data n fs),
        ("mepo",mepo),("nb",slow_nb fs n),("mesh",mesh)]
      in app (fn (method,ranking) => put [("kind",quote "ranking"),
        ("state",quote state_name),("method",quote method),("goal",quote id),
        ("limit",Int.toString n),("features",array Int.toString fs),
        ("ranking",array quote ranking)]) ranks end
    in app one goals end
  val _ = app state [("E",0),("R",1024),("G",4096),("M",8192)]
  val _ = put [("kind",quote "complete")]
  val _ = TextIO.closeOut out
  val _ = testutils.tprint "independent full-profile semantic oracle"
  val _ = testutils.OK ()
  in () end
end
val _ = (QualificationOracle.run (); OS.Process.exit OS.Process.success)
  handle e => (TextIO.output (TextIO.stdErr,General.exnMessage e ^ "\n");
               OS.Process.exit OS.Process.failure);
