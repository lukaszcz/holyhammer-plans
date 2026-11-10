(* Frozen d6704e2eec query/getter; only private fixture names changed. *)
fun test_unguarded_query (model as Model
      {classes, row_classes, weighted_negative, negative_prefix, ...})
      goal =
  let
    (* These products depend only on the prepared query, not the row.
       Keep the original left-associated expressions and accumulator order. *)
    val prepared = map (fn (f, w, idf) =>
      let val weighted = w * idf
      in (f, weighted, weighted * ~18.0) end) (prepare model goal)
    fun score finish i =
      let
        val {row = {frequencies = {keys, ...}, ...}, positive, prior, ...} =
          Vector.sub (classes, i)
        val negative_cells = Vector.sub (weighted_negative, i)
        val prefixes = Vector.sub (negative_prefix, i)
        val size = Vector.length keys
        fun loop ([], j, pos, absent, neg) =
              if j = size then finish prior pos absent (0.2 * neg)
              else loop ([], j + 1, pos, absent,
                         neg + RealVector.sub (negative_cells, j))
          | loop (rest as (f, weighted, missing) :: tail, j, pos, absent, neg) =
              if j = size then
                loop (tail, j, pos, absent + missing, neg)
              else case Int.compare (f, Vector.sub (keys, j)) of
                  LESS => loop (tail, j, pos, absent + missing, neg)
                | EQUAL => loop (tail, j + 1,
                    pos + weighted * RealVector.sub (positive, j), absent, neg)
                | GREATER => loop (rest, j + 1, pos, absent,
                    neg + RealVector.sub (negative_cells, j))
        (* Find the first exact match without walking its negative prefix.
           Missing query terms still accumulate in their original order.
           Once a match is found, the old merge owns every later operation;
           a suffix sum or prefix difference would change rounding. *)
        fun lower_bound f first =
          let fun seek lo hi = if lo=hi then lo else let
                val middle=lo+(hi-lo) div 2
              in if Vector.sub(keys,middle)<f then seek (middle+1) hi
                 else seek lo middle end
          in if first=size orelse f<=Vector.sub(keys,first) then first
             else seek (first+1) size end
        fun first_match [] _ absent =
              finish prior 0.0 absent (0.2*RealVector.sub(prefixes,size))
          | first_match (rest as (f,_,missing)::tail) first absent =
              let val j=lower_bound f first
              in if j<size andalso Vector.sub(keys,j)=f then
                  loop(rest,j,0.0,absent,RealVector.sub(prefixes,j))
                else first_match tail j (absent+missing)
              end
      in first_match prepared 0 0.0 end
    fun parts prior positive absent negative =
      {prior = prior, positive = positive, absent = absent,
       negative = negative, total = prior + positive + absent + negative}
    fun total prior positive absent negative =
      prior + positive + absent + negative
  in {parts = fn i=>score parts (Vector.sub(row_classes,i)),
      total = fn i=>score total (Vector.sub(row_classes,i)),
      class_total = score total} end

fun test_unguarded_parts
    (model as Model {baseline = Baseline {names, ...}, ...})
    goal name = Option.map (#parts (test_unguarded_query model goal))
      (Redblackmap.peek (names, name))

