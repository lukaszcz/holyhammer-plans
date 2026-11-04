structure hhStature :> hhStature =
struct

open HolKernel boolSyntax aiLib

(* Loading this provider installs the simp metadata reader before foreground
   snapshots.  Captured reads below never call the live simpset accessor. *)
val _ = BasicProvers.srw_ss

type stature =
  {simp : bool, local_ : bool, def : bool, induction : bool}
type name_set = (string, unit) Redblackmap.dict
type induction_concls = (goal, unit) Redblackmap.dict
type statures = (string, stature) Redblackmap.dict
type captured_fact =
  {thmid : string, conclusion : term, definition : bool}

val empty_stature =
  {simp = false, local_ = false, def = false, induction = false}

fun thmid_of_kname ({Thy, Name} : KernelSig.kernelname) =
  Thy ^ "Theory." ^ Name

fun theory_name_of thmid =
  case total (split_string "Theory.") thmid of
      SOME (thy, name) =>
        if thy <> "" andalso name <> "" andalso
           thy <> mlThmData.namespace_tag
        then SOME (thy, name)
        else NONE
    | NONE => NONE

fun remove_name removed thmid =
  case String.fields (fn c => c = #".") removed of
      [name] =>
        (case theory_name_of thmid of
             SOME (_, thmname) => thmname = name
           | NONE => false)
    | [thy, name] => thmid = thy ^ "Theory." ^ name
    | _ => thmid = removed

fun remove_from_set removed names =
  dfoldl
    (fn (thmid, (), result) =>
      if remove_name removed thmid then result
      else dadd thmid () result)
    (dempty String.compare) names

fun simp_set_of_deltas deltas =
  foldl
    (fn (delta, names) =>
      case delta of
          ThmSetData.ADD (kname, _) =>
            dadd (thmid_of_kname kname) () names
        | ThmSetData.REMOVE name => remove_from_set name names)
    (dempty String.compare) deltas

val simp_thmids_of_deltas = dkeys o simp_set_of_deltas

fun target_theories_in context target =
  mk_sameorder_set String.compare
    (Theory.ancestry_in context target @ [target])

fun induction_concls_of thms =
  foldl
    (fn (thm, conclusions) =>
      dadd ([], Thm.concl thm) () conclusions)
    (dempty goal_compare) thms

fun induction_by_concl conclusions conclusion =
  dmem ([], conclusion) conclusions

fun predicate_type ty =
  let val (arguments, result) = strip_fun ty in
    not (null arguments) andalso result = Type.bool
  end

fun lower_string string = CharVector.map Char.toLower string

fun base_name thmid =
  case theory_name_of thmid of
      SOME (_, name) => name
    | NONE => thmid

fun induction_by_shape thmid conclusion =
  let val (parameters, _) = strip_forall conclusion in
    String.isSubstring "induct" (lower_string (base_name thmid)) andalso
    List.exists (predicate_type o type_of) parameters
  end

fun add_captured_stature current simp_names def_names induction_conclusions
      ({thmid, conclusion, definition} : captured_fact, result) =
  let
    val def = definition orelse dmem thmid def_names
    val induction =
      induction_by_concl induction_conclusions conclusion orelse
      induction_by_shape thmid conclusion
    val local_ = case theory_name_of thmid of
        SOME (thy, _) => SOME thy = current
      | NONE => false
    val stature =
      {simp = dmem thmid simp_names, local_ = local_,
       def = def, induction = induction}
  in
    dadd thmid stature result
  end

(* The captured constructor is deliberately independent of DB, DefnBase and
   TypeBase.  Those owners are read once by the foreground compatibility
   wrapper below and reduced to this immutable input. *)
fun make_statures_with_current
      {current_theory, simp_thmids, definition_thmids,
       induction_conclusions, facts} =
  let
    val simp_names = foldl (fn (name, set) => dadd name () set)
      (dempty String.compare) simp_thmids
    val def_names = foldl (fn (name, set) => dadd name () set)
      (dempty String.compare) definition_thmids
    val induction_names = induction_concls_of
      (map (fn conclusion => Thm.ASSUME conclusion) induction_conclusions)
  in
    foldl (add_captured_stature current_theory simp_names def_names
      induction_names) (dempty String.compare) facts
  end

fun make_statures
      {current_theory, simp_thmids, definition_thmids,
       induction_conclusions, facts} =
  make_statures_with_current
    {current_theory = SOME current_theory, simp_thmids = simp_thmids,
     definition_thmids = definition_thmids,
     induction_conclusions = induction_conclusions, facts = facts}

val create_statures_from_captured = make_statures

fun create_statures_with_theories context
    {current_theory, theories, induction_theories,
     facts : captured_fact list} =
  let
    fun member_theory theory =
      List.exists (fn candidate => candidate = theory) theories
    val simp_thmids = simp_thmids_of_deltas
      (List.concat (map (fn theory =>
        ThmSetData.theory_data_in context
          {settype = "simp", thy = theory}) theories))
    val definition_thmids = List.mapPartial (fn {Thy, Name} =>
      if member_theory Thy then SOME (thmid_of_kname {Thy = Thy, Name = Name})
      else NONE) (DefnBaseCore.userdef_thmnames_in context)
    fun induction_conclusions_of theory =
      case TypeBase.thy_typebase_in context {thyname = theory} of
          NONE => []
        | SOME typebase => TypeBasePure.listItems typebase
            |> List.mapPartial (total TypeBasePure.induction_of)
            |> map Thm.concl
    val induction_conclusions = List.concat
      (map induction_conclusions_of induction_theories)
  in
    make_statures_with_current
      {current_theory = current_theory, simp_thmids = simp_thmids,
       definition_thmids = definition_thmids,
       induction_conclusions = induction_conclusions, facts = facts}
  end

(* Preserve the existing explicit-target API's caller-supplied facts. *)
fun create_statures_from_context context
    {current_theory, facts : captured_fact list} =
  create_statures_with_theories context
    {current_theory = SOME current_theory,
     theories = target_theories_in context current_theory,
     induction_theories = [current_theory], facts = facts}

fun create_statures_from_inventory context
    {current_theory, theories, facts : captured_fact list} =
  let
    val selected = case current_theory of
        NONE => mk_sameorder_set String.compare theories
      | SOME current => target_theories_in context current
    fun selected_fact ({thmid, ...} : captured_fact) =
      case theory_name_of thmid of
          SOME (owner, _) => List.exists (fn name => name = owner) selected
        | NONE => false
    val induction_theories = case current_theory of
        NONE => selected
      | SOME current => [current]
  in
    create_statures_with_theories context
      {current_theory = current_theory, theories = selected,
       induction_theories = induction_theories,
       facts = List.filter selected_fact facts}
  end

fun create_statures_for current =
  let
    val context = Context.snapshot ()
    val theories = target_theories_in context current
    val database = List.concat (map (DB.thy_in context) theories)
    val facts = map (fn (((thy, name), (thm, info))) =>
      {thmid = thmid_of_kname {Thy = thy, Name = name},
       conclusion = Thm.concl thm,
       definition = #class info = DB.Def} : captured_fact) database
  in
    create_statures_from_context context
      {current_theory = current, facts = facts}
  end

fun create_statures () = create_statures_for (Theory.current_theory ())

fun stature_of statures thmid =
  case theory_name_of thmid of
      NONE => empty_stature
    | SOME _ => if dmem thmid statures then dfind thmid statures
                else empty_stature

end
