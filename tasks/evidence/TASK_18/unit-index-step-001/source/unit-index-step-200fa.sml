    fun step (Meter {work,aggregate,...}) () = let
      val Work {index,...} = !work
      val Work {index=total,...} = !aggregate
      val _ = spend_index (!work) 1
    in if PolyML.pointerEq(index,total) then ()
       else spend_index (!aggregate) 1 end
