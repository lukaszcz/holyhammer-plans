    fun chain EQUAL f = f () | chain x _ = x
    fun namecmp ((a,b),(c,d)) =
      chain (String.compare (b,d)) (fn () => String.compare (a,c))
    fun cmp_list cmp ([],[]) = EQUAL
      | cmp_list _ ([],_) = LESS | cmp_list _ (_,[]) = GREATER
      | cmp_list cmp (a::aa,b::bb) =
          chain (cmp (a,b)) (fn () => cmp_list cmp (aa,bb))
    fun tycmp (V a,V b) = String.compare (a,b)
      | tycmp (V _,_) = LESS | tycmp (_,V _) = GREATER
      | tycmp (T (a,b,x),T (c,d,y)) =
          chain (namecmp ((a,b),(c,d))) (fn () => cmp_list tycmp (x,y))
    fun rank (Free _) = 0 | rank (Bound _) = 1 | rank (Const _) = 2
      | rank (Apply _) = 3 | rank (Abs _) = 4
    fun termcmp (a,b) =
      if rank a <> rank b then Int.compare (rank a,rank b) else
      case (a,b) of
          (Free (x,t),Free (y,u)) =>
            chain (String.compare (x,y)) (fn () => tycmp (t,u))
        | (Bound (i,_),Bound (j,_)) => Int.compare (i,j)
        | (Const (a,b,t),Const (c,d,u)) =>
            chain (namecmp ((a,b),(c,d))) (fn () => tycmp (t,u))
        | (Apply (f,x,_),Apply (g,y,_)) =>
            chain (termcmp (f,g)) (fn () => termcmp (x,y))
        | (Abs (t,x,_),Abs (u,y,_)) =>
            chain (tycmp (t,u)) (fn () => termcmp (x,y))
        | _ => raise Fail "term comparator"
    val _ = if ordered termcmp (map tm hyps) then ()
            else raise Fail "noncanonical hypothesis order"
    val node_vector = Vector.fromList nodes
    val seen = Array.array (count,false)
    val next = ref 0
    fun visit id = let val n = nat id in
      if n >= count then raise Fail "node index" else
      if Array.sub(seen,n) then () else let
        val parts = frames (Vector.sub(node_vector,n))
        val refs = case parts of
            ["v",_] => [] | "t"::_::_::args => args
          | ["F",_,t] => [t] | ["B",_,t] => [t]
          | ["C",_,_,t] => [t] | ["A",x,y] => [x,y]
          | ["L",t,b] => [t,b] | _ => raise Fail "node shape"
        val _ = app visit refs
        val _ = if n = !next then () else raise Fail "noncanonical node order"
        val _ = next := !next + 1
        val _ = Array.update(seen,n,true)
      in () end end
    val _ = app visit (hyps @ [result])
    val _ = if !next=count then () else raise Fail "unreachable recipes"
