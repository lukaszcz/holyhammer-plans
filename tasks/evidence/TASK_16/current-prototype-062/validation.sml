  (* Canonical frame validation for current fixture identities. *)
  fun frames s = let
    val _ = spend_bytes (size s)
    val pos = ref 0
    fun decimal a b = let
      val digits = String.substring (s,a,b-a)
    in case Int.fromString digits of SOME n =>
      if n >= 0 andalso Int.toString n = digits then n
      else raise Fail "noncanonical frame length"
      | NONE => raise Fail "frame length" end
    fun one () = let
      val a = !pos
      fun colon i = if i >= size s then raise Fail "frame colon"
        else if String.sub (s,i) = #":" then i else colon (i+1)
      val b = colon a
      val n = decimal a b
      val _ = if n <= size s-b-1 then () else raise Fail "frame bounds"
      val _ = pos := b+1+n
    in String.substring (s,b+1,n) end
    fun loop xs = if !pos = size s then rev xs else loop (one ()::xs)
  in loop [] end
  fun same (a,b) = prototype_string_compare (a,b)=EQUAL
  fun same_opt (NONE,NONE) = true
    | same_opt (SOME a,SOME b) = same (a,b)
    | same_opt _ = false
  fun fields tag s = case frames s of t::xs =>
        if same (t,tag) then xs else raise Fail "frame tag"
      | [] => raise Fail "empty frame"
  fun nat s = case Int.fromString s of SOME n =>
      if n >= 0 andalso Int.toString n = s then n else raise Fail "integer"
    | NONE => raise Fail "integer"
  fun ordered _ [] = true | ordered _ [_] = true
    | ordered cmp (a::(rest as b::_)) = cmp(a,b)=LESS andalso ordered cmp rest
  fun input_hol where_ action = action ()
    handle Feedback.HOL_ERR detail => raise PrototypeFailure
      (Malformed (where_ ^ ": " ^ Feedback.message_of detail))
  (* Test counters cover long type-name comparisons, not all parser work. *)
  val long_type_stats = ref (0,0)
  fun same_type_name (a,b) = let
    val before_bytes = case !byte_budget of SOME used => !used | NONE => 0
    val equal = prototype_string_compare (a,b)=EQUAL
    val after_bytes = case !byte_budget of SOME used => !used | NONE => 0
    val _ = if Int.min (size a,size b) < 4096 then () else let
      val (count,bytes) = !long_type_stats
      in long_type_stats := (count+1,bytes+after_bytes-before_bytes) end
  in equal end
  val binder_source = ref Term.genvar
  fun goal arities fuel descriptor active s = let
    datatype rty = V of string | T of string * string * rty list
    datatype rtm = Free of string * rty | Bound of int * rty
                 | Const of string * string * rty
                 | Apply of rtm * rtm * rty | Abs of rty * rtm * rty
    datatype recipe = Ty of rty * int | Tm of rtm
    fun charge () = (fuel := !fuel + 1;
      if !fuel <= 200000000 then ()
      else raise PrototypeFailure (Resource "scope work"))
    fun tysame (a,b) = (charge (); case (a,b) of
        (V x,V y) => same_type_name (x,y)
      | (T (a,b,x),T (c,d,y)) => same_type_name (a,c) andalso
          same_type_name (b,d) andalso
          length x=length y andalso ListPair.allEq tysame (x,y)
      | _ => false)
    val (nodes, hyps, result) = case fields "goal-dag" s of [a,b,c] =>
      (fields "nodes" a, fields "hyp" b, c) | _ => raise Fail "goal"
    val count = length nodes
    val _ = if count <= 4194304 then () else raise Fail "recipe limit"
    val recipes = Array.array (count, NONE : recipe option)
    val texts = ref (dempty prototype_string_compare)
    fun get i = let val n = nat i in
      if n < count then case Array.sub(recipes,n) of SOME v => v
        | NONE => raise Fail "forward" else raise Fail "node index" end
    fun ty i = case get i of Ty (t,_) => t | _ => raise Fail "type sort"
    fun tydepth i = case get i of Ty (_,d) => d | _ => raise Fail "type sort"
    fun tm i = case get i of Tm t => t | _ => raise Fail "term sort"
    fun typ (Free (_,t)) = t | typ (Bound (_,t)) = t
      | typ (Const (_,_,t)) = t
      | typ (Apply (_,_,t)) = t | typ (Abs (_,_,t)) = t
    fun holty t = (charge (); case t of
        V n => input_hol "type variable" (fn () => Type.mk_vartype n)
      | T (thy,name,args) => let val args' = map holty args in
          input_hol "type constructor" (fn () => Type.mk_thy_type
            {Thy=thy, Tyop=name, Args=args'}) end)
    fun node (wire, i) = let
      val _ = if dmem wire (!texts) then raise Fail "duplicate recipe"
              else texts := dadd wire () (!texts)
      val parts = frames wire
      val recipe = case parts of
          ["v",name] => Ty (V name,1)
        | "t"::thy::name::args => let
            val ts = map ty args
            val depth = 1 + foldl Int.max 0 (map tydepth args)
            val _ = if depth <= 4096 then ()
                    else raise PrototypeFailure (Resource "type depth")
            val arity_key = sequence "qualified-type" [descriptor,thy,name]
            val _ = case Redblackmap.peek (!arities,arity_key) of
                NONE => arities := dadd arity_key (length ts) (!arities)
              | SOME n => if n=length ts then () else raise Fail "foreign arity"
            val _ = if active then
              (case Type.op_arity {Thy=thy,Tyop=name} of
                 SOME n => if n=length ts then () else raise Fail "type arity"
               | NONE => raise Fail "missing type") else ()
          in Ty (T (thy,name,ts),depth) end
        | ["F",name,t] => Tm (Free (name,ty t))
        | ["B",n,t] => Tm (Bound (nat n,ty t))
        | ["C",thy,name,t] => let val typ = ty t
            val _ = if active then
              let val hty = holty typ in
                ignore (input_hol "constant" (fn () =>
                  Term.mk_thy_const {Thy=thy,Name=name,Ty=hty})) end
              else ()
          in Tm (Const (thy,name,typ)) end
        | ["A",f,x] => let val f' = tm f and x' = tm x
            val result = case typ f' of T ("min","fun",[d,r]) =>
                 if tysame (d,typ x') then r else raise Fail "application domain"
              | _ => raise Fail "application function"
          in Tm (Apply (f',x',result)) end
        | ["L",t,b] => let val arg = ty t and body = tm b
          in Tm (Abs (arg,body,T("min","fun",[arg,typ body]))) end
        | _ => raise Fail "node shape"
      val _ = Array.update(recipes,i,SOME recipe)
    in i+1 end
    val _ = foldl node 0 nodes
    val work = ref 0
    fun scope depth env t = let
      val _ = work := !work + 1
      val _ = charge ()
      val _ = if depth <= 4096 andalso
        depth <= 200000000 - !fuel then fuel := !fuel + depth
        else raise PrototypeFailure (Resource "scope depth/work")
      val _ = if !work <= 4194304 andalso depth <= 4096 then ()
              else raise PrototypeFailure (Resource "scope depth/work")
    in case t of
        Bound (i,typ) => if i < length env andalso tysame (List.nth(env,i),typ)
                         then () else raise Fail "unbound or mistyped"
      | Apply (f,x,_) => (scope (depth+1) env f; scope (depth+1) env x)
      | Abs (typ,b,_) => scope (depth+1) (typ::env) b
      | _ => () end
    fun root id = let val t = tm id
      val _ = if tysame (typ t,T("min","bool",[])) then ()
              else raise Fail "non-boolean goal"
    in scope 0 [] t end
    val _ = app root hyps
    val _ = root result
    fun chain EQUAL f = f () | chain x _ = x
    fun namecmp ((a,b),(c,d)) =
      chain (prototype_string_compare (b,d)) (fn () => prototype_string_compare (a,c))
    fun cmp_list cmp ([],[]) = EQUAL
      | cmp_list _ ([],_) = LESS | cmp_list _ (_,[]) = GREATER
      | cmp_list cmp (a::aa,b::bb) =
          chain (cmp (a,b)) (fn () => cmp_list cmp (aa,bb))
    fun tycmp pair = (charge (); case pair of
        (V a,V b) => prototype_string_compare (a,b)
      | (V _,_) => LESS | (_,V _) => GREATER
      | (T (a,b,x),T (c,d,y)) =>
          chain (namecmp ((a,b),(c,d))) (fn () => cmp_list tycmp (x,y)))
    fun rank (Free _) = 0 | rank (Bound _) = 1 | rank (Const _) = 2
      | rank (Apply _) = 3 | rank (Abs _) = 4
    fun termcmp (a,b) = (charge ();
      if rank a <> rank b then Int.compare (rank a,rank b) else
      case (a,b) of
          (Free (x,t),Free (y,u)) =>
            chain (prototype_string_compare (x,y)) (fn () => tycmp (t,u))
        | (Bound (i,_),Bound (j,_)) => Int.compare (i,j)
        | (Const (a,b,t),Const (c,d,u)) =>
            chain (namecmp ((a,b),(c,d))) (fn () => tycmp (t,u))
        | (Apply (f,x,_),Apply (g,y,_)) =>
            chain (termcmp (f,g)) (fn () => termcmp (x,y))
        | (Abs (t,x,_),Abs (u,y,_)) =>
            chain (tycmp (t,u)) (fn () => termcmp (x,y))
        | _ => raise Fail "term comparator")
    val _ = if ordered termcmp (map tm hyps) then ()
            else raise Fail "noncanonical hypothesis order"
    val node_vector = Vector.fromList nodes
    val seen = Array.array (count,false)
    val next = ref 0
    fun visit depth id = let val _ = charge ()
      val _ = if depth <= 4096 then ()
              else raise PrototypeFailure (Resource "recipe depth")
      val n = nat id in
      if n >= count then raise Fail "node index" else
      if Array.sub(seen,n) then () else let
        val parts = frames (Vector.sub(node_vector,n))
        val refs = case parts of
            ["v",_] => [] | "t"::_::_::args => args
          | ["F",_,t] => [t] | ["B",_,t] => [t]
          | ["C",_,_,t] => [t] | ["A",x,y] => [x,y]
          | ["L",t,b] => [t,b] | _ => raise Fail "node shape"
        val _ = app (visit (depth+1)) refs
        val _ = if n = !next then () else raise Fail "noncanonical node order"
        val _ = next := !next + 1
        val _ = Array.update(seen,n,true)
      in () end end
    val _ = app (visit 0) (hyps @ [result])
    val _ = if !next=count then () else raise Fail "unreachable recipes"
    val free_names = if active then Array.foldr (fn (r, acc) => case r of
        SOME (Tm (Free (name,_))) => dadd name () acc | _ => acc)
        (dempty prototype_string_compare) recipes else dempty prototype_string_compare
    fun native env names t = (charge (); case t of
        Free (name,typ) => let val hty = holty typ in
          input_hol "free variable" (fn () => Term.mk_var (name,hty)) end
      | Bound (n,_) => List.nth (env,n)
      | Const (thy,name,typ) =>
          let val hty = holty typ in input_hol "constant" (fn () =>
            Term.mk_thy_const {Thy=thy,Name=name,Ty=hty}) end
      | Apply (f,x,_) => let
          val f' = native env names f
          val x' = native env names x
        in input_hol "application" (fn () => Term.mk_comb (f',x')) end
      | Abs (typ,b,_) => let
          val hty = holty typ
          val proposed = #1 (Term.dest_var ((!binder_source) hty))
          fun fresh name = (charge (); spend_bytes (size name);
            if dmem name names then fresh (name ^ "'") else name)
          val chosen = fresh proposed
          val v = Term.mk_var (chosen,hty)
        val body = native (v::env) (dadd chosen () names) b
        in input_hol "abstraction" (fn () => Term.mk_abs (v,body)) end)
    (* A metered counterpart of goal_text, for already ordered hypotheses. *)
    fun bounded_goal_text (hs,c) = let
      val nodes = ref (dempty (fn (a,b) =>
        (charge (); prototype_string_compare (a,b))))
      val definitions = ref []
      val next = ref 0
      fun bf s = let val prefix = Int.toString (size s) ^ ":"
        val _ = spend_bytes (size prefix)
        val _ = spend_bytes (size s)
        in prefix ^ s end
      fun bseq tag xs = String.concat (map bf (tag::xs))
      fun node tag fields = let val text = bseq tag fields in
        case Redblackmap.peek (!nodes,text) of SOME id => id
        | NONE => let val id = Int.toString (!next)
          in next := !next+1; nodes := dadd text id (!nodes);
             definitions := text :: !definitions; id end end
      fun ty t = (charge ();
        if Type.is_vartype t then node "v" [Type.dest_vartype t]
        else let val {Thy,Tyop,Args} = Type.dest_thy_type t
          in node "t" (Thy::Tyop::map ty Args) end)
      fun eq_hol_type (a,b) = (charge ();
        if Type.is_vartype a then
          if Type.is_vartype b then let
            val x = Type.dest_vartype a and y = Type.dest_vartype b
            val _ = spend_bytes (size x)
            val _ = spend_bytes (size y)
          in x=y end else false
        else if Type.is_vartype b then false else let
          val {Tyop=x,Args=xs,...} = Type.dest_thy_typeid a
          val {Tyop=y,Args=ys,...} = Type.dest_thy_typeid b
          val {Thy=xt,Name=xn} = KernelSig.name_of_id x
          val {Thy=yt,Name=yn} = KernelSig.name_of_id y
          val _ = app (spend_bytes o size) [xt,xn,yt,yn]
        in KernelSig.id_compare (x,y)=EQUAL andalso
           length xs=length ys andalso ListPair.allEq eq_hol_type (xs,ys) end)
      fun eqvar (a,b) = let
        val (x,xt) = dest_var a and (y,yt) = dest_var b
        val _ = spend_bytes (size x)
        val _ = spend_bytes (size y)
      in x=y andalso eq_hol_type (xt,yt) end
      fun index _ [] = NONE
        | index v (b::bs) = (charge ();
            if eqvar (v,b) then SOME 0
            else Option.map (fn n => n+1) (index v bs))
      fun walk bound t = (charge ();
        if is_var t then let val (name,typ) = dest_var t in
          case index t bound of
              NONE => node "F" [name,ty typ]
            | SOME n => node "B" [Int.toString n,ty typ] end
        else if is_const t then let val {Thy,Name,Ty=typ} = dest_thy_const t
          in node "C" [Thy,Name,ty typ] end
        else if is_comb t then node "A"
          [walk bound (rator t),walk bound (rand t)]
        else let val (v,b) = dest_abs t
          in node "L" [ty (type_of v),walk (v::bound) b] end)
      (* The neutral comparator already checked order. Active symbols were
         resolved in this one fresh context, so same qualified names have
         the same kernel ID; its order is exactly the live Term.compare. *)
      val hypotheses = map (walk []) hs
      val conclusion = walk [] c
    in bseq "goal-dag" [bseq "nodes" (rev (!definitions)),
         bseq "hyp" hypotheses, conclusion] end
    val _ = if active then let
       val hs = map (native [] free_names o tm) hyps
       val c = native [] free_names (tm result)
       in if bounded_goal_text (hs,c) = s then ()
          else raise Fail "noncanonical goal" end else ()
  in () end
  fun saved arities fuel active compatibility s = case fields "saved-premise" s of
      [c,name,statement] =>
        if same (c,compatibility) andalso name<>"" then goal arities fuel compatibility active statement
        else raise Fail "saved compatibility/name"
    | _ => raise Fail "saved shape"
  fun document arities fuel active key compatibility schema subject features = let
    val (subj, fs) = case fields "document" key of [c,s,u,f] =>
      if same (c,compatibility) andalso same (s,schema) then (u, fields "features" f)
      else raise Fail "document context" | _ => raise Fail "document shape"
    val _ = if ordered prototype_string_compare fs andalso length fs <= #features limits
            then () else raise Fail "features"
    val actual = unique Int.compare (map hash_string fs)
    val _ = if actual = features then () else raise Fail "feature hashes"
    val _ = case (frames subj,subject) of
        (["anonymous",g],NONE) => goal arities fuel compatibility active g
      | (["saved",s],SOME expected) =>
          if same (s,expected) then saved arities fuel active compatibility s
          else raise Fail "saved subject"
      | _ => raise Fail "subject"
  in length fs end
