# Fixture-only staged injection, after both actual owner/aggregate debits.
# The owner calls this on staged source; no product flag or API is added.
def inject_exact_index_steps(source):
    old = '''    fun step (Meter {work,aggregate,...}) () = let
      val Work {index,...} = !work
      val Work {index=total,...} = !aggregate
      val _ = spend_index (!work) 1
    in if PolyML.pointerEq(index,total) then ()
       else spend_index (!aggregate) 1 end'''
    new = '''    val test_exact_index_step_remaining = ref 0
    fun step (Meter {work,aggregate,...}) () = let
      val Work {index,...} = !work
      val Work {index=total,...} = !aggregate
      val _ = spend_index (!work) 1
      val _ = if PolyML.pointerEq(index,total) then ()
        else spend_index (!aggregate) 1
    in if !test_exact_index_step_remaining=1 then
         (test_exact_index_step_remaining := 0; raise Interrupt)
       else if !test_exact_index_step_remaining>1 then
         test_exact_index_step_remaining :=
           !test_exact_index_step_remaining-1
       else () end'''
    assert source.count(old) == 1, 'exact V2 meter step anchor'
    return source.replace(old, new)
