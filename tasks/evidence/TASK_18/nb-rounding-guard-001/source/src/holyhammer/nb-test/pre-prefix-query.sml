(* Frozen8f300bac38 query/getter; only private fixture names changed. *)
fun test_original_query
    (model as Model {classes, row_classes, weighted_negative, ...})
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
      in loop (prepared, 0, 0.0, 0.0, 0.0) end
    fun parts prior positive absent negative =
      {prior = prior, positive = positive, absent = absent,
       negative = negative, total = prior + positive + absent + negative}
    fun total prior positive absent negative =
      prior + positive + absent + negative
  in {parts = fn i=>score parts (Vector.sub(row_classes,i)),
      total = fn i=>score total (Vector.sub(row_classes,i)),
      class_total = score total} end

fun test_original_parts (model as Model {baseline = Baseline {names, ...}, ...})
    goal name = Option.map (#parts (test_original_query model goal))
      (Redblackmap.peek (names, name))

