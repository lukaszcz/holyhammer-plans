structure selftest = struct
open HolKernel boolLib aiLib testutils
structure M = hhMePo
val plain : hhStature.stature =
  {simp=false,local_=false,def=false,induction=false}
fun expect label truth = (tprint label;
  if truth then OK () else die ("FAILED: " ^ label))
val _ = let
  val symbols = List.tabulate (271,fn i =>
    mk_var ("long_chain" ^ Int.toString i,bool))
  val chain_facts = List.tabulate (270,fn i =>
    {thmid="LongTheory.step" ^ Int.toString i,
     theory="Long" ^ Int.toString i,
     concl=mk_conj (List.nth (symbols,i),List.nth (symbols,i+1)),
     stature=plain})
  (* The delayed fact needs both an old relevant symbol and the final one.
     Losing old statuses at stamp wrap would leave it below the threshold. *)
  val delayed = {thmid="LongTheory.delayed",theory="LongDelayed",
    concl=list_mk_conj (List.tabulate (100,fn _ => hd symbols) @
      [List.nth (symbols,270)] @ List.tabulate (20,fn i =>
        mk_var ("delayed_noise" ^ Int.toString i,bool))),stature=plain}
  val context = M.make_context
    {current_theory="Fixture",facts=chain_facts @ [delayed]}
  val goal = ([],hd symbols)
  val _ = M.test_generation_steps := 0
  val actual = M.mepo_rank context goal 2000
  val steps = !M.test_generation_steps
  val original = M.mepo_rank_with_fudge M.default_fudge context goal 2000
  val _ = print ("WRAP DIAG steps=" ^ Int.toString steps ^
    " parity=" ^ Bool.toString (actual=original) ^
    " actual=" ^ Int.toString (length actual) ^
    " old=" ^ Int.toString (length original) ^
    " expected=" ^ Int.toString (length chain_facts+1) ^ "\n")
  in expect "real ranking crosses byte wrap with old relevance intact"
    (steps>255 andalso actual=original andalso
     actual=map #thmid chain_facts @ [#thmid delayed])
  end

end
