val owner = ref 17;
val weak = Weak.weak (SOME owner);
val _ = Weak.touch owner;
val _ = case !weak of SOME x => if PolyML.pointerEq(x,owner) then print "WEAK-API PASS\n" else raise Fail "identity" | NONE => raise Fail "live weak";
