(* Diagnostic human-proof qualification only; no selector or delta model. *)
open HolKernel boolLib aiLib testutils

val root = valOf (OS.Process.getEnv "HHSTATE_PLAN")
val output = valOf (OS.Process.getEnv "HHSTATE_OUTPUT")
val _ = loadPath := Reference.lines (root ^ "/paths.txt") @ !loadPath
val _ = app (fn thy => load (thy ^ "Theory"))
  (Reference.lines (root ^ "/theories.txt"))
val _ = new_theory "ReferenceContext"
val (_, rows) = mlThmData.create_thmdata ()
fun fetch name = #2 (valOf (mlThmData.thm_of_name name))
val bygoal = dnew goal_compare
  (map (fn (name, _) => (dest_thm (fetch name), name)) rows)
val theories = ancestry (current_theory ())
val definitions = mk_fast_set String.compare
  (List.concat (map (fn thy =>
     map (fn (name, _) => thy ^ "Theory." ^ name) (DB.definitions thy) @
     map (fn {thmname = {Thy, Name}, ...} => Thy ^ "Theory." ^ Name)
       (DefnBaseCore.thy_userdefs {thyname = thy})) theories))
val defs = dnew String.compare (map (fn name => (name, ())) definitions)

(* Existing pure-logic-conclusion rule, independent of feature hashes. *)
fun pure tm =
  if is_const tm then
    let val {Thy, ...} = dest_thy_const tm
    in Thy = "min" orelse Thy = "bool" end
  else if is_comb tm then pure (rator tm) andalso pure (rand tm)
  else if is_abs tm then pure (body tm)
  else true

val out = TextIO.openOut output
fun put row = TextIO.output (out, Reference.object row ^ "\n")
val excluded = map (fn row => case Reference.fields row of
    [_, thy, name, _] => thy ^ "Theory." ^ name
  | _ => raise Fail "goal row") (Reference.lines (root ^ "/goals.tsv"))
val eligible = ref ([] : (string * int) list)
val _ = app (fn (name, _) => let
  val th = fetch name
  val raw = Dep.depidl_of (Tag.dep_of (Thm.tag th))
  val (intact, deps) = mlThmData.intactdep_of_thm th
  val canonical = List.mapPartial (fn dep =>
    total (fn () => dfind (dest_thm (fetch dep)) bygoal) ()) deps
  val complete = intact andalso length canonical = length raw
  val learned = mk_fast_set String.compare
    (filter (not o pure o concl o fetch) canonical)
  val usable = not (mem name excluded) andalso not (dmem name defs)
    andalso complete andalso
    length raw <= 20 andalso not (null learned) andalso not (pure (concl th))
  val _ = if usable then eligible := (name, length raw) :: !eligible else ()
  in put [("kind", Reference.quote "qualification"),
    ("name", Reference.quote name),
    ("definition", Bool.toString (dmem name defs)),
    ("original_dependency_count", Int.toString (length raw)),
    ("all_premises_resolved", Bool.toString complete),
    ("learned_premises", Reference.array Reference.quote learned)] end) rows
(* Additional observations must not merely rescan proofs already in the
   ordinary baseline. Construct actual checked anonymous conjunction proofs
   from eligible real source statements. Source dependency-count distribution
   fixes the support size, rather than scores or replacement timings. *)
val pool = Vector.fromList (rev (!eligible))
val seen = ref bygoal
val accepted = ref 0
fun construct i = if !accepted = 8192 orelse i = Vector.length pool then ()
  else let
    val (anchor, original_count) = Vector.sub (pool, i)
    val k = Int.max (2, Int.min (20, original_count))
    val names = List.tabulate (k, fn j =>
      #1 (Vector.sub (pool, (i + j) mod Vector.length pool)))
    val proof = LIST_CONJ (map fetch names)
    val goal = dest_thm proof
    val features = mlFeature.fea_of_goal true goal
    val fits = length features <= 512 andalso length features * k <= 4096
    val fresh = not (dmem goal (!seen))
    val _ = if fits andalso fresh then
      (seen := dadd goal anchor (!seen); accepted := !accepted + 1;
       put [("kind", Reference.quote "state_observation"),
         ("anchor", Reference.quote anchor),
         ("premises", Reference.array Reference.quote names),
         ("features", Reference.array Reference.integer features),
         ("checked", "true"), ("anonymous", "true")]) else ()
    in construct (i + 1) end
val _ = construct 0
val _ = TextIO.closeOut out
val _ = tprint "8192 genuinely additional checked anonymous observations"
val _ = if !accepted = 8192 then OK () else die "insufficient observations"
val _ = tprint "state qualification covers exact natural population"
val _ = if length rows = 27587 then OK () else die "candidate mismatch"
val _ = tprint "definition and pure-logic guards independently sanity checked"
val _ = if dmem "extended_emitTheory.BAG_VAL_DEF" defs andalso
           pure (concl boolTheory.TRUTH) andalso
           not (pure (concl arithmeticTheory.ADD_CLAUSES))
        then OK () else die "qualification guards"
val _ = OS.Process.exit OS.Process.success
