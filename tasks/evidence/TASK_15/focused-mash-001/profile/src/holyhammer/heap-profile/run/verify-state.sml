val expected_count = valOf (Int.fromString (env "HHNB_STATE"))
open HolKernel aiLib
val forbidden = ["holyHammer", "hhNB", "hhNBData", "hhMash",
                 "hhDirectKnn", "hhMePo"]
val _ = if List.exists (fn x => List.exists (fn y => x = y) (Meta.loaded ()))
  forbidden then raise Fail "selector present in restored state" else ()
val initial = case !(Task12HeapFixture.payload) of
    SOME {state, ...} => hhLearnDelta.usage state
  | NONE => raise Fail "fixture state missing"
val _ = if #observations initial = expected_count andalso #documents initial = expected_count andalso
  #active initial = expected_count then () else raise Fail "restored dimensions differ"
