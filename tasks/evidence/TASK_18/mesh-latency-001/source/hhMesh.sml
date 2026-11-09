structure hhMesh :> hhMesh =
struct

type scored_facts = (string * real) list
type mesh_channel = real * (scored_facts * string list)
type fact_eq = string * string -> bool
datatype key = Name of string | Conclusion of Term.term
fun key_compare (Name a,Name b) = String.compare (a,b)
  | key_compare (Conclusion a,Conclusion b) = Term.compare (a,b)
  | key_compare (Name _,Conclusion _) = LESS
  | key_compare (Conclusion _,Name _) = GREATER

fun conclusion_equivalence conclusion_of (left, right) =
  left = right orelse
  case (conclusion_of left, conclusion_of right) of
      (SOME left_conclusion, SOME right_conclusion) =>
        Term.aconv left_conclusion right_conclusion
    | _ => false

fun take count items =
  if count <= 0 then []
  else case items of [] => [] | x :: xs => x :: take (count - 1) xs

(* Keep the legacy expressions and evaluation order, including ceil/div. *)
fun steep_weight rank =
  Math.pow (0.62, Math.ln (Real.fromInt (rank + 1)) / Math.ln 2.0)

(* Request-local, lazy memo of the unchanged steep curve. No ranks are
   evaluated before the first caller requests them. *)
fun memo_weights compute =
  let
    val cache = ref (Array.array (0, NONE : real option))
    fun grow index =
      let
        val old = !cache
        val old_size = Array.length old
        val size = Int.max (index + 1, Int.max (8, old_size * 2))
        val fresh = Array.array (size, NONE : real option)
        val _ = Array.copy {src = old, dst = fresh, di = 0}
      in cache := fresh end
  in fn index =>
    (if index < Array.length (!cache) then () else grow index;
     case Array.sub (!cache, index) of
         SOME value => value
       | NONE => let val value = compute index
                 in Array.update (!cache, index, SOME value); value end)
  end

fun new_steep_weights () = memo_weights steep_weight

fun smooth_weight rank =
  Math.pow (1.3, 15.5 - 0.2 * Real.fromInt rank) + 15.0

fun weight_facts weight facts =
  Portable.mapi (fn index => fn fact => (fact, weight index)) facts

fun weight_facts_steeply facts = weight_facts steep_weight facts
fun weight_facts_smoothly facts = weight_facts smooth_weight facts

fun average [] = 0.0
  | average values =
      foldl op+ 0.0 values / Real.fromInt (length values)

fun normalize_scores _ [] = []
  | normalize_scores max_facts scores =
      let
        val mean = average (map #2 (take max_facts scores))
      in
        map (fn (fact, score) => (fact, score / mean)) scores
      end

fun member_by eq facts fact =
  List.exists (fn other => eq (fact, other)) facts

fun distinct_by eq facts =
  foldl (fn (fact, result) =>
    if member_by eq result fact then result else result @ [fact]) [] facts

fun scaled_average [] = 0
  | scaled_average values =
      Real.ceil (100000000.0 * foldl op+ 0.0 values) div length values

fun mesh_facts_by _ max_facts [] = []
  | mesh_facts_by fact_eq max_facts [(_, (selected, unknown))] =
      distinct_by fact_eq
        (map #1 (take max_facts selected) @
         take (max_facts - Int.min (max_facts, length selected)) unknown)
  | mesh_facts_by fact_eq max_facts channels =
      if max_facts <= 0 then []
      else
        let
          fun prepare (weight, (selected, unknown)) =
            (weight, normalize_scores max_facts selected, unknown)
          val prepared = map prepare channels
          fun insert_candidate fact candidates =
            if member_by fact_eq candidates fact then candidates
            else fact :: candidates
          fun add_channel ((_, (selected, _)), candidates) =
            foldl (fn ((fact, _), result) =>
              insert_candidate fact result) candidates
              (take max_facts selected)
          val candidates = foldl add_channel [] channels
          fun contribution fact (weight, selected, unknown) =
            case List.find (fn (other, _) => fact_eq (fact, other))
                selected of
                SOME (_, score) => SOME (weight * score)
              | NONE =>
                  if member_by fact_eq unknown fact then NONE else SOME 0.0
          fun score index fact =
            (scaled_average (List.mapPartial (contribution fact) prepared),
             index, fact)
          fun compare ((left, left_index, _),
                       (right, right_index, _)) =
            case Int.compare (right, left) of
                EQUAL => Int.compare (left_index, right_index)
              | order => order
        in
          map #3 (take max_facts
            (Listsort.sort compare (Portable.mapi score candidates)))
        end

(* Index equivalent names ONCE per channel. First selected occurrence wins;
   map traversal order never determines candidate order or floating sums. *)
fun mesh_facts_keyed key max_facts channels =
  if length channels < 2 then
    mesh_facts_by (fn (a,b) => key_compare (key a,key b) = EQUAL)
      max_facts channels
  else if max_facts <= 0 then [] else
  let
    val empty = Redblackmap.mkDict key_compare
    fun insert ((name, score), table) =
      Redblackmap.insert (table, key name, score)
    fun prepare (weight, (selected, unknown)) =
      (weight, foldr insert empty (normalize_scores max_facts selected),
       Redblackmap.insertList (empty, map (fn n => (key n, 0.0)) unknown))
    val prepared = map prepare channels
    fun add ((_, (selected, _)), (seen, candidates)) =
      foldl (fn ((name, _), (seen, candidates)) =>
        let val k = key name
        in if Option.isSome (Redblackmap.peek (seen, k))
          then (seen, candidates)
          else (Redblackmap.insert (seen, k, 0.0),
                (k, name) :: candidates) end)
        (seen, candidates) (take max_facts selected)
    val (_, candidates) = foldl add (empty, []) channels
    fun contribution k (w, selected, unknown) =
      case Redblackmap.peek (selected, k) of
          SOME s => SOME (w * s)
        | NONE => if Option.isSome (Redblackmap.peek (unknown, k))
            then NONE else SOME 0.0
    fun score i (k, name) =
      (scaled_average (List.mapPartial (contribution k) prepared), i, name)
    fun compare ((x,i,_),(y,j,_)) =
      case Int.compare (y,x) of EQUAL => Int.compare (i,j) | order => order
  in map #3 (take max_facts (Listsort.sort compare
    (Portable.mapi score candidates))) end

(* Pure total keys permit one request-local canonical key per name. Only
   candidate cells need retaining: selected tails still contribute, and all
   means and per-channel arithmetic retain their original evaluation order. *)
fun mesh_facts_keyed_pure key max_facts channels =
  if length channels < 2 orelse max_facts <= 0 then
    mesh_facts_keyed key max_facts channels
  else
    let
      val memo = ref (Redblackmap.mkDict String.compare)
      fun canonical name = case Redblackmap.peek (!memo, name) of
          SOME k => k
        | NONE => let val k = key name in
            memo := Redblackmap.insert (!memo, name, k); k end
      val empty = Redblackmap.mkDict key_compare
      fun add ((_, (selected, _)), (seen, candidates, count)) =
        foldl (fn ((name, _), (seen, candidates, count)) =>
          let val k = canonical name in
            case Redblackmap.peek (seen, k) of
                SOME _ => (seen, candidates, count)
              | NONE => (Redblackmap.insert (seen, k, count),
                  (name, count) :: candidates, count + 1)
          end) (seen, candidates, count) (take max_facts selected)
      val (indices, candidates, count) = foldl add (empty, [], 0) channels
      fun prepare (weight, (selected, unknown)) =
        let
          val mean = average (map #2 (take max_facts selected))
          val scores = Array.array (count, NONE : real option)
          val abstains = Array.array (count, false)
          fun select (name, value) =
            case Redblackmap.peek (indices, canonical name) of
                NONE => ()
              | SOME i => (case Array.sub (scores, i) of
                  SOME _ => ()
                | NONE => Array.update (scores, i, SOME (value / mean)))
          fun abstain name =
            case Redblackmap.peek (indices, key name) of
                NONE => ()
              | SOME i => Array.update (abstains, i, true)
          val _ = List.app select selected
          val _ = List.app abstain unknown
        in (weight, scores, abstains) end
      val prepared = map prepare channels
      fun contribution i (weight, scores, abstains) =
        case Array.sub (scores, i) of
            SOME value => SOME (weight * value)
          | NONE => if Array.sub (abstains, i) then NONE else SOME 0.0
      fun score order (name, i) =
        (scaled_average (List.mapPartial (contribution i) prepared),
         order, name)
      fun compare ((x, i, _), (y, j, _)) =
        case Int.compare (y, x) of EQUAL => Int.compare (i, j) | order => order
    in map #3 (take max_facts (Listsort.sort compare
         (Portable.mapi score candidates))) end

fun mesh_facts max_facts channels = mesh_facts_keyed Name
  max_facts channels

fun intersection_in_order_by eq right left =
  List.filter (member_by eq right) left

fun subtract_by eq removed items =
  List.filter (not o member_by eq removed) items

fun merge_channels_with weight blend fact_eq
      {max_facts, suggestions, facts, chained, unknown} =
  let
    val proximate = take 100 facts
    val unknown_chained = intersection_in_order_by fact_eq unknown chained
    val unknown_proximate = intersection_in_order_by fact_eq unknown proximate
    val used_unknown = unknown_chained @ unknown_proximate
    val channels =
      [(0.9,
        (map (fn fact => (fact, 1.0)) unknown_chained, [])),
       (0.4, (weight_facts_smoothly unknown_proximate, [])),
       (0.1, (weight_facts weight suggestions, unknown))]
  in
    (blend max_facts channels,
     subtract_by fact_eq used_unknown unknown)
  end

fun merge_channels blend fact_eq args =
  merge_channels_with steep_weight blend fact_eq args

fun merge_mash_channels_by eq = merge_channels (mesh_facts_by eq) eq
fun merge_mash_channels_keyed key =
  merge_channels (mesh_facts_keyed key)
    (fn (a,b) => key_compare (key a,key b) = EQUAL)
(* Specialized for a total, pure key function. The empty-unknown case has
   two empty channels and one weighted suggestion channel. Preserve the
   original candidate reversal, three contributions and integer rounding. *)
fun merge_mash_channels_keyed_pure_with weight key
    (parameters as {max_facts, suggestions, unknown, ...}) =
  if not (null unknown) orelse max_facts <= 0 then
    merge_channels_with weight (mesh_facts_keyed_pure key)
      (fn (a, b) => key_compare (key a, key b) = EQUAL) parameters
  else
    let
      val scores = normalize_scores max_facts
        (weight_facts weight suggestions)
      val empty = Redblackmap.mkDict key_compare
      fun add ((name, value), (seen, candidates)) =
        let val k = key name in
          if Option.isSome (Redblackmap.peek (seen, k)) then
            (seen, candidates)
          else (Redblackmap.insert (seen, k, ()), (name, value) :: candidates)
        end
      val (_, candidates) = foldl add (empty, []) (take max_facts scores)
      fun score i (name, value) =
        (scaled_average [0.0, 0.0, 0.1 * value], i, name)
      fun compare ((x, i, _), (y, j, _)) =
        case Int.compare (y, x) of EQUAL => Int.compare (i, j) | order => order
      val ranked = map #3 (take max_facts
        (Listsort.sort compare (Portable.mapi score candidates)))
    in (ranked, []) end

fun merge_mash_channels_keyed_pure key parameters =
  merge_mash_channels_keyed_pure_with steep_weight key parameters

fun merge_mash_channels parameters =
  merge_mash_channels_keyed Name parameters

fun add_thmdep_if admitted dependencies_of max_facts predictions =
  let
    fun with_dependencies prediction =
      if not (admitted prediction) then []
      else prediction ::
        (case dependencies_of prediction of
             SOME names => List.filter admitted names
           | NONE => [])
    fun add_name (name, (seen, names, count)) =
      if count >= max_facts orelse Redblackset.member (seen, name) then
        (seen, names, count)
      else (Redblackset.add (seen, name), name :: names, count + 1)
    (* Each callback still runs, including those after the cap.  Only the
       bounded output prefix needs membership checks or retained names. *)
    fun add_prediction (prediction, result) =
      foldl add_name result (with_dependencies prediction)
    val (_, reversed, _) = foldl add_prediction
      (Redblackset.empty String.compare, [], 0) predictions
  in
    rev reversed
  end

fun add_thmdep dependencies_of allowed =
  let val allowed_set = Redblackmap.insertList
    (Redblackmap.mkDict String.compare, map (fn name => (name, ())) allowed)
  in add_thmdep_if
    (fn name => Option.isSome (Redblackmap.peek (allowed_set,name)))
    dependencies_of end

fun over_request n = n * 51 div 50

fun exclude_and_take excluded n facts =
  take n (List.filter (not o excluded) facts)

fun finish is_induction n ranking =
  exclude_and_take is_induction n ranking

fun mesh fact_eq {max_facts, mepo, mash, unknown} =
  mesh_facts_by fact_eq max_facts
    [(0.5, (weight_facts_steeply mepo, [])),
     (0.5, (weight_facts_steeply mash, unknown))]

end
