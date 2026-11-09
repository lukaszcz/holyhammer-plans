(* Pure bounded MeSh fixtures; no legacy module, DB, ATP, files, clocks,
   theory mutation or caches. The caller supplies testutils assertions, as
   in hhNBSelftest. Legacy literals below are frozen from the old blend
   regression fixtures; the separate list oracle does not call hhMesh. *)
structure hhMeshSelftest : sig
  val run : (string -> bool -> unit) -> unit
end =
struct
structure M = hhMesh

fun prefix n xs = if n <= 0 then [] else
  case xs of [] => [] | x :: rest => x :: prefix (n - 1) rest
fun has eq x xs = List.exists (fn y => eq (x, y)) xs
fun unique eq [] = []
  | unique eq (x :: xs) =
      x :: unique eq (List.filter (fn y => not (eq (x, y))) xs)

(* Relational oracle: enumerate unique first representatives, reverse for
   the historical union order, calculate each cell directly, and repeatedly
   select a maximum (first on ties). No production weighting/normalization,
   candidate fold, scaled-average helper or sorting implementation. *)
fun oracle eq n channels =
  case channels of
      [] => []
    | [(_, (selected, unknown))] =>
        unique eq (map #1 (prefix n selected) @
          prefix (n - Int.min (n, length selected)) unknown)
    | _ => if n <= 0 then [] else
      let
        val candidates = rev (unique eq (List.concat
          (map (fn (_, (ss, _)) => map #1 (prefix n ss)) channels)))
        fun cell fact (weight, (selected, unknown)) =
          case List.find (fn (name, _) => eq (fact, name)) selected of
              NONE => if has eq fact unknown then NONE else SOME 0.0
            | SOME (_, value) =>
              let val top = map #2 (prefix n selected)
                  val mean = foldl op+ 0.0 top / Real.fromInt (length top)
              in SOME (weight * (value / mean)) end
        fun score fact =
          let val cells = List.mapPartial (cell fact) channels
          in if null cells then 0 else
            Real.ceil (100000000.0 * foldl op+ 0.0 cells) div length cells
          end
        fun best (x :: xs) = foldl (fn (y, b) =>
              if score y > score b then y else b) x xs
          | best [] = raise Fail "MeSh oracle: empty candidates"
        fun select _ [] = []
          | select k xs = if k <= 0 then [] else
              let val x = best xs
              in x :: select (k - 1)
                (List.filter (fn y => not (eq (x, y))) xs) end
      in select n candidates end

fun run expect =
let
  open HolKernel
  fun check name truth = expect ("MeSh: " ^ name) truth
  fun equal name wanted actual = check name (wanted = actual)
  fun near name wanted actual = check name
    (Real.isFinite actual andalso Real.abs (wanted - actual) <=
      1.0E~12 * Real.max (1.0, Real.abs wanted))
  fun blend name n channels wanted =
    (equal (name ^ " legacy literal") wanted (M.mesh_facts n channels);
     equal (name ^ " independent oracle") wanted (oracle (op =) n channels))

  fun keyed name = M.Name
    (if name = "alias-a" then "a" else if name = "alias-b" then "b"
     else name)
  fun equivalent (a, b) = M.key_compare (keyed a, keyed b) = EQUAL
  val merge_inputs = [[], ["a"], ["a", "b", "a", "alias-a", "alias-b"],
    List.tabulate (256, fn i => if i mod 7 = 0 then "alias-a"
      else "name" ^ Int.toString (i mod 41))]
  val _ = List.app (fn suggestions => List.app (fn limit =>
    List.app (fn unknown =>
      let val args = {max_facts = limit, suggestions = suggestions,
        facts = ["a", "b", "alias-a"], chained = ["b", "a"],
        unknown = unknown}
      in check "pure merge equals independent generic blend"
        (M.merge_mash_channels_by equivalent args =
         M.merge_mash_channels_keyed_pure keyed args) end)
      [[], ["a", "alias-b", "missing"]])
    [~1, 0, 1, 3, 17, 256]) merge_inputs
  fun termkey name = if name = "a" orelse name = "alias-a" then
      M.Conclusion boolSyntax.T else M.Name name
  fun term_equivalent (a, b) = M.key_compare (termkey a, termkey b) = EQUAL
  val conclusion_args = {max_facts = 4,
    suggestions = ["a", "b", "alias-a", "c", "a"],
    facts = [], chained = [], unknown = []}
  val _ = check "pure merge preserves conclusion-equivalent first names"
    (M.merge_mash_channels_by term_equivalent conclusion_args =
     M.merge_mash_channels_keyed_pure termkey conclusion_args)
  fun custom_weight i = Real.fromInt (i + 1)
  val custom_args = {max_facts = 3, suggestions = ["a", "b", "c"],
    facts = ["u"], chained = ["u"], unknown = ["u"]}
  val custom_expected = M.mesh_facts_by equivalent 3
    [(0.9, ([("u", 1.0)], [])),
     (0.4, (M.weight_facts_smoothly ["u"], [])),
     (0.1, (M.weight_facts custom_weight ["a", "b", "c"], ["u"]))]
  val _ = check "weighted unknown fallback uses the supplied curve"
    (M.merge_mash_channels_keyed_pure_with custom_weight keyed custom_args =
       (custom_expected, []))
  fun failing_weight _ = raise Fail "weight failure"
  val _ = List.app (fn (limit, unknown) =>
    let val args = {max_facts = limit, suggestions = ["a"], facts = [],
      chained = [], unknown = unknown}
    in check "weighted merge preserves callback failures"
      (case Exn.capture (fn () => M.merge_mash_channels_keyed_pure_with
          failing_weight keyed args) () of
          Exn.Exn (Fail "weight failure") => true | _ => false) end)
    [(3, []), (3, ["u"]), (0, []), (~1, ["u"])]
  fun failing_key _ = raise Fail "key failure"
  val error_args = {max_facts = 2, suggestions = ["a", "b"], facts = [],
                    chained = [], unknown = []}
  val _ = check "pure merge propagates key errors"
    (case (Exn.capture (fn () => M.merge_mash_channels_keyed failing_key
                            error_args) (),
           Exn.capture (fn () => M.merge_mash_channels_keyed_pure failing_key
                            error_args) ()) of
        (Exn.Exn (Fail "key failure"), Exn.Exn (Fail "key failure")) => true
      | _ => false)

  val calls = ref ([] : int list)
  fun counted i = (calls := i :: !calls; M.steep_weight i)
  val one_request = M.memo_weights counted
  val another_request = M.memo_weights counted
  val _ = check "request weight cache starts empty" (null (!calls))
  val first_weight = one_request 3
  val repeated_weight = one_request 3
  val _ = check "request weights retain exact values and reuse ranks"
    (Real.== (first_weight, M.steep_weight 3) andalso
     Real.== (repeated_weight, first_weight) andalso !calls = [3])
  val _ = another_request 3
  val _ = check "weight cache is local to each request" (!calls = [3, 3])
  val attempts = ref 0
  val retry_weight = M.memo_weights (fn i =>
    (attempts := !attempts + 1;
     if !attempts = 1 then raise Fail "weight failure"
     else M.steep_weight i))
  val failed_weight = Exn.capture (fn () => retry_weight 0) ()
  val _ = retry_weight 0
  val _ = check "failed weights are not cached"
    (!attempts = 2 andalso case failed_weight of
       Exn.Exn (Fail "weight failure") => true | _ => false)

  val _ = near "steep rank zero" 1.0 (M.steep_weight 0)
  val _ = near "steep rank three" (0.62 * 0.62) (M.steep_weight 3)
  val _ = near "smooth rank zero" (Math.pow (1.3, 15.5) + 15.0)
    (M.smooth_weight 0)
  val _ = near "smooth rank five" (Math.pow (1.3, 14.5) + 15.0)
    (M.smooth_weight 5)
  val _ = equal "generic rank weighting preserves duplicates/order"
    [(7, 0), (4, 1), (7, 2)]
    (map (fn (x, w) => (x, Real.round w))
      (M.weight_facts Real.fromInt [7, 4, 7]))
  val _ = check "named curves agree with supplied formula"
    (ListPair.allEq (fn ((a, x), (b, y)) => a = b andalso Real.== (x, y))
      (M.weight_facts_steeply ["a", "b", "a"],
       M.weight_facts M.steep_weight ["a", "b", "a"]) andalso
     ListPair.allEq (fn ((a, x), (b, y)) => a = b andalso Real.== (x, y))
      (M.weight_facts_smoothly ["b", "a"],
       M.weight_facts M.smooth_weight ["b", "a"]))
  val _ = near "empty average" 0.0 (M.average [])
  val _ = near "average retains left-to-right addition" (1.0 / 3.0)
    (M.average [1.0E16, ~1.0E16, 1.0])
  val _ = equal "ceil SUM before integer division" 1
    (M.scaled_average [1.1E~8, 1.1E~8])
  val _ = equal "empty scaled average" 0 (M.scaled_average [])
  val _ = equal "negative scaled average uses ceil then div" (~1)
    (M.scaled_average [~1.1E~8, ~1.1E~8])
  val _ = equal "empty normalization" [] (map #1 (M.normalize_scores 0 []))
  val normalized = M.normalize_scores 2
    [("a", 2.0), ("b", 6.0), ("tail", 100.0)]
  val _ = check "normalizes entire list by top-N mean only"
    (ListPair.allEq (fn ((a, x), (b, y)) => a = b andalso Real.== (x, y))
      (normalized, [("a", 0.5), ("b", 1.5), ("tail", 25.0)]))
  val zero_mean = M.normalize_scores 2 [("a", 1.0), ("b", ~1.0)]
  val _ = check "zero mean is not silently sanitized"
    (List.all (fn (_, x) => not (Real.isFinite x)) zero_mean)
  val _ = check "zero cutoff preserves legacy division by zero"
    (case M.normalize_scores 0 [("z", 0.0)] of
         [(_, x)] => Real.isNan x | _ => false)

  (* These literal answers are the old hhLearn curve/blend regressions. *)
  val _ = blend "top-N normalization" 2
    [(0.5, ([("a", 100.0), ("b", 90.0)], [])),
     (0.5, ([("b", 10.0), ("a", 1.0)], []))] ["b", "a"]
  val _ = blend "unknown abstention" 2
    [(0.5, ([("a", 1.0), ("b", 0.9)], [])),
     (0.5, ([("b", 1.0)], ["a"]))] ["a", "b"]
  val _ = blend "known omission is zero" 2
    [(0.5, ([("a", 1.0)], [])),
     (0.5, ([("c", 1.0)], ["a"]))] ["a", "c"]
  val _ = blend "reverse insertion ties and dedup" 3
    [(0.5, ([("a", 1.0), ("b", 1.0)], [])),
     (0.5, ([("b", 1.0), ("c", 1.0)], []))] ["b", "c", "a"]
  val _ = blend "proximity fallout is known, not unknown" 3
    [(0.5, (M.weight_facts_steeply ["other", "fallout"], [])),
     (0.5, ([("recent", 1.0)], ["far_unknown"]))]
    ["other", "recent", "fallout"]

  val _ = blend "no channels" 9 [] []
  val _ = blend "single channel ignores weights and scores" 4
    [(0.0, ([("b", ~9.0), ("a", 100.0)], ["u", "v", "w"]))]
    ["b", "a", "u", "v"]
  val _ = blend "single cutoff before dedup, no refill" 2
    [(1.0, ([("a", 1.0), ("a", 2.0), ("b", 3.0)], ["u"]))] ["a"]
  val _ = blend "single unknown cutoff before dedup" 3
    [(1.0, ([("a", 1.0)], ["a", "u", "v"]))] ["a", "u"]
  val _ = blend "multiple unknown-only channels do not nominate" 3
    [(0.5, ([], ["u"])), (0.5, ([], ["v"]))] []
  val _ = blend "full selected tail contributes outside nomination cutoff" 1
    [(0.9, ([("a", 1.0), ("b", 100.0)], [])),
     (0.1, ([("b", 1.0)], []))] ["b"]
  val _ = blend "first selected duplicate wins its contribution" 2
    [(0.9, ([("a", 1.0), ("a", 10.0), ("b", 100.0)], [])),
     (0.1, ([("b", 1.0)], []))] ["b", "a"]
  val _ = blend "selected beats simultaneous unknown flag" 2
    [(0.5, ([("a", 1.0)], ["a"])),
     (0.5, ([("b", 1.0)], []))] ["b", "a"]
  val _ = blend "zero channel weights keep reverse-insertion ties" 3
    [(0.0, ([("a", 1.0), ("b", 2.0)], [])),
     (0.0, ([("c", 1.0)], []))] ["c", "b", "a"]
  val bounded : M.mesh_channel list list =
    [[], [(1.0, ([("a", 1.0), ("a", 2.0)], ["a", "u"]))],
     [(0.9, ([("a", 3.0), ("b", 1.0), ("a", 7.0)], ["c"])),
      (0.4, ([("c", 2.0), ("b", 1.0)], ["a", "u"])),
      (0.1, ([], ["b"]))],
     [(0.5, ([("a", ~1.0), ("b", ~2.0)], [])),
      (0.5, ([("b", 1.0), ("c", 2.0)], ["a"]))]]
  val _ = List.app (fn channels => List.app (fn n =>
    equal "bounded independent blend oracle at every cutoff"
      (oracle (op =) n channels) (M.mesh_facts n channels))
      [~3, 0, 1, 2, 3, 9]) bounded

  fun blend_outcome blend n channels =
    case Exn.capture (fn () => blend keyed n channels) () of
        Exn.Res names => (SOME names, "")
      | Exn.Exn error => (NONE, General.exnName error)
  val exceptional_channels =
    [[(0.5, ([("a", 1.0), ("b", ~1.0)], [])),
      (0.5, ([("c", 1.0)], ["alias-a"]))],
     [(1.0, ([("a", Real.posInf)], [])), (0.0, ([], []))],
     [(1.0, ([("a", Real.maxFinite), ("b", Real.maxFinite)], [])),
      (1.0, ([("alias-a", 1.0)], []))]]
  val _ = check "pure keyed blend retains nonfinite and exception outcomes"
    (List.all (fn channels => List.all (fn n =>
      blend_outcome M.mesh_facts_keyed_pure n channels =
        blend_outcome M.mesh_facts_keyed n channels) [~1, 0, 1, 2, 7])
      exceptional_channels)

  val blend_names = Vector.fromList
    ["a", "alias-a", "b", "alias-b", "c", "d", "missing"]
  fun generated_channels seed = List.tabulate (seed mod 5, fn channel =>
    (Real.fromInt ((seed + channel) mod 4) / 3.0,
     (List.tabulate ((seed * 7 + channel * 3) mod 19, fn i =>
        (Vector.sub (blend_names, (seed + channel * 3 + i * i) mod 7),
         Real.fromInt (1 + (seed * 3 + channel + i) mod 13))),
      List.tabulate ((seed + channel) mod 9, fn i =>
        Vector.sub (blend_names, (seed + i * 3) mod 7)))))
  val _ = check "pure keyed blend matches independent relational oracle"
    (List.all (fn seed => List.all (fn n =>
      let val channels = generated_channels seed in
        M.mesh_facts_keyed_pure keyed n channels =
          oracle equivalent n channels andalso
        M.mesh_facts_keyed_pure termkey n channels =
          oracle term_equivalent n channels
      end) [~2, 0, 1, 2, 4, 9, 21]) (List.tabulate (90, fn i => i)))
  val _ = List.app (fn n => List.app (fn channels =>
    equal "pure keyed blend retains complete-tail and signed-score behavior"
      (oracle equivalent n channels)
      (M.mesh_facts_keyed_pure keyed n channels)) bounded)
    [~3, 0, 1, 2, 3, 9]

  (* Conceptual facts carry hypotheses, but the injected projection exposes
     conclusions only. This is deliberately NOT whole-theorem identity. *)
  val p = mk_var ("p", Type.bool)
  val q = mk_var ("q", Type.bool)
  val x = mk_var ("x", Type.bool)
  val y = mk_var ("y", Type.bool)
  val conceptual =
    [("same", ([p], p)), ("different_hyp", ([q], p)),
     ("alpha", ([], mk_abs (x, x))),
     ("alpha_alias", ([q], mk_abs (y, y))), ("other", ([], q))]
  fun conclusion name = Option.map (fn (_, (_, c)) => c)
    (List.find (fn (n, _) => n = name) conceptual)
  val eq = M.conclusion_equivalence conclusion
  val _ = check "same conclusion/different hypotheses collapse"
    (eq ("same", "different_hyp"))
  val _ = check "alpha aliases collapse despite different hypotheses"
    (eq ("alpha", "alpha_alias"))
  val _ = check "distinct/unresolved conclusions do not collapse"
    (not (eq ("same", "other")) andalso
     not (eq ("missing", "same")) andalso
     not (eq ("missing", "absent")))
  val _ = check "identical unresolved names still equal without lookup"
    (M.conclusion_equivalence
      (fn _ => raise Fail "equal names must not resolve")
      ("missing", "missing"))
  val aliases : M.mesh_channel list =
    [(0.5, ([("same", 1.0), ("left", 0.5)], [])),
     (0.5, ([("different_hyp", 1.0), ("right", 0.5)], []))]
  fun conclusion_key name = case conclusion name of
      SOME term => M.Conclusion term | NONE => M.Name name
  val _ = check "pure keyed blend preserves alpha aliases and abstentions"
    (List.all (fn n => List.all (fn channels =>
      M.mesh_facts_keyed_pure conclusion_key n channels = oracle eq n channels)
      [aliases,
       [(0.5, ([("alpha", 1.0)], [])),
        (0.5, ([("other", 1.0)], ["alpha_alias"]))],
       [(0.5, ([("same", 1.0), ("different_hyp", 8.0)], [])),
        (0.5, ([("other", 1.0), ("alpha", 2.0)], ["missing"]))]])
      [~1, 0, 1, 2, 5])
  val _ = equal "legacy proposition alias literal"
    ["same", "right", "left"] (M.mesh_facts_by eq 3 aliases)
  val _ = equal "independent conclusion-only alias oracle"
    (oracle eq 3 aliases) (M.mesh_facts_by eq 3 aliases)
  val _ = equal "legacy alias unknown abstains" ["alpha", "other"]
    (M.mesh_facts_by eq 2
      [(0.5, ([("alpha", 1.0)], [])),
       (0.5, ([("other", 1.0)], ["alpha_alias"]))])
  val _ = equal "single-channel conclusion dedup after cutoff" ["same"]
    (M.mesh_facts_by eq 2
      [(1.0, ([("same", 1.0)], ["different_hyp", "other"]))])

  val filler = List.tabulate (100, fn i => "known" ^ Int.toString i)
  val _ = equal "legacy chained/proximity/learner merge"
    (["chained", "recent", "learner"], [])
    (M.merge_mash_channels
      {max_facts = 4, suggestions = ["learner"],
       facts = "recent" :: filler @ ["chained"], chained = ["chained"],
       unknown = ["recent", "chained"]})
  val _ = equal "proximity cutoff is exactly 100, remainder in input order"
    (["learner"], ["late2", "late1"])
    (M.merge_mash_channels
      {max_facts = 4, suggestions = ["learner"],
       facts = filler @ ["late1", "late2"], chained = [],
       unknown = ["late2", "late1"]})
  val _ = equal "chained intersection uses chained order, then reverse tie"
    (["c2", "c1"], [])
    (M.merge_mash_channels
      {max_facts = 4, suggestions = [], facts = [],
       chained = ["c1", "c2"], unknown = ["c2", "c1"]})
  val _ = equal "proximity intersection uses fact order, not unknown order"
    (["p2", "p1"], [])
    (M.merge_mash_channels
      {max_facts = 4, suggestions = [], facts = ["p2", "p1"],
       chained = [], unknown = ["p1", "p2"]})
  val _ = equal "conclusion-aware merge removes all used aliases"
    (["same"], ["missing"])
    (M.merge_mash_channels_by eq
      {max_facts = 4, suggestions = [], facts = ["same"],
       chained = [], unknown = ["different_hyp", "missing", "same"]})
  val _ = equal "zero capacity still removes used unknowns"
    ([], ["far"])
    (M.merge_mash_channels
      {max_facts = 0, suggestions = [], facts = ["recent"],
       chained = ["chain"], unknown = ["far", "recent", "chain"]})

  fun dependencies name = case name of
      "a" => SOME ["d2", "d1", "d2", "outside"]
    | "d2" => SOME ["transitive"]
    | "same" => SOME ["different_hyp"]
    | "outside" => raise Fail "unadmitted prediction must not resolve"
    | _ => NONE
  val allowed = ["d1", "b", "d2", "a", "transitive", "same",
    "different_hyp"]
  val _ = equal "dependency order, name dedup, no recursive expansion"
    ["a", "d2", "d1", "b"]
    (M.add_thmdep dependencies allowed 99 ["outside", "a", "b", "a"])
  val _ = equal "truncate only after expansion" ["a", "d2"]
    (M.add_thmdep dependencies allowed 2 ["a", "b"])
  val _ = equal "dependency expansion retains conclusion aliases by name"
    ["same", "different_hyp"]
    (M.add_thmdep dependencies allowed 9 ["same", "different_hyp"])
  val _ = equal "empty admission" []
    (M.add_thmdep dependencies [] 9 ["outside"])
  val _ = List.app (fn n => equal "nonpositive dependency bound" []
    (M.add_thmdep dependencies allowed n ["a"])) [~2, 0]
  (* Independent expansion oracle also records every callback, including
     callbacks after the requested prefix has already filled. *)
  fun prior_expansion admit resolve n predictions =
    let fun expand prediction =
      if not (admit prediction) then [] else prediction ::
        (case resolve prediction of NONE => []
         | SOME names => List.filter admit names)
    in prefix n (unique (op =) (List.concat (map expand predictions))) end
  fun expansion_run expand n predictions = let
    val events = ref ([] : string list)
    fun note event = events := event :: !events
    fun admit name = (note ("admit:" ^ name);
      if name = "bad-admit" then raise Fail "malformed admission"
      else name <> "outside")
    fun resolve name = (note ("resolve:" ^ name);
      case name of
        "malformed" => raise Fail "malformed dependency"
      | "a" => SOME ["d2", "d1", "d2", "outside"]
      | "b" => SOME ["same", "different_hyp", "a"]
      | "same" => SOME ["different_hyp", "same"]
      | "baddeps" => SOME ["d1", "bad-admit"]
      | _ => NONE)
    val result = case Exn.capture (fn () =>
      expand admit resolve n predictions) () of
        Exn.Res names => ("ok",names)
      | Exn.Exn (Fail reason) => ("fail:" ^ reason,[])
      | Exn.Exn e => Exn.reraise e
  in (result,rev (!events)) end
  val expansion_names = Vector.fromList
    ["a", "b", "d1", "d2", "outside", "same", "different_hyp"]
  fun generated seed = List.tabulate (19, fn i =>
    Vector.sub (expansion_names, (seed * 11 + i * i + i) mod 7))
  val _ = check "bounded dependency expansion matches callback oracle"
    (List.all (fn seed => List.all (fn n =>
      expansion_run prior_expansion n (generated seed) =
      expansion_run M.add_thmdep_if n (generated seed))
      [~1,0,1,2,3,8,40]) (List.tabulate (70,fn i => i)))
  val _ = check "dependency failures still propagate after the cap"
    (List.all (fn predictions => List.all (fn n =>
      expansion_run prior_expansion n predictions =
      expansion_run M.add_thmdep_if n predictions) [~1,0,1,2,20])
      [["a","malformed"],["a","baddeps"],["a","bad-admit"]])
  val _ = equal "exact 51/50 slack including negative div"
    [~2, 0, 1, 49, 51, 52, 102]
    (map M.over_request [~1, 0, 1, 49, 50, 51, 100])
  fun induction name = name = "induct"
  val _ = equal "finish excludes before truncating, refills, keeps order"
    ["a", "b"] (M.finish induction 2 ["induct", "a", "induct", "b", "c"])
  val _ = equal "finish does not deduplicate" ["a", "a"]
    (M.finish induction 2 ["a", "a", "b"])
  val _ = equal "exclude helper" ["a", "b"]
    (M.exclude_and_take induction 2 ["induct", "a", "b"])
  val _ = equal "finish all induction" []
    (M.finish induction 2 ["induct", "induct"])
  val _ = equal "finish negative bound" [] (M.finish induction (~1) ["a"])
  val completed = M.mesh (op =)
    {max_facts = 2, mepo = M.finish induction 2 ["induct", "a", "b"],
     mash = M.finish induction 2 ["c", "d", "e"], unknown = []}
  val excluded_late = M.finish induction 2
    (M.mesh (op =) {max_facts = 2, mepo = ["induct", "a", "b"],
      mash = ["c", "d", "e"], unknown = []})
  val _ = equal "completed legs final literal" ["c", "a"] completed
  val _ = equal "late exclusion loses refill (legacy counterexample)"
    ["c"] excluded_late
  val _ = equal "final MeSh uses remaining MaSh unknowns" ["a", "b"]
    (M.mesh (op =) {max_facts = 2, mepo = ["a", "b"],
      mash = ["b"], unknown = ["a"]})
  val _ = equal "final MeSh deduplicates conclusion aliases" ["same"]
    (M.mesh eq {max_facts = 2, mepo = ["same"],
      mash = ["different_hyp"], unknown = []})
  val _ = equal "empty completed legs" []
    (M.mesh eq {max_facts = 4, mepo = [], mash = [], unknown = ["same"]})
in
  ()
end
end
