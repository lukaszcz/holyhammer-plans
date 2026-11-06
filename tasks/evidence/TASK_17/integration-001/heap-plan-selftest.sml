structure selftest = struct
val base = "/tmp/task17-authority-fix-kernel/src/num/termination/"
val arithmetic = ["Arith_cons", "Arith", "Exists_arith", "Gen_arith",
 "Instance", "Norm_arith", "Norm_bool", "Norm_ineqs", "numSimps", "Prenex",
 "Rationals", "RJBConv", "Sol_ranges", "Solve_ineqs", "Solve",
 "Sub_and_cond", "Sup_Inf", "Term_coeffs", "Theorems", "Thm_convs"]
val numdeps = map (fn n => base ^ n)
 ["../theories/numeralTheory", "../../tfl/src/Defn", "../numLib",
  "../../portableML/Streams"] @ map (fn n => base ^ "../arith/src/" ^ n)
  arithmetic
val bossdeps = ["listTheory", "pred_setTheory", "arithmeticTheory", "numLib",
 "pred_setLib", "pred_setSimps", "numSimps", "optionTheory", "RecordType",
 "rich_listTheory", "bossLib", "holTheory"]
fun record path = if String.isSuffix "Theory.sml" path then
  print ("PLAN=" ^ OS.Path.file path ^ "\n") else ()
val _ = List.app (Meta.loadPlan record) (numdeps @ bossdeps)
end
