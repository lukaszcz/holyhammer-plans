(* Pure semantic fixtures: no theorem construction, DB access, ATP, files,
   clocks or dependency expansion.  Literal answers are independent of both
   scorers.  The mathematical scorer is a score oracle, NOT an independent
   iteration oracle: it deliberately shares rank_with with the compiled path.
   The caller supplies its usual curried assertion callback. *)
structure hhMePoSelftest : sig
  val run : (string -> bool -> unit) -> unit
end =
struct

fun run expect =
let
  open HolKernel boolSyntax
  val f = hhMePo.default_fudge
  val plain : hhStature.stature = {simp = false, local_ = false}
  val simp : hhStature.stature = {simp = true, local_ = false}
  val local_st : hhStature.stature = {simp = false, local_ = true}
  val both : hhStature.stature = {simp = true, local_ = true}
  val b = Type.bool
  val a = Type.mk_vartype "'mepo_a"
  val p = mk_var ("p", b)
  val q = mk_var ("q", b)
  val r = mk_var ("r", b)
  val pp : hhMePo.pconst = ("p", (0, []))
  val pq : hhMePo.pconst = ("q", (0, []))
  val abs_pc : hhMePo.pconst = ("%abs", (1, []))
  val thy_pc : hhMePo.pconst = ("%thy%Far", (0, []))

  fun check name truth = expect ("MePo: " ^ name) truth
  fun equal name expected actual = check name (expected = actual)
  fun near name expected actual =
    check name (Real.isFinite actual andalso
      Real.abs (actual - expected) <=
        1.0E~10 * Real.max (1.0, Real.abs expected))
  fun table entries = foldl
    (fn (pc, acc) => hhMePo.add_pconst_to_table pc acc)
    (hhMePo.empty_pconst_table ()) entries
  val empty = table []
  fun features thy tm = hhMePo.pconsts_in_term thy tm
  fun goal_table tm = hhMePo.add_pconsts_in_term "Goal" tm empty
  fun same_pc ((n, t), (n', t')) = n = n' andalso hhMePo.ptype_eq (t, t')
  fun has pc pcs = List.exists (fn pc' => same_pc (pc, pc')) pcs
  fun fact id thy tm st : hhMePo.captured_fact =
    {thmid = id, theory = thy, concl = tm, stature = st}
  fun context current facts = hhMePo.make_context_from_captured
    {current_theory = current, facts = facts}
  fun rank name ctx goal limit expected =
    let
      val compiled = hhMePo.mepo_rank ctx goal limit
      val mathematical = hhMePo.mepo_rank_with_fudge f ctx goal limit
    in
      equal (name ^ " compiled literal [" ^
        String.concatWith "," compiled ^ "]") expected compiled;
      equal (name ^ " mathematical literal") expected mathematical;
      equal (name ^ " scorer agreement") mathematical compiled
    end
  fun score st freq rel chained pcs =
    hhMePo.fact_weight f st freq rel chained pcs
  fun conj [] = T
    | conj [tm] = tm
    | conj (tm :: tms) = mk_conj (tm, conj tms)

  (* ln-based values below are hand calculations, not calls to another MePo
     scoring function.  The low/high frequency branches meet at frequency 100.
     Relevant weights ignore order; irrelevant weights scale by 1.05^(o-1). *)
  val _ = near "relevant f=1" 3.8853900817779268
    (hhMePo.rel_weight_for 0 1)
  val _ = near "relevant f=3, order ignored" 2.4426950408889634
    (hhMePo.rel_weight_for 7 3)
  val _ = near "irrelevant order zero" 0.14334761698284815
    (hhMePo.irrel_weight_for f 0 1)
  val _ = near "irrelevant order one" 0.15051499783199057
    (hhMePo.irrel_weight_for f 1 1)
  val _ = near "irrelevant order two" 0.15804074772359011
    (hhMePo.irrel_weight_for f 2 1)
  val _ = near "irrelevant branch boundary" 1.0
    (hhMePo.irrel_weight_for f 1 100)
  val _ = near "irrelevant high frequency branch" 0.96076709597206178
    (hhMePo.irrel_weight_for f 1 200)

  (* Raw occurrence counts retain conjunctions and repeated variables, whereas
     the score's feature set has one p, one q, and the owning theory. *)
  val raw_term = mk_conj (p, mk_conj (p, q))
  val freq = hhMePo.count_fact_consts [("Far", raw_term)]
  fun freq_of pc = hhMePo.pconst_freq hhMePo.match_ptype freq pc
  val _ = equal "raw p multiplicity" 2 (freq_of pp)
  val _ = equal "raw q multiplicity" 1 (freq_of pq)
  val _ = equal "raw logical multiplicity" 2
    (freq_of ("bool$/\\", (1, [])))
  val _ = equal "owning theory counted once" 1 (freq_of thy_pc)
  val _ = equal "raw table has exactly four entries" 4
    (length (hhMePo.frequency_entries freq))
  val raw_features = features "Far" raw_term
  val _ = check "logical features stripped and repeated features deduplicated"
    (length raw_features = 3 andalso
     List.all (fn pc => has pc raw_features) [pp, pq, thy_pc])
  val _ = near "local relevant multiplier" 4.2307176798805122
    (hhMePo.rel_pconst_weight f freq pp)
  val _ = near "local irrelevant multiplier" 0.21502142547427225
    (hhMePo.irrel_pconst_weight f freq empty pq)
  val _ = near "abstraction relevant override" 0.5
    (hhMePo.rel_pconst_weight f freq abs_pc)
  val _ = near "abstraction irrelevant override" 2.0
    (hhMePo.irrel_pconst_weight f freq (table [abs_pc]) abs_pc)
  val _ = near "theory relevant override" 0.5
    (hhMePo.rel_pconst_weight f freq thy_pc)
  val _ = near "theory irrelevant override, not chained" 0.25
    (hhMePo.irrel_pconst_weight f freq (table [thy_pc]) thy_pc)
  val _ = near "plain R/(R+I)" 0.95163426814333663
    (score plain freq (table [pp]) empty [pp, pq])
  val _ = near "simp subtracts .15 from denominator" 0.98486373965466845
    (score simp freq (table [pp]) empty [pp, pq])
  val _ = near "local subtracts .55, score is not clamped" 1.0859858849544859
    (score local_st freq (table [pp]) empty [pp, pq])
  val _ = near "simp wins over local, bonuses do not add" 0.98486373965466845
    (score both freq (table [pp]) empty [pp, pq])
  val _ = near "chained irrelevant feature has quarter penalty"
    0.98745344972094184
    (score plain freq (table [pp]) (table [pq]) [pp, pq])
  val _ = near "pseudo penalties participate in denominator"
    0.6528162294455196
    (score plain freq (table [pp]) empty [pp, abs_pc, thy_pc])
  val _ = near "no relevant feature defeats bonus" 0.0
    (score local_st freq empty empty [pp])
  val _ = near "odd-only facts have zero score" 0.0
    (score local_st freq (table [abs_pc, thy_pc]) empty [abs_pc, thy_pc])
  val _ = near "nonfinite relevant weight becomes zero score" 0.0
    (score plain (hhMePo.count_fact_consts []) (table [pp]) empty [pp])
  val _ = rank "raw scoring context"
    (context "Goal" [fact "raw" "Far" raw_term plain]) ([], p) 1 ["raw"]
  val bonus_ctx = context "Goal"
    [fact "plain" "Far" raw_term plain,
     fact "simp" "Far" raw_term simp,
     fact "local" "Far" raw_term local_st,
     fact "both" "Far" raw_term both]
  (* Listsort merges newer runs on the left: after the local-score split,
     the older 'both' tie follows 'simp'. Sorting is NOT globally stable. *)
  val _ = rank "bonus precedence" bonus_ctx ([], p) 4
    ["local", "simp", "both", "plain"]
  val _ = rank "assumptions join relevance" bonus_ctx ([q], p) 4
    ["local", "simp", "both", "plain"]

  (* ARB supplies genuine polymorphic constant instances without inventing
     theorem values.  Generic -> bool matches; bool -> generic does not.
     Relevant frequency uses the former direction, irrelevant the reverse. *)
  fun arb ty = mk_thy_const {Thy = "bool", Name = "ARB", Ty = ty}
  val arb_a = arb a
  val arb_b = arb b
  val fn_ty = Type.mk_type ("fun", [b, b])
  val arb_fn = arb fn_ty
  val ga : hhMePo.pconst = ("bool$ARB", (0, [a]))
  val gb : hhMePo.pconst = ("bool$ARB", (0, [b]))
  val gf : hhMePo.pconst = ("bool$ARB", (1, [fn_ty]))
  val poly_freq = hhMePo.count_fact_consts
    [("Poly", mk_eq (arb_a, arb_a)), ("Poly", mk_eq (arb_b, arb_b))]
  fun reverse_match (x, y) = hhMePo.match_ptype (y, x)
  val _ = check "typed matching is directional"
    (hhMePo.match_ptype (#2 ga, #2 gb) andalso
     not (hhMePo.match_ptype (#2 gb, #2 ga)))
  val _ = check "matching ignores order and permits exhausted instances"
    (hhMePo.match_ptype ((7, [b]), (0, [])) andalso
     not (hhMePo.match_ptype ((0, []), (7, [b]))))
  val _ = equal "generic relevant frequency" 4
    (hhMePo.pconst_freq hhMePo.match_ptype poly_freq ga)
  val _ = equal "concrete relevant frequency" 2
    (hhMePo.pconst_freq hhMePo.match_ptype poly_freq gb)
  val _ = equal "generic irrelevant reverse frequency" 2
    (hhMePo.pconst_freq reverse_match poly_freq ga)
  val _ = equal "concrete irrelevant reverse frequency" 4
    (hhMePo.pconst_freq reverse_match poly_freq gb)
  val _ = near "global generic relevant weight" 2.2426698691192239
    (hhMePo.rel_pconst_weight f poly_freq ga)
  val _ = near "global concrete relevant weight" 2.8204784532536746
    (hhMePo.rel_pconst_weight f poly_freq gb)
  val _ = near "global generic irrelevant weight" 0.22720059748555352
    (hhMePo.irrel_pconst_weight f poly_freq empty ga)
  val _ = near "global concrete irrelevant weight" 0.33284285920762796
    (hhMePo.irrel_pconst_weight f poly_freq empty gb)
  val _ = near "generic fact relevant to concrete goal" 1.0
    (score plain poly_freq (table [gb]) empty [ga])
  val _ = near "reverse-only match is neutral, not relevant" 0.0
    (score plain poly_freq (table [ga]) empty [gb])
  val _ = near "neutral instance is not an irrelevant penalty" 1.0
    (score plain freq (table [pp, ga]) empty [pp, gb])
  val _ = near "relevant generic shadows irrelevant concrete sibling" 1.0
    (score plain poly_freq (table [gb]) empty [ga, gf])
  val _ = rank "generic fact concrete goal"
    (context "Goal" [fact "generic" "Poly" (mk_eq (arb_a, arb_a)) plain])
    ([], arb_b) 1 ["generic"]
  val _ = rank "concrete fact generic goal remains neutral"
    (context "Goal" [fact "concrete" "Poly" arb_b plain])
    ([], mk_eq (arb_a, arb_a)) 1 []
  val shadow_term = mk_conj
    (mk_eq (arb_a, arb_a), mk_eq (arb_fn, arb_fn))
  val shadow_ctx = context "Goal" [fact "shadow" "Poly" shadow_term plain]
  val _ = rank "typed shadow indices" shadow_ctx ([], arb_b) 1 ["shadow"]

  (* A typed feature is added under an ALREADY PRESENT name.  Initially ARB
     bool is neutral, and the target has only relevant theory pseudo-features,
     hence zero.  The seed adds the concrete instance and dirties the target.
     A function instance remains neutral even after that change. *)
  val typed_ctx = context "Here"
    [fact "target" "Here" arb_b plain,
     fact "still-neutral" "Here" (mk_eq (arb_fn, arb_fn)) plain,
     fact "seed" "Here" (mk_conj (p, arb_b)) plain]
  val typed_goal = ([], mk_conj (p, mk_eq (arb_a, arb_a)))
  val _ = rank "typed dirty reconsideration" typed_ctx typed_goal 3
    ["seed", "target"]
  val _ = rank "typed dirty capacity one" typed_ctx typed_goal 1 ["seed"]

  (* Distinct owning theories prevent accidental pseudo-theory relevance.
     Each bridge initially scores zero until its predecessor is accepted. *)
  val chain_ctx = context "Goal"
    [fact "tail" "Tail" r plain,
     fact "bridge" "Bridge" (mk_conj (q, r)) plain,
     fact "seed" "Seed" (mk_conj (p, q)) plain]
  (* A later context uses the same typed name with different feature IDs.
     Numbered-map/name-index construction must not mutate earlier contexts. *)
  val other_typed_ctx = context "Other"
    [fact "different" "Other" (mk_eq (arb Type.ind, arb Type.ind)) plain,
     fact "generic" "Other" shadow_term plain]
  (* Accepting the generic fact adds its generic instance; the concrete
     ind fact then becomes relevant on the following iteration. *)
  val _ = rank "independent typed name-index construction" other_typed_ctx
    ([], arb_b) 2 ["generic", "different"]
  val _ = rank "typed shadow indices stay frozen" shadow_ctx
    ([], arb_b) 1 ["shadow"]
  val _ = rank "typed dirty indices stay frozen" typed_ctx typed_goal 3
    ["seed", "target"]
  val _ = rank "iterative dirty chain" chain_ctx ([], p) 3
    ["seed", "bridge", "tail"]
  val _ = rank "iterative chain truncation" chain_ctx ([], p) 2
    ["seed", "bridge"]

  (* Single-candidate scores force threshold descent.  With n fresh boolean
     variables, R=1.5*(1+2/ln 2), I=n*1.5*ln 2/(1.05*ln 100)+.25.
     Defaults try .45, .225, .1125, .05625, then stop descending. *)
  fun descent n expected_score expected_rank =
    let
      val tm = conj (p :: List.tabulate (n,
        fn i => mk_var ("irrelevant" ^ Int.toString i, b)))
      val counts = hhMePo.count_fact_consts [("Far", tm)]
      val name = "threshold descent " ^ Int.toString n
      val ctx = context "Goal" [fact "wide" "Far" tm plain]
    in
      near (name ^ " score") expected_score
        (score plain counts (goal_table p) empty (features "Far" tm));
      rank name ctx ([], p) 1 expected_rank
    end
  val _ = descent 40 0.39703713431331983 ["wide"]
  val _ = descent 300 0.082568893576907249 ["wide"]
  val _ = descent 1000 0.026359556866190428 []

  (* A single equal-score sort run keeps the scanner's reversed input order.
     Cross-run ties use Listsort's actual merge order, not a lexical key.
     Raw occurrence
     multiplicity affects frequency but NOT the number of scoring features. *)
  val tie_ctx = context "Goal"
    [fact "a" "Far" p plain, fact "b" "Far" p plain,
     fact "c" "Far" p plain]
  val _ = rank "stable ties" tie_ctx ([], p) 3 ["c", "b", "a"]
  val _ = rank "ties at capacity" tie_ctx ([], p) 2 ["c", "b"]
  val repeated = conj (List.tabulate (100, fn _ => p))
  val repeat_ctx = context "Goal"
    [fact "repeated" "Far" repeated plain, fact "single" "Far" p plain]
  val repeat_freq = hhMePo.count_fact_consts [("Far", repeated), ("Far", p)]
  val _ = equal "101 raw occurrences" 101
    (hhMePo.pconst_freq hhMePo.match_ptype repeat_freq pp)
  val _ = near "deduplicated score with raw frequency" 0.8957748135646675
    (score plain repeat_freq (goal_table p) empty (features "Far" repeated))
  val _ = rank "raw multiplicity is not score multiplicity" repeat_ctx
    ([], p) 2 ["single", "repeated"]
  val dup_ctx = context "Goal"
    [fact "other" "Far" p plain, fact "dup" "Far" p plain,
     fact "dup" "Far" p plain]
  val _ = equal "captured duplicate IDs retained" ["other", "dup", "dup"]
    (hhMePo.context_thmids dup_ctx)
  val _ = rank "duplicates are not silently removed" dup_ctx ([], p) 2
    ["dup", "dup"]
  val restricted = hhMePo.restrict_context dup_ctx ["dup", "missing", "dup"]
  val _ = equal "restriction keeps source duplicates" ["dup", "dup"]
    (hhMePo.context_thmids restricted)
  val _ = rank "restricted context recompiles frequencies" restricted
    ([], p) 2 ["dup", "dup"]

  (* Independent iteration primitives: the first imperfect quota is ceil 11.5
     =12; with a quarter of capacity remaining it is ceil(11.5^.25)=2.
     Exactly .99999 is imperfect; only a STRICTLY larger score is perfect. *)
  val imperfect = List.tabulate (13, fn i => (i, 0.8))
  fun ids weighted = map (fn (id, _) => id) weighted
  val (first, later) = hhMePo.take_most_relevant f
    {max_facts = 100, remaining_max = 100, candidates = imperfect}
  val _ = equal "initial imperfect quota" (List.tabulate (12, fn i => i))
    (ids first)
  val _ = equal "initial imperfect overflow" [12] (ids later)
  val (quarter, quarter_later) = hhMePo.take_most_relevant f
    {max_facts = 100, remaining_max = 25, candidates = imperfect}
  val _ = equal "decayed imperfect quota" [0, 1] (ids quarter)
  val _ = equal "decayed quota preserves overflow"
    (List.tabulate (11, fn i => i + 2)) (ids quarter_later)
  val boundary = List.tabulate (13, fn i => (i, 0.99999))
  val (perfect, boundary_later) = hhMePo.take_most_relevant f
    {max_facts = 100, remaining_max = 100,
     candidates = boundary @ [(99, 1.0)]}
  val _ = equal "perfect bypasses imperfect quota"
    (99 :: List.tabulate (12, fn i => i)) (ids perfect)
  val _ = equal "perfect threshold is strict" [12] (ids boundary_later)
  val (capped, capped_later) = hhMePo.take_most_relevant f
    {max_facts = 10, remaining_max = 1,
     candidates = [(0, 1.2), (1, 1.1), (2, 0.5)]}
  val _ = equal "remaining capacity caps perfects too" [0] (ids capped)
  val _ = equal "overflow perfects precede imperfects" [1, 2]
    (ids capped_later)
  val hopeless = [(0, ~0.1), (1, 0.0), (2, 0.0009), (3, 0.001), (4, 0.5)]
  val _ = equal "no early hopeless purge" [0, 1, 2, 3, 4]
    (ids (hhMePo.purge_hopeless f 4 hopeless))
  val _ = equal "hopeless cutoff includes equality" [3, 4]
    (ids (hhMePo.purge_hopeless f 5 hopeless))
  val _ = equal "purge happens at specified iteration only" [0, 1, 2, 3, 4]
    (ids (hhMePo.purge_hopeless f 6 hopeless))

  (* Exercise the same quotas through BOTH complete rankers.  Theory Here is
     relevant, so these perfect facts score exactly one; Far adds a .25
     penalty, making its p facts imperfect.  All ties are reverse input. *)
  fun numbered prefix n = List.tabulate (n,
    fn i => prefix ^ Int.toString i)
  val many_ids = numbered "imperfect" 14
  val many_ctx = context "Goal"
    (map (fn id => fact id "Far" p plain) many_ids)
  (* The first twelve are accepted in reverse order.  Overflow is scanned
     again, reversing the last two ties a second time. *)
  val _ = rank "imperfect overflow revisited" many_ctx ([], p) 14
    (List.tabulate (12, fn i => "imperfect" ^ Int.toString (13 - i)) @
     ["imperfect0", "imperfect1"])
  val perfect_ids = numbered "perfect" 14
  val perfect_ctx = context "Here"
    (map (fn id => fact id "Here" p plain) perfect_ids)
  val _ = rank "perfect quota bypass in ranker" perfect_ctx ([], p) 14
    (rev perfect_ids)

  (* Goal fallback uses only the current theory's captured terms. *)
  val fallback_ctx = context "Here"
    [fact "here-p" "Here" p plain, fact "away-r" "Away" r plain,
     fact "here-q" "Here" q plain]
  val _ = rank "constant-only goal fallback" fallback_ctx ([], T) 3
    ["here-q", "here-p"]
  val _ = rank "pseudo-only fallback cannot select a fact"
    (context "Here" [fact "truth" "Here" T local_st]) ([], T) 1 []
  val _ = rank "empty context" (context "Goal" []) ([], p) 10 []
  val _ = rank "zero capacity" tie_ctx ([], p) 0 []
  val _ = rank "negative capacity" tie_ctx ([], p) (~1) []

  (* Alternate direct immutable weights (no assumptions) and adjusted
     weights on the SAME context. T adds no ordinary feature, so literal
     answers are unchanged. Retain raw counts and source order too. *)
  fun warm_weights name ctx goal limit expected =
    let
      val counts = hhMePo.context_frequency_entries ctx
      val ids = hhMePo.context_thmids ctx
      val chained_goal = (T :: #1 goal, #2 goal)
      val _ = rank (name ^ " unchained") ctx goal limit expected
      val _ = rank (name ^ " chained") ctx chained_goal limit expected
      val _ = rank (name ^ " unchained again") ctx goal limit expected
    in
      equal (name ^ " counts frozen") counts
        (hhMePo.context_frequency_entries ctx);
      equal (name ^ " source order frozen") ids (hhMePo.context_thmids ctx)
    end
  val _ = warm_weights "warm tie weights" tie_ctx ([], p) 2 ["c", "b"]
  val _ = warm_weights "warm neutral significance" typed_ctx typed_goal 3
    ["seed", "target"]
  val _ = warm_weights "warm shadow weights" shadow_ctx ([], arb_b) 1
    ["shadow"]
  val _ = warm_weights "warm fallback weights" fallback_ctx ([], T) 3
    ["here-q", "here-p"]
  val _ = warm_weights "warm odd-only significance"
    (context "Here" [fact "truth" "Here" T local_st]) ([], T) 1 []

  (* Set specials are inserted from the supplied context in CONTEXT order,
     not the hard-coded wanted list's order.  At default index 45 they displace
     the bottom three ordinary facts.  Fake IDs need no theorem resolution. *)
  val ordinary_ids = numbered "ordinary" 50
  val ordinary = map (fn id => fact id "Goal" p plain) ordinary_ids
  val special_ids = ["boolTheory.IN_DEF", "pred_setTheory.GSPECIFICATION",
                     "pred_setTheory.SPECIFICATION"]
  val special_rows = map (fn id => fact id "Special" F plain) special_ids
  val ext_id = "boolTheory.EQ_EXT"
  val ext_row = fact ext_id "Special" F plain
  val set_var = mk_var ("set", fn_ty)
  val set_goal = ([], mk_IN (p, set_var))
  val specials_ctx = context "Goal" (ordinary @ special_rows @ [ext_row])
  val reversed_ids = rev ordinary_ids
  val at45 = List.take (reversed_ids, 45) @ special_ids @
    ["ordinary4", "ordinary3"]
  val _ = rank "set specials at default index 45" specials_ctx set_goal 50 at45
  val _ = rank "specials respect tiny capacity" specials_ctx set_goal 2
    ["boolTheory.IN_DEF", "pred_setTheory.GSPECIFICATION"]
  val _ = rank "set specials even without ordinary selection"
    (context "Goal" special_rows) set_goal 3 special_ids
  val _ = rank "missing specials are not fetched or expanded"
    (context "Goal" ordinary) set_goal 50 reversed_ids
  val _ = rank "unneeded specials stay absent" specials_ctx ([], p) 50
    reversed_ids

  (* EQ_EXT requires inconsistent arities of a nonlogical CONSTANT, not free
     function variables.  The two accepted facts below have equal scores. *)
  val fun_var = mk_var ("fn", fn_ty)
  val bare = mk_eq (arb_fn, fun_var)
  val applied = mk_comb (arb_fn, p)
  val ext_goal = ([], mk_conj (bare, applied))
  val ext_ctx = context "Goal"
    [fact "bare" "Far" bare plain, fact "applied" "Far" applied plain,
     ext_row]
  val _ = rank "extensionality special from mixed arities" ext_ctx ext_goal 3
    ["applied", "bare", ext_id]
  val _ = rank "missing extensionality is not synthesized"
    (context "Goal"
      [fact "bare" "Far" bare plain, fact "applied" "Far" applied plain])
    ext_goal 3 ["applied", "bare"]
  val _ = rank "equal arities do not request extensionality"
    (context "Goal"
      [fact "first" "Far" applied plain,
       fact "second" "Far" applied plain, ext_row])
    ext_goal 3 ["second", "first"]
  val _ = rank "free function arities do not request extensionality"
    (context "Goal"
      [fact "free" "Far"
         (mk_conj (mk_eq (fun_var, fun_var), mk_comb (fun_var, p))) plain,
       ext_row])
    ([], mk_conj (mk_eq (fun_var, fun_var), mk_comb (fun_var, p))) 2 ["free"]
  val _ = rank "captured IDs need no DB or dependency lookup"
    (context "Goal"
      [fact "NonexistentMepoTheory.seed" "Seed" p plain,
       fact "NonexistentMepoTheory.unrelated" "Unrelated" q plain])
    ([], p) 2 ["NonexistentMepoTheory.seed"]
in
  ()
end

end
