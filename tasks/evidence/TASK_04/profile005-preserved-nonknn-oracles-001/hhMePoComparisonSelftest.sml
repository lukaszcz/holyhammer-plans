(* Call hhMePoComparisonSelftest.run () from the directory selftest.
   These are the original recursive algorithms, not the optimized helpers.
   In particular, symbol identity here is the literal Thy ^ "$" ^ Tyop.
   No scorer, private MePo API, clock or external fixture is involved. *)
structure hhMePoComparisonSelftest : sig
  val run : unit -> unit
end =
struct

fun check label truth =
  (testutils.tprint ("MePo comparison: " ^ label);
   if truth then testutils.OK () else raise Fail label)

fun symbol ty =
  let val {Thy, Tyop, Args} = Type.dest_thy_type ty
  in (Thy ^ "$" ^ Tyop, Args) end

fun original_eq (pattern, instance) =
  if Type.is_vartype pattern then Type.is_vartype instance
  else if Type.is_type pattern andalso Type.is_type instance then
    let
      val (name, patterns) = symbol pattern
      val (name', instances) = symbol instance
    in name = name' andalso original_eqs (patterns, instances) end
  else false
and original_eqs ([], []) = true
  | original_eqs (p :: ps, i :: is) =
      original_eq (p, i) andalso original_eqs (ps, is)
  | original_eqs _ = false

fun original_match (pattern, instance) =
  if Type.is_vartype pattern then true
  else if Type.is_type pattern andalso Type.is_type instance then
    let
      val (name, patterns) = symbol pattern
      val (name', instances) = symbol instance
    in name = name' andalso original_matches (patterns, instances) end
  else false
and original_matches (_, []) = true
  | original_matches ([], _ :: _) = false
  | original_matches (p :: ps, i :: is) =
      original_match (p, i) andalso original_matches (ps, is)

fun original_compare (left, right) =
  if Type.is_vartype left then
    if Type.is_vartype right then EQUAL else LESS
  else if Type.is_vartype right then GREATER
  else
    let
      val (name, args) = symbol left
      val (name', args') = symbol right
    in
      case String.compare (name, name') of
          EQUAL => List.collate original_compare (args, args')
        | order => order
    end

fun original_ptype_eq ((n, ps), (m, is)) =
  n = m andalso original_eqs (ps, is)
fun original_match_ptype ((_, ps), (_, is)) = original_matches (ps, is)
fun original_ptype_compare ((n, ps), (m, qs)) =
  case List.collate original_compare (ps, qs) of
      EQUAL => Int.compare (n, m)
    | order => order

fun all_pairs predicate xs =
  List.all (fn x => List.all (fn y => predicate (x, y)) xs) xs

fun matrix label types =
  let
    val _ = check (label ^ " recursive equality oracle")
      (all_pairs (fn (p, i) =>
        hhMePo.ptype_eq ((0, [p]), (0, [i])) = original_eq (p, i))
        types)
    val _ = check (label ^ " recursive matching oracle")
      (all_pairs (fn pair =>
        hhMePo.match_patternT pair = original_match pair) types)
    val suffix = List.drop (types, 2)
    val lists = [[], [hd types], types, List.rev types,
      List.take (types, 2), List.take (types, 3), suffix, suffix,
      hd types :: suffix, List.nth (types, 1) :: suffix,
      map (fn ty => ty) suffix] @ map (fn ty => [ty]) types
    val ptypes = List.concat (map (fn ps => [(0, ps), (3, ps)]) lists)
    val _ = check (label ^ " ptype equality/order and list lengths")
      (all_pairs (fn pair =>
        hhMePo.ptype_eq pair = original_ptype_eq pair) ptypes)
    val _ = check (label ^ " ptype matching/order and instance prefixes")
      (all_pairs (fn pair =>
        hhMePo.match_ptype pair = original_match_ptype pair) ptypes)
  in () end

(* Independent order calculation, used only to describe equality constants'
   ptypes: equality at type t has order order(t) + 1 and arguments [t]. *)
fun type_order ty =
  if Type.is_vartype ty then 0
  else
    case Type.dest_thy_type ty of
        {Thy = "min", Tyop = "fun", Args = [domain, range]} =>
          Int.max (type_order domain + 1, type_order range)
      | {Args, ...} =>
          foldl (fn (arg, n) => Int.max (type_order arg, n)) 0 Args

fun eq_term ty =
  let val variable = Term.mk_var ("comparison_argument", ty)
  in boolSyntax.mk_eq (variable, variable) end

(* Sorted descending, with comparator-equal patterns coalesced. This list
   implementation deliberately does not use MePo or a Redblackmap. *)
fun insert_count (key, []) = [(key, 1)]
  | insert_count (key, (other, count) :: rest) =
      (case original_ptype_compare (key, other) of
          GREATER => (key, 1) :: (other, count) :: rest
        | EQUAL => (other, count + 1) :: rest
        | LESS => (other, count) :: insert_count (key, rest))

fun equality_entries table =
  List.mapPartial (fn ((name, ptype), count) =>
    if name = "min$=" then SOME (ptype, count) else NONE)
    (hhMePo.frequency_entries table)

fun same_entries (left, right) =
  ListPair.allEq (fn ((p, n), (q, m)) =>
    original_ptype_eq (p, q) andalso n = m) (left, right)

fun frequencies label types =
  let
    val high = Type.--> (Type.--> (Type.bool, Type.bool), Type.bool)
    (* A free variable may have the same spelling as a qualified constant.
       These two entries exercise the []-before-[t] list comparison and the
       order tie-breaker, including a high order with an empty pattern list. *)
    val free_types = [Type.bool, high]
    val terms = map eq_term types @
      map (fn ty => Term.mk_var ("min$=", ty)) free_types
    val keys = map (fn ty => (type_order ty + 1, [ty])) types @
      map (fn ty => (type_order ty, [])) free_types
    val expected = foldl insert_count [] keys
    val queries = keys @ [(99, []), (0, [Type.mk_vartype "'query"])]
    fun test terms =
      let
        val table = hhMePo.count_fact_consts
          (map (fn tm => ("MePoComparisonOwner", tm)) terms)
        val actual = equality_entries table
        fun query oracle public query =
          let val expected_count = foldl (fn ((key, n), total) =>
                if oracle (query, key) then total + n else total) 0 expected
          in hhMePo.pconst_freq public table ("min$=", query) =
             expected_count end
      in
        same_entries (actual, expected) andalso
        List.all (query original_ptype_eq hhMePo.ptype_eq) queries andalso
        List.all (query original_match_ptype hhMePo.match_ptype) queries
      end
    val _ = check (label ^ " frequency order/coalescing/query oracle")
      (test terms andalso test (List.rev terms))
  in () end

(* The public counter deliberately retains persistent updates, independently
   of construction's mutable per-shard accumulator. Compare complete lists
   with ML equality, NOT same_entries: comparator-equal ptypes can retain
   different variable names, and the last representative must survive both
   freezing and the joined shard merge. Keep the oracle and contexts alive
   across later constructions to detect accidental mutable state sharing. *)
fun construction_frequencies types =
  let
    val alpha = Type.mk_vartype "'construction_alpha"
    val beta = Type.mk_vartype "'construction_beta"
    val alpha_fun = Type.--> (alpha, alpha)
    val beta_fun = Type.--> (beta, beta)
    val owner = "MePoConstructionOwner"
    val owners = [owner, "MePoConstructionOther", "MePo$Construction!Owner"]
    val variable = Term.mk_var ("construction_bound_and_free", Type.bool)
    val function = Term.mk_var ("construction_free_function",
      Type.--> (Type.bool, Type.bool))
    val application = Term.mk_comb (function, variable)
    val body = boolSyntax.mk_conj
      (boolSyntax.mk_eq (application, application),
       boolSyntax.mk_eq (variable, boolSyntax.T))
    (* The same variable is bound inside the head abstraction but free in
       its argument and in the second conjunct; do not beta-reduce. *)
    val nested = boolSyntax.mk_conj
      (Term.mk_comb (Term.mk_abs (variable, body), variable),
       boolSyntax.mk_eq (variable, boolSyntax.T))
    val repeated = boolSyntax.mk_conj
      (boolSyntax.mk_eq (boolSyntax.T, boolSyntax.T),
       boolSyntax.mk_eq (boolSyntax.T, boolSyntax.T))
    (* A free spelling can collide with the synthetic owning-theory key. *)
    val pseudo_free = Term.mk_var
      (hhMePo.pseudo_theory_name owner, Type.bool)
    val terms = [repeated, nested, pseudo_free,
      Term.mk_var ("min$=", Type.bool),
      Term.mk_var ("min$=", Type.--> (Type.bool, Type.bool)),
      eq_term alpha, eq_term beta, eq_term alpha_fun, eq_term beta_fun] @
      map eq_term types
    val raw = Portable.mapi (fn i => fn tm =>
      (List.nth (owners, i mod length owners), tm)) terms
    (* Distinct comparator-equal variable names make EVERY shard's final
       representative different, independently of the CPU/shard count. *)
    val joined = List.tabulate (321, fn i =>
      (List.nth (owners, i mod length owners),
       boolSyntax.mk_conj
         (nested, boolSyntax.mk_conj (repeated,
           eq_term (let val ty = Type.mk_vartype
             ("'joined_" ^ Int.toString i) in Type.--> (ty, ty) end)))))
    fun construct (label, raw) =
      let
        val oracle = hhMePo.count_fact_consts raw
        val expected = hhMePo.frequency_entries oracle
        val facts = Portable.mapi (fn i => fn (thy, tm) =>
          {thmid = "construction_" ^ Int.toString i, theory = thy,
           concl = tm, stature = hhStature.empty_stature}) raw
        val context = hhMePo.make_context
          {current_theory = owner, facts = facts}
        val _ = check (label ^ " exact construction frequency entries")
          (hhMePo.context_frequency_entries context = expected)
      in (context, oracle, expected) end
    val _ = check "construction fixture has distinct comparator-equal keys"
      (alpha_fun <> beta_fun andalso
       original_ptype_compare
         ((2, [alpha_fun]), (2, [beta_fun])) = EQUAL)
    val small = map construct
      [("empty", []), ("singleton repeated occurrences", [(owner, repeated)]),
       ("nested/free/bound/pseudo/type keys", raw),
       ("reversed representative order", List.rev raw)]
    val _ = check "construction fixture enters sharded construction"
      (length joined >= 256)
    (* One-CPU callers still exercise the exact serial construction oracle. *)
    val large = map construct
      [("joined shards", joined), ("reversed joined shards", List.rev joined)]
    val _ = check "construction contexts and persistent oracles stay frozen"
      (List.all (fn (context, oracle, expected) =>
        hhMePo.context_frequency_entries context = expected andalso
        hhMePo.frequency_entries oracle = expected) (small @ large))
  in () end

fun run () =
  let
    val saved = Context.snapshot ()
    val initial_theory = Theory.current_theory ()
    val epoch_theory = "hhMePoComparisonEpoch"
    val epoch_name = {Thy = epoch_theory, Tyop = "epoch_box"}
    val initial_arity = Type.op_arity epoch_name
    val alpha = Type.mk_vartype "'comparison_alpha"
    val beta = Type.mk_vartype "'comparison_beta"
    val bool = Type.bool
    val ind = Type.ind
    fun arrow a b = Type.--> (a, b)
    val builtins = [alpha, beta, bool, ind,
      arrow alpha alpha, arrow alpha beta, arrow bool ind,
      arrow (arrow bool ind) (arrow alpha bool)]
    fun exercise () =
      let
        val _ = matrix "original context" builtins
        val _ = frequencies "original context" builtins
        val suffix = [bool, arrow alpha bool, ind]
        val left = alpha :: suffix
        val right = beta :: suffix
        val copy = map (fn ty => ty) left
        val _ = check "shared lists and tails are present in the fixture"
          (PolyML.pointerEq (left, left) andalso
           PolyML.pointerEq (tl left, tl right) andalso
           not (PolyML.pointerEq (left, right)) andalso
           not (PolyML.pointerEq (left, copy)))
        val _ = check "shared suffix retains wildcard equality and matching"
          (hhMePo.ptype_eq ((1, left), (1, right)) andalso
           hhMePo.ptype_eq ((1, left), (1, copy)) andalso
           hhMePo.match_ptype ((1, left), (9, right)))
        val _ = check "shared whole list still checks order for equality"
          (not (hhMePo.ptype_eq ((1, left), (2, left))) andalso
           hhMePo.match_ptype ((1, left), (2, left)))
        val _ = check "shared tail never skips an unequal leading pattern"
          (not (hhMePo.ptype_eq ((0, bool :: suffix),
                                 (0, ind :: suffix))) andalso
           not (hhMePo.match_ptype ((0, bool :: suffix),
                                    (0, ind :: suffix))))
        val _ = check "variables are wildcards, not named substitutions"
          (hhMePo.ptype_eq ((0, [alpha]), (0, [beta])) andalso
           hhMePo.match_patternT (arrow alpha alpha, arrow bool ind) andalso
           not (hhMePo.match_patternT (bool, alpha)))
        val _ = check "exhausted instances match only the checked prefix"
          (hhMePo.match_ptype ((7, [bool, ind]), (0, [])) andalso
           hhMePo.match_ptype ((7, [bool, ind]), (0, [bool])) andalso
           not (hhMePo.match_ptype ((0, [bool]), (0, [bool, ind]))) andalso
           not (hhMePo.match_ptype ((0, [bool, ind]), (0, [ind]))))
        val _ = Feedback.quiet_messages Theory.new_theory epoch_theory
        val _ = Theory.new_type ("epoch_box", 1)
        fun box ty = Type.mk_thy_type
          {Thy = epoch_theory, Tyop = "epoch_box", Args = [ty]}
        val old_box = box bool
        val copied_box = box bool
        val _ = check "same pointer and separately allocated equal types"
          (PolyML.pointerEq (old_box, old_box) andalso
           not (PolyML.pointerEq (old_box, copied_box)) andalso
           hhMePo.ptype_eq ((2, [old_box]), (2, [old_box])) andalso
           hhMePo.ptype_eq ((2, [old_box]), (2, [copied_box])) andalso
           hhMePo.match_patternT (old_box, old_box) andalso
           hhMePo.match_patternT (old_box, copied_box))

        (* Theory.new_theory requires an identifier. Kernel type declarations
           permit '$' and '!' in their qualified names, so use that existing
           API for the literal-spelling edge cases, inside the saved context.
           '!' sorts BEFORE the virtual '$' delimiter; comparing Thy pairs
           lexicographically would therefore give the wrong order here. *)
        val prefix = "hhMePoCmp"
        fun mint thy name arity =
          Type.prim_new_type {Thy = thy, Tyop = name} arity
        fun ty thy name args =
          Type.mk_thy_type {Thy = thy, Tyop = name, Args = args}
        val declarations =
          [(prefix, "x", 0), (prefix, "xa", 0),
           (prefix ^ "!", "x", 0), (prefix ^ "A", "x", 0),
           (prefix, "$a", 0), (prefix ^ "$", "a", 0),
           (prefix, "$$arity", 0), (prefix ^ "$", "$arity", 1),
           (prefix ^ "$$", "arity", 2)]
        val _ = List.app (fn (thy, name, arity) => mint thy name arity)
          declarations
        val x = ty prefix "x" []
        val xa = ty prefix "xa" []
        val bang = ty (prefix ^ "!") "x" []
        val extended = ty (prefix ^ "A") "x" []
        val collision = ty prefix "$a" []
        val collision' = ty (prefix ^ "$") "a" []
        val zero = ty prefix "$$arity" []
        fun one arg = ty (prefix ^ "$") "$arity" [arg]
        fun two a b = ty (prefix ^ "$$") "arity" [a, b]
        val leaves = [x, xa, bang, extended, collision, collision']
        val shared_args = [bool, ind]
        fun shared_two () = Type.mk_thy_type
          {Thy = prefix ^ "$$", Tyop = "arity", Args = shared_args}
        val shared_type = shared_two ()
        val shared_type' = shared_two ()
        val _ = check "distinct type objects share their argument list"
          (not (PolyML.pointerEq (shared_type, shared_type')) andalso
           PolyML.pointerEq (#Args (Type.dest_thy_type shared_type),
                             #Args (Type.dest_thy_type shared_type')))
        val types = builtins @ leaves @
          [old_box, copied_box, box alpha, box (box bool),
           shared_type, shared_type',
           zero, one bool, one alpha, two bool ind, two alpha alpha,
           two (one bool) (arrow alpha (box ind))]
        val active = Context.snapshot ()
        val _ = check "literal symbols and deliberate delimiter collision"
          (map (#1 o symbol) leaves =
             ["hhMePoCmp$x", "hhMePoCmp$xa", "hhMePoCmp!$x",
              "hhMePoCmpA$x", "hhMePoCmp$$a", "hhMePoCmp$$a"] andalso
           not (collision = collision') andalso
           hhMePo.ptype_eq ((0, [collision]), (0, [collision'])) andalso
           hhMePo.match_patternT (collision, collision'))
        val literal_table = hhMePo.count_fact_consts
          (map (fn t => ("MePoComparisonOwner", eq_term t)) leaves)
        val literal_entries = map (fn ((order, args), count) =>
          (order, #1 (symbol (hd args)), count))
          (equality_entries literal_table)
        val _ = check "literal frequency ordering (not pair ordering)"
          (literal_entries =
            [(1, "hhMePoCmpA$x", 1), (1, "hhMePoCmp$xa", 1),
             (1, "hhMePoCmp$x", 1), (1, "hhMePoCmp$$a", 2),
             (1, "hhMePoCmp!$x", 1)])
        val _ = check "nested exhausted-instance semantics"
          (hhMePo.match_patternT (two bool ind, one bool) andalso
           hhMePo.match_patternT (one bool, zero) andalso
           not (hhMePo.match_patternT (zero, one bool)) andalso
           not (hhMePo.match_patternT (two ind bool, one bool)))
        val _ = matrix "new theory/custom symbols/nested types" types
        val _ = frequencies "new theory/custom symbols/nested types"
          (types @ [old_box, collision, beta])
        val _ = construction_frequencies types

        (* Restore, mint the SAME spelling at a different arity, then restore
           the first branch. No stale-type pretty-printing is used: original
           MePo intentionally compares the undecorated literal spelling. *)
        val _ = Context.restore saved
        val _ = matrix "restored context with retained type objects"
          (builtins @ [old_box, copied_box])
        val _ = check "captured frequency table survives context restore"
          (map (fn ((order, args), count) =>
             (order, #1 (symbol (hd args)), count))
             (equality_entries literal_table) = literal_entries)
        val _ = Feedback.quiet_messages Theory.new_theory epoch_theory
        val _ = Theory.new_type ("epoch_box", 0)
        val new_box = Type.mk_thy_type
          {Thy = epoch_theory, Tyop = "epoch_box", Args = []}
        val _ = check "new epoch does not confuse old/new argument lists"
          (not (hhMePo.ptype_eq ((0, [old_box]), (0, [new_box]))) andalso
           hhMePo.match_patternT (old_box, new_box) andalso
           not (hhMePo.match_patternT (new_box, old_box)))
        val _ = matrix "reminted theory epoch" (builtins @ [old_box, new_box])
        val _ = Context.restore active
        val restored_box = box bool
        val _ = check "restored signature and fresh reconstruction"
          (Type.op_arity epoch_name = SOME 1 andalso
           hhMePo.ptype_eq ((0, [restored_box]), (0, [old_box])) andalso
           hhMePo.match_patternT (restored_box, copied_box))
        val _ = matrix "restored first theory epoch"
          (builtins @ [old_box, restored_box, new_box])
        val _ = frequencies "restored first theory epoch" types
      in () end
    (* Interactive theory switching avoids implicit exports/sealing. Both the
       flag and the complete context are restored even on assertion failure. *)
    val result = Exn.capture
      (Lib.with_flag (Globals.interactive, true) exercise) ()
    val restored = Exn.capture Context.restore saved
    val _ = Exn.release result
    val _ = Exn.release restored
    val _ = check "caller theory and type signature restored"
      (Theory.current_theory () = initial_theory andalso
       Type.op_arity epoch_name = initial_arity)
  in () end

end
