(* ========================================================================  *)
(* FILE          : mlFeature.sml                                             *)
(* DESCRIPTION   : Features for machine learning on terms                    *)
(* AUTHOR        : (c) Thibault Gauthier, University of Innsbruck            *)
(* DATE          : 2017                                                      *)
(* ========================================================================= *)

structure CapturedSetupFeature :> CapturedSetupFeature =
struct

open HolKernel Abbrev boolLib aiLib

val ERR = mk_HOL_ERR "mlFeature"

type fea = int list
type symfreq = (int, int) Redblackmap.dict
type symweight = (int, real) Redblackmap.dict

val fea_compare = list_compare Int.compare

type opener = term -> term * term

val work_quantum = 256

fun checked_reverse checkpoint values =
  let fun loop [] result = (checkpoint (); result)
        | loop (item :: rest) result =
            (checkpoint (); loop rest (item :: result))
  in loop values [] end

fun checked_map checkpoint function items =
  let fun loop [] result = checked_reverse checkpoint result
        | loop (item :: rest) result =
            let val _ = checkpoint ()
                val value = function item
            in loop rest (value :: result) end
  in checkpoint (); loop items [] end

fun checked_string_compare checkpoint (left, right) =
  let
    val left_size = String.size left
    val right_size = String.size right
    val bound = Int.min (left_size, right_size)
    fun loop index =
      if index = bound then
        (checkpoint (); Int.compare (left_size, right_size))
      else
        (checkpoint ();
         case Char.compare (String.sub (left, index),
                            String.sub (right, index)) of
             EQUAL => loop (index + 1)
           | order => (checkpoint (); order))
  in checkpoint (); loop 0 end

fun bounded_fast_set checkpoint compare values =
  let
    val table = List.foldl (fn (item, result) =>
      (checkpoint (); Redblackmap.insert (result, item, ())))
      (Redblackmap.mkDict compare) values
    val reversed = Redblackmap.foldl (fn (item, (), result) =>
      (checkpoint (); item :: result)) [] table
  in checked_reverse checkpoint reversed end

fun bounded_string_set checkpoint values =
  bounded_fast_set checkpoint (checked_string_compare checkpoint) values

fun checked_append checkpoint left right =
  List.foldr (fn (item, result) => (checkpoint (); item :: result))
    right left

fun checked_concat checkpoint rows =
  List.foldr (fn (row, result) => checked_append checkpoint row result)
    [] rows

fun checked_sort_unique checkpoint compare values =
  let
    fun split ([], left, right) =
          (checked_reverse checkpoint left, checked_reverse checkpoint right)
      | split ([item], left, right) =
          (checkpoint ();
           (checked_reverse checkpoint (item :: left),
            checked_reverse checkpoint right))
      | split (x :: y :: rest, left, right) =
          (checkpoint (); split (rest, x :: left, y :: right))
    fun merge ([], right) = right
      | merge (left, []) = left
      | merge (left as x :: xs, right as y :: ys) =
          (checkpoint ();
           case compare (x, y) of
               GREATER => y :: merge (left, ys)
             | _ => x :: merge (xs, right))
    fun sort [] = []
      | sort [item] = (checkpoint (); [item])
      | sort items =
          let val (left, right) = split (items, [], [])
          in merge (sort left, sort right) end
    fun unique [] = []
      | unique [item] = (checkpoint (); [item])
      | unique (x :: (rest as y :: _)) =
          (checkpoint ();
           if compare (x, y) = EQUAL then unique rest
           else x :: unique rest)
    val _ = checkpoint ()
    val result = unique (sort values)
    val _ = checkpoint ()
  in result end

(* This is deliberately the same top-down walk and reverse-preorder result
   as HolKernel.find_terms.  Its only extra parameters are abstraction opening
   and a bounded-work checkpoint. *)
fun find_terms_using_with_checkpoint checkpoint open_abs P tm =
  let
    val found = ref []
    fun walk t =
      (checkpoint ();
       if P t then found := t :: !found else ();
       if is_abs t then walk (snd (open_abs t))
       else if is_comb t then (walk (rator t); walk (rand t))
       else ())
  in
    checkpoint ();
    walk tm;
    checkpoint ();
    !found
  end

fun find_terms_using open_abs P tm =
  find_terms_using_with_checkpoint (fn () => ()) open_abs P tm

(* -------------------------------------------------------------------------
   Constants, variables and types
   ------------------------------------------------------------------------- *)

fun string_of_const tm =
  let val {Thy,Name,Ty} = dest_thy_const tm in Name ^ "." ^ Thy ^ ".c" end

fun constfea_of_using checkpoint strings open_abs tm =
  strings
    (checked_map checkpoint string_of_const
      (find_terms_using_with_checkpoint checkpoint open_abs is_const tm))

fun constfea_of_with_checkpoint checkpoint =
  constfea_of_using checkpoint (bounded_string_set checkpoint)

fun constfea_of open_abs tm =
  constfea_of_with_checkpoint (fn () => ()) open_abs tm

fun string_of_var tm = fst (dest_var tm) ^ ".v"

fun varfea_of_using checkpoint strings open_abs tm =
  strings
    (checked_map checkpoint string_of_var
      (find_terms_using_with_checkpoint checkpoint open_abs is_var tm))

fun varfea_of_with_checkpoint checkpoint =
  varfea_of_using checkpoint (bounded_string_set checkpoint)

fun varfea_of open_abs tm =
  varfea_of_with_checkpoint (fn () => ()) open_abs tm

fun concat_strings_with_checkpoint checkpoint chunks =
  let
    val total = List.foldl (fn (chunk, count) =>
      (checkpoint (); count + String.size chunk)) 0 chunks
    val remaining = ref chunks
    val current = ref ""
    val offset = ref 0
    fun advance () = case !remaining of
        [] => raise ERR "concat_strings" "length mismatch"
      | chunk :: rest =>
          (remaining := rest; current := chunk; offset := 0;
           if chunk = "" then (checkpoint (); advance ()) else ())
    fun next index =
      let
        val _ = if !offset = String.size (!current) then advance () else ()
        val character = String.sub (!current, !offset)
        val _ = offset := !offset + 1
        val _ = if index mod work_quantum = 0 then checkpoint () else ()
      in character end
    val result = if total = 0 then "" else CharVector.tabulate (total, next)
    val _ = checkpoint ()
  in result end

fun intersperse_with_checkpoint checkpoint separator values =
  let fun loop [] = []
        | loop [value] = (checkpoint (); [value])
        | loop (value :: rest) =
            (checkpoint (); value :: separator :: loop rest)
  in loop values end

fun zeroed_type_using checkpoint concat ty =
  let
    val _ = checkpoint ()
    val result = if is_vartype ty then "T" else
      let
        val {Args,Thy,Tyop} = dest_thy_type ty
        val name = concat [Tyop, ".", Thy,
          ".t"]
      in
        if null Args then name
        else concat
          (checked_append checkpoint
            ("(" :: name :: intersperse_with_checkpoint checkpoint " "
              (checked_map checkpoint
                (zeroed_type_using checkpoint concat) Args)) [")"])
      end
    val _ = checkpoint ()
  in result end

fun zeroed_type_with_checkpoint checkpoint =
  zeroed_type_using checkpoint (concat_strings_with_checkpoint checkpoint)
fun zeroed_type ty = zeroed_type_with_checkpoint (fn () => ()) ty

fun typefea_of_using checkpoint concat strings open_abs tm =
  let
    val terms = find_terms_using_with_checkpoint checkpoint open_abs
      (fn x => is_const x orelse is_var x) tm
    val types = checked_map checkpoint type_of terms
    val encoded = checked_map checkpoint
      (zeroed_type_using checkpoint concat) types
  in strings encoded end

fun typefea_of_with_checkpoint checkpoint =
  typefea_of_using checkpoint (concat_strings_with_checkpoint checkpoint)
    (bounded_string_set checkpoint)
fun typefea_of open_abs tm =
  typefea_of_with_checkpoint (fn () => ()) open_abs tm

(* -------------------------------------------------------------------------
   Subterms
   ------------------------------------------------------------------------- *)

fun atoms_of_with_checkpoint checkpoint open_abs tm =
  (checkpoint ();
   if is_eq tm andalso type_of (lhs tm) = bool then
     checked_append checkpoint
       (atoms_of_with_checkpoint checkpoint open_abs (lhs tm))
       (atoms_of_with_checkpoint checkpoint open_abs (rhs tm))
   else if is_conj tm orelse is_disj tm orelse is_imp_only tm then
     checked_append checkpoint
       (atoms_of_with_checkpoint checkpoint open_abs (lhand tm))
       (atoms_of_with_checkpoint checkpoint open_abs (rand tm))
   else if is_neg tm then
     atoms_of_with_checkpoint checkpoint open_abs (rand tm)
   else if is_forall tm then
     atoms_of_with_checkpoint checkpoint open_abs (snd (open_abs (rand tm)))
   else if is_exists tm then
     atoms_of_with_checkpoint checkpoint open_abs (snd (open_abs (rand tm)))
   else [tm])

fun atoms_of open_abs tm =
  atoms_of_with_checkpoint (fn () => ()) open_abs tm

fun zeroed_term_using checkpoint concat open_abs tm =
  let
    val _ = checkpoint ()
    val result =
      if is_var tm then "A"
      else if is_const tm then string_of_const tm
      else if is_comb tm then concat
        ["(", zeroed_term_using checkpoint concat open_abs (rator tm),
         " ", zeroed_term_using checkpoint concat open_abs (rand tm), ")"]
      else if is_abs tm then
        let val (_,body) = open_abs tm in
          concat
            ["(Abs ", zeroed_term_using checkpoint concat open_abs body,
             ")"]
        end
      else raise ERR "zeroed_term" ""
    val _ = checkpoint ()
  in result end

fun zeroed_term_with_checkpoint checkpoint =
  zeroed_term_using checkpoint (concat_strings_with_checkpoint checkpoint)
fun zeroed_term open_abs tm =
  zeroed_term_with_checkpoint (fn () => ()) open_abs tm

fun subfea_of_using checkpoint concat strings open_abs tm =
  let
    val atoms = atoms_of_with_checkpoint checkpoint open_abs tm
    val subterms = checked_concat checkpoint
      (checked_map checkpoint
        (find_terms_using_with_checkpoint checkpoint open_abs
          (fn _ => true)) atoms)
    val encoded = checked_map checkpoint
      (zeroed_term_using checkpoint concat open_abs) subterms
  in strings encoded end

fun subfea_of_with_checkpoint checkpoint =
  subfea_of_using checkpoint (concat_strings_with_checkpoint checkpoint)
    (bounded_string_set checkpoint)
fun subfea_of open_abs tm =
  subfea_of_with_checkpoint (fn () => ()) open_abs tm

(* -------------------------------------------------------------------------
   All features
   ------------------------------------------------------------------------- *)

(* HolKernel.term_size counts leaves and binders, but not applications.
   Only the cutoff matters here, so stop as soon as it is exceeded. *)
fun exceeds_term_cutoff checkpoint open_abs tm =
  let
    fun walk [] total = (checkpoint (); total > 2000)
      | walk (current :: rest) total =
          (checkpoint ();
           if total > 2000 then true
           else if is_comb current then
             walk (rator current :: rand current :: rest) total
           else if is_abs current then
             walk (snd (open_abs current) :: rest) (total + 1)
           else walk rest (total + 1))
  in checkpoint (); walk [tm] 0 end

fun sfea_of_term_using_impl checkpoint concat strings open_abs b tm =
  let
    val _ = checkpoint ()
    val result =
      if (not b) orelse exceeds_term_cutoff checkpoint open_abs tm then
        constfea_of_using checkpoint strings open_abs tm
      else
        checked_append checkpoint
          (subfea_of_using checkpoint concat strings open_abs tm)
          (checked_append checkpoint
            (constfea_of_using checkpoint strings open_abs tm)
            (checked_append checkpoint
              (varfea_of_using checkpoint strings open_abs tm)
              (typefea_of_using checkpoint concat strings open_abs tm)))
    val _ = checkpoint ()
  in result end

fun sfea_of_term_using_with_checkpoint checkpoint =
  sfea_of_term_using_impl checkpoint
    (concat_strings_with_checkpoint checkpoint) (bounded_string_set checkpoint)
fun sfea_of_term_using open_abs b tm =
  sfea_of_term_using_with_checkpoint (fn () => ()) open_abs b tm

fun sfea_of_term b tm = sfea_of_term_using dest_abs b tm

fun sfea_of_goal_using_impl checkpoint concat strings open_abs b
      (assumptions, conclusion) =
  let
    val assumption_features = checked_concat checkpoint
      (checked_map checkpoint
        (sfea_of_term_using_impl checkpoint concat strings open_abs b)
        assumptions)
    val hypotheses = checked_map checkpoint (fn feature => feature ^ ".h")
      assumption_features
    val target = checked_map checkpoint (fn feature => feature ^ ".w")
      (sfea_of_term_using_impl checkpoint concat strings open_abs b conclusion)
  in
    strings (checked_append checkpoint target hypotheses)
  end

fun sfea_of_goal_using_with_checkpoint checkpoint =
  sfea_of_goal_using_impl checkpoint
    (concat_strings_with_checkpoint checkpoint) (bounded_string_set checkpoint)
fun sfea_of_goal_using open_abs b goal =
  sfea_of_goal_using_with_checkpoint (fn () => ()) open_abs b goal

(* Ordinary extraction has no cancellation callback. Share the traversal,
   using native string concatenation and canonical string sets. Explicit
   checkpoint paths retain bounded comparisons and concatenation. *)
fun sfea_of_goal b g =
  sfea_of_goal_using_impl (fn () => ()) String.concat
    (mk_fast_set String.compare) dest_abs b g

(* -------------------------------------------------------------------------
   Captured extraction and exact feature-input fingerprints
   ------------------------------------------------------------------------- *)

val feature_extractor_schema = "mlFeature.sfea.v1"
val raw_format_schema = "Term.write_raw.v1"

fun frame_with_checkpoint checkpoint text =
  concat_strings_with_checkpoint checkpoint
    [Int.toString (String.size text), ":", text]
fun frame text = frame_with_checkpoint (fn () => ()) text

fun node_with_checkpoint checkpoint tag values =
  let
    val body = concat_strings_with_checkpoint checkpoint
      (checked_map checkpoint (frame_with_checkpoint checkpoint) values)
    val result = concat_strings_with_checkpoint checkpoint
      [frame_with_checkpoint checkpoint tag,
       frame_with_checkpoint checkpoint body]
    val _ = checkpoint ()
  in result end
fun node tag values = node_with_checkpoint (fn () => ()) tag values

fun encode_type_with_checkpoint checkpoint ty =
  let
    val _ = checkpoint ()
    val result =
      if is_vartype ty then
        node_with_checkpoint checkpoint "V" [dest_vartype ty]
      else
        let
          val {Thy,Tyop,Args} = dest_thy_type ty
          val arguments = concat_strings_with_checkpoint checkpoint
            (checked_map checkpoint (fn argument =>
              frame_with_checkpoint checkpoint
                (encode_type_with_checkpoint checkpoint argument)) Args)
        in node_with_checkpoint checkpoint "O" [Thy, Tyop, arguments] end
    val _ = checkpoint ()
  in result end
fun encode_type ty = encode_type_with_checkpoint (fn () => ()) ty

fun encode_atom_with_checkpoint checkpoint tm =
  let
    val _ = checkpoint ()
    val result =
      if is_var tm then
        let val (name,ty) = dest_var tm in
          node_with_checkpoint checkpoint "v"
            [name, encode_type_with_checkpoint checkpoint ty]
        end
      else if is_const tm then
        let val {Thy,Name,Ty} = dest_thy_const tm in
          node_with_checkpoint checkpoint "c"
            [Thy, Name, encode_type_with_checkpoint checkpoint Ty]
        end
      else raise ERR "feature_input_fingerprint"
        "non-atomic raw-term entry"
    val _ = checkpoint ()
  in result end
fun encode_atom tm = encode_atom_with_checkpoint (fn () => ()) tm

fun encode_term_with_checkpoint checkpoint tm =
  let
    val _ = checkpoint ()
    val atoms = ref ([] : string list)
    val next = ref 0
    fun index atom =
      let
        val _ = checkpoint ()
        val i = !next
        val encoded = encode_atom_with_checkpoint checkpoint atom
      in
        next := i + 1;
        atoms := encoded :: !atoms;
        i
      end
    val raw = Term.write_raw_using checkpoint index tm
    val atom_text = concat_strings_with_checkpoint checkpoint
      (checked_map checkpoint (frame_with_checkpoint checkpoint)
        (checked_reverse checkpoint (!atoms)))
    val result = node_with_checkpoint checkpoint "term"
      [raw_format_schema, Thm.kernelid, raw, atom_text]
    val _ = checkpoint ()
  in result end
fun encode_term tm = encode_term_with_checkpoint (fn () => ()) tm

fun feature_input_fingerprint_with_checkpoint checkpoint (assumptions, goal) =
  let
    val _ = checkpoint ()
    val assumption_text = concat_strings_with_checkpoint checkpoint
      (checked_map checkpoint (fn assumption =>
        frame_with_checkpoint checkpoint
          (encode_term_with_checkpoint checkpoint assumption)) assumptions)
    val result = node_with_checkpoint checkpoint "mlFeature.input.v1"
      [feature_extractor_schema, raw_format_schema, Thm.kernelid,
       assumption_text, encode_term_with_checkpoint checkpoint goal]
    val _ = checkpoint ()
  in result end
fun feature_input_fingerprint goal =
  feature_input_fingerprint_with_checkpoint (fn () => ()) goal

fun feature_variant_input_with_checkpoint checkpoint mode goal =
  let
    val _ = checkpoint ()
    val extractor = node_with_checkpoint checkpoint feature_extractor_schema
      [if mode then "subterms" else "constants"]
    val result =
      {extractor = extractor,
       input = node_with_checkpoint checkpoint "mlFeature.variant-input.v1"
         [extractor,
          feature_input_fingerprint_with_checkpoint checkpoint goal]}
    val _ = checkpoint ()
  in result end
fun feature_variant_input mode goal =
  feature_variant_input_with_checkpoint (fn () => ()) mode goal

datatype captured = Captured of
  {sfea : string list, witness : (string * bool) list,
   mode : bool, extractor : string, fingerprint : string}

fun captured_sfea (Captured {sfea,...}) = sfea
fun captured_witness (Captured {witness,...}) = witness
fun captured_mode (Captured {mode,...}) = mode
fun captured_extractor (Captured {extractor,...}) = extractor
fun captured_fingerprint (Captured {fingerprint,...}) = fingerprint

fun witness_valid_in_with_checkpoint checkpoint context witness =
  let
    fun loop [] = (checkpoint (); true)
      | loop ((name, answer) :: rest) =
          (checkpoint ();
           Context.term_name_exists context name = answer andalso loop rest)
  in checkpoint (); loop witness end
fun witness_valid_in context witness =
  witness_valid_in_with_checkpoint (fn () => ()) context witness

fun sfea_of_goal_in_with_checkpoint checkpoint context b goal =
  let
    val remaining = ref 0
    fun work_checkpoint () =
      if !remaining = 0 then
        (checkpoint (); remaining := work_quantum - 1)
      else remaining := !remaining - 1
    val _ = checkpoint ()
    val answers = ref
      (Redblackmap.mkDict (checked_string_compare work_checkpoint))
    fun queried name =
      let val _ = work_checkpoint ()
          val answer = Context.term_name_exists context name
      in
        answers := Redblackmap.insert (!answers, name, answer);
        answer
      end
    val sfea = sfea_of_goal_using_with_checkpoint work_checkpoint
      (dest_abs_using queried) b goal
    val _ = checkpoint ()
    val reversed_witness = Redblackmap.foldl
      (fn (name, answer, result) =>
        (work_checkpoint (); (name, answer) :: result)) [] (!answers)
    val witness = checked_reverse work_checkpoint reversed_witness
    val _ = checkpoint ()
    val {extractor, input = fingerprint} =
      feature_variant_input_with_checkpoint work_checkpoint b goal
    val result = Captured
      {sfea = sfea, witness = witness,
       mode = b, extractor = extractor, fingerprint = fingerprint}
    val _ = checkpoint ()
  in result
  end

fun sfea_of_goal_in context b goal =
  sfea_of_goal_in_with_checkpoint (fn () => ()) context b goal

(* -------------------------------------------------------------------------
   Hashing features
   ------------------------------------------------------------------------- *)

fun fea_of_term b tm =
  mk_fast_set Int.compare (map hash_string (sfea_of_term b tm))

fun fea_of_term_mod x b tm =
  mk_fast_set Int.compare (map (hash_string_mod x) (sfea_of_term b tm))

fun fea_of_goal b g =
  mk_fast_set Int.compare (map hash_string (sfea_of_goal b g))

(* Direct selectors hold one immutable context throughout capture and do not
   need persistence witnesses or fingerprints.  They share the checkpointed
   extractor, specializing string concatenation and sets when no checkpoint
   is required. *)
fun sfea_strings_of_goal_in context b g =
  sfea_of_goal_using_impl (fn () => ()) String.concat
    (mk_fast_set String.compare)
    (dest_abs_using (Context.term_name_exists context)) b g

fun fea_of_goal_in context b g =
  mk_fast_set Int.compare (map hash_string
    (sfea_strings_of_goal_in context b g))

(* Feature inputs distinguish binder syntax even when goal_compare identifies
   alpha-equivalent goals. A cached result is valid only while all captured
   fresh-name answers still hold in the supplied context snapshot. *)
type feature_cache_entry = fea * (string * bool) list
val goalsubfea_cache = Sref.new (dempty String.compare :
  (string, feature_cache_entry) Redblackmap.dict)
val goalcfea_cache = Sref.new (dempty String.compare :
  (string, feature_cache_entry) Redblackmap.dict)
fun clean_goalsubfea_cache () =
  Sref.update goalsubfea_cache (fn _ => dempty String.compare)
fun clean_goalcfea_cache () =
  Sref.update goalcfea_cache (fn _ => dempty String.compare)

fun cached_features_in context cache mode goal =
  let
    val key = #input (feature_variant_input mode goal)
    fun compute () =
      let
        val captured = sfea_of_goal_in context mode goal
        val features = mk_fast_set Int.compare
          (map hash_string (captured_sfea captured))
        val entry = (features, captured_witness captured)
        val _ = Sref.update cache (fn table => dadd key entry table)
      in entry end
  in
    case (SOME (dfind key (Sref.value cache)) handle NotFound => NONE) of
      SOME (entry as (_, witness)) =>
        if witness_valid_in context witness then entry else compute ()
    | NONE => compute ()
  end

fun fea_of_goal_cached_in context b g =
  if b then cached_features_in context goalsubfea_cache true g
  else cached_features_in context goalcfea_cache false g

fun fea_of_goal_cached b g =
  #1 (fea_of_goal_cached_in (Context.snapshot ()) b g)


(* ------------------------------------------------------------------------
   TFIDF: weight of symbols (power of 6 comes from the neareset neighbor
   distance)
   ------------------------------------------------------------------------ *)

fun weight_tfidf symsl =
  let
    val syms      = List.concat symsl
    val dict      = count_dict (dempty Int.compare) syms
    val n         = Real.fromInt (length symsl)
    fun f (fea,freq) = Math.pow (Math.ln n - Math.ln (Real.fromInt freq), 6.0)
  in
    dmap f dict
  end

fun learn_tfidf feavl = weight_tfidf (map snd feavl)

fun learn_tfidf_symfreq n symres symfreq =
  let
    fun g x = dfind x symfreq handle NotFound => 0
    val symresfreq = map_assoc g symres
    val nr = Real.fromInt n
    fun f freq = Math.pow (Math.ln nr - Math.ln (Real.fromInt freq), 6.0)
  in
    dnew Int.compare (map_snd f symresfreq)
  end

fun learn_tfidf_symfreq_nofilter n symfreq =
  let
    fun g x = dfind x symfreq handle NotFound => 0
    val nr = Real.fromInt n
    fun f (_,freq) = Math.pow (Math.ln nr - Math.ln (Real.fromInt freq), 6.0)
  in
    dmap f symfreq
  end




end (* struct *)
