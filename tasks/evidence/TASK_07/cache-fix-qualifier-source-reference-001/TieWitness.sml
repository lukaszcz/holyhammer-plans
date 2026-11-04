(* Replay the pinned develop heap while observing its score comparisons. *)
structure TieWitness =
struct
open aiLib

fun replay (weights, rows) limit goal = let
  fun lookup f = SOME (f, dfind f weights) handle NotFound => NONE
  val goalWeights = dnew Int.compare (List.mapPartial lookup goal)
  fun score features =
    sum_real (map (fn f => dfind f goalWeights)
                  (inter_increasing goal features))
  val arr = Array.fromList (map (fn (name, features) => (name, score features)) rows)
  val n = Array.length arr
  val witness = ref NONE
  fun cmp (a as (name1, value1), b as (name2, _)) = let
    val result = compare_rmax (a, b)
    val _ = if result = EQUAL andalso name1 <> name2 andalso
               not (isSome (!witness))
            then witness := SOME (name1, name2, value1) else ()
  in result end
  fun swap (i, j) = let val x = Array.sub (arr, i)
    in Array.update (arr, i, Array.sub (arr, j)); Array.update (arr, j, x) end
  fun heapify size i = let
    val largest = ref i
    val left = 2 * i + 1
    val right = 2 * i + 2
    val _ = if left < size andalso
               cmp (Array.sub (arr, left), Array.sub (arr, !largest)) = LESS
            then largest := left else ()
    val _ = if right < size andalso
               cmp (Array.sub (arr, right), Array.sub (arr, !largest)) = LESS
            then largest := right else ()
  in if !largest <> i then (swap (i, !largest); heapify size (!largest)) else () end
  val _ = List.app (fn x => heapify n (n div 2 - 1 - x))
                   (List.tabulate (n div 2, fn x => x))
  fun loop i (seen, result) =
    if dlength seen >= limit orelse n - i <= 0 then rev result
    else let
      val name = #1 (Array.sub (arr, 0))
      val _ = Array.update (arr, 0, Array.sub (arr, n - i - 1))
      val _ = heapify (n - i - 1) 0
    in loop (i + 1) (if dmem name seen then (seen, result)
                      else (dadd name () seen, name :: result)) end
  val ranking = loop 0 (dempty String.compare, [])
in (ranking, !witness) end
end
