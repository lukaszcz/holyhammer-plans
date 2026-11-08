(* Fixture-only oracle from reviewed 2647f4c8e4, with its resource fix. *)
  fun legacy_goal arities fuel descriptors active s = let
    val binder_source = ref Term.genvar
    val canonical_scan = ref (0 : IntInf.int)
    datatype rty = V of int * string
                 | T of int * string * string * rty list * IntInf.int
    datatype rtm = Free of string * rty | Bound of int * rty
                 | Const of int * string * string * rty
                 | Apply of rtm * rtm * rty | Abs of rty * rtm * rty
    datatype recipe = Ty of rty * int | Tm of rtm
    fun charge () = spend_expansion fuel 1
    fun index_charge () = spend_index fuel 1
    val Work {expansion=type_fuel,expansion_limit=type_limit,...} = fuel
    val type_cap = type_limit + 1
    fun type_work (V _) = 1 : IntInf.int
      | type_work (T (_,_,_,_,work)) = work
    (* Count the old unfolded holty traversal, including repeated DAG edges.
       Saturation bounds summary arithmetic before any kernel construction. *)
    fun type_recipe id thy name args = T (id,thy,name,args,
      foldl (fn (t,n) => IntInf.min (type_cap,n + type_work t)) 1 args)
    fun charge_type t = let val amount = type_work t in
      if amount > type_limit - !type_fuel then
        raise CodecFailure (Resource "expansion work")
      else type_fuel := !type_fuel + amount
    end
    fun tysame (a,b) = (charge (); case (a,b) of
        (V (_,x),V (_,y)) => same_type_name (x,y)
      | (T (_,a,b,x,_),T (_,c,d,y,_)) => same_type_name (a,c) andalso
          same_type_name (b,d) andalso
          length x=length y andalso ListPair.allEq tysame (x,y)
      | _ => false)
    val (nodes, hyps, result) = case fields "goal-dag" s of [a,b,c] =>
      (fields "nodes" a, fields "hyp" b, c) | _ => raise Fail "goal"
    val count = length nodes
    val _ = if count <= 4194304 then () else raise Fail "recipe limit"
    val recipes = Array.array (count, NONE : recipe option)
    val references = Array.array (count, NONE : (int * string list) option)
    (* Frame decoding is canonical and injective, so a sequence of exact
       atom IDs is an exact identity for its framed recipe. *)
    val (atom,_) = new_atom_index index_charge atom_hash 200000000 limit
    fun atom_key fields = map atom fields
    val (recipe_key,_) = new_key_index index_charge
      (numeric_key_hash index_charge) count 200000000
    (* Parsed recipe IDs are local exact identities. Cache only native types
       and validated constants; terms involving binders remain per visit. *)
    datatype native_recipe = NativeType of hol_type | NativeConst of term
    val native_recipes = Array.array
      (if active then count else 0, NONE : native_recipe option)
    fun get i = let val n = nat i in
      if n < count then case Array.sub(recipes,n) of SOME v => v
        | NONE => raise Fail "forward" else raise Fail "node index" end
    fun ty i = case get i of Ty (t,_) => t | _ => raise Fail "type sort"
    fun tydepth i = case get i of Ty (_,d) => d | _ => raise Fail "type sort"
    fun tm i = case get i of Tm t => t | _ => raise Fail "term sort"
    fun typ (Free (_,t)) = t | typ (Bound (_,t)) = t
      | typ (Const (_,_,_,t)) = t
      | typ (Apply (_,_,t)) = t | typ (Abs (_,_,t)) = t
    fun native_slot i =
      if active andalso i >= 0 andalso i < count then
        Array.sub (native_recipes,i)
      else raise Fail "native recipe index"
    fun native_type t = let
      val id = case t of V (i,_) => i | T (i,_,_,_,_) => i
      fun construct () = case t of
          V (_,n) => input_hol "type variable" (fn () => Type.mk_vartype n)
        | T (_,thy,name,args,_) => let val args' = map native_type args in
            input_hol "type constructor" (fn () => Type.mk_thy_type
              {Thy=thy, Tyop=name, Args=args'}) end
    in if id = ~1 then construct () else
      case native_slot id of
          SOME (NativeType result) => result
        | NONE => let val result = construct () in
            Array.update (native_recipes,id,SOME (NativeType result));
            result
          end
        | _ => raise Fail "native type sort"
    end
    (* Precharge before cache access as well as kernel calls: a compact type
       DAG can trigger an unfolded traversal inside kernel constant matching.
       Internal cache construction consumes this prepaid work only once. *)
    fun holty t = (charge_type t; native_type t)
    fun node (wire, i) = let
      val parts = frames wire
      val key = atom_key parts
      val (_,added) = recipe_key key (fn () => ())
      val _ = if added then () else raise Fail "duplicate recipe"
      val recipe = case parts of
          ["v",name] => Ty (V (i,name),1)
        | "t"::thy::name::args => let
            val ts = map ty args
            val depth = 1 + foldl Int.max 0 (map tydepth args)
            val _ = if depth <= 4096 then ()
                    else raise CodecFailure (Resource "type depth")
            fun register descriptor = let
              val arity_key = sequence "qualified-type" [descriptor,thy,name]
              in case Redblackmap.peek (!arities,arity_key) of
                  NONE => arities := dadd arity_key (length ts) (!arities)
                | SOME n => if n=length ts then ()
                            else raise Fail "foreign arity" end
            val _ = app register descriptors
            val _ = if active then
              (case Type.op_arity {Thy=thy,Tyop=name} of
                 SOME n => if n=length ts then () else raise Fail "type arity"
               | NONE => raise Fail "missing type") else ()
          in Ty (type_recipe i thy name ts,depth) end
        | ["F",name,t] => Tm (Free (name,ty t))
        | ["B",n,t] => Tm (Bound (nat n,ty t))
        | ["C",thy,name,t] => let val typ = ty t
            val _ = if active then
              let val hty = holty typ
                  val native = input_hol "constant" (fn () =>
                    Term.mk_thy_const {Thy=thy,Name=name,Ty=hty})
              in Array.update (native_recipes,i,SOME (NativeConst native)) end
              else ()
          in Tm (Const (i,thy,name,typ)) end
        | ["A",f,x] => let val f' = tm f and x' = tm x
            val result = case typ f' of T (_,"min","fun",[d,r],_) =>
                 if tysame (d,typ x') then r
                 else raise Fail "application domain"
              | _ => raise Fail "application function"
          in Tm (Apply (f',x',result)) end
        | ["L",t,b] => let val arg = ty t and body = tm b
          in Tm (Abs (arg,body,type_recipe ~1 "min" "fun" [arg,typ body])) end
        | _ => raise Fail "node shape"
      val _ = Array.update(recipes,i,SOME recipe)
      (* Keep the validated references for the canonical-order walk.  The
         walk still accounts for the original frame read at its usual point. *)
      val refs = case parts of
          ["v",_] => [] | "t"::_::_::args => args
        | ["F",_,t] => [t] | ["B",_,t] => [t]
        | ["C",_,_,t] => [t] | ["A",x,y] => [x,y]
        | ["L",t,b] => [t,b] | _ => raise Fail "node shape"
      val _ = Array.update(references,i,SOME (size wire,refs))
    in i+1 end
    val _ = foldl node 0 nodes
    val work = ref 0
    fun scope depth env t = let
      val _ = work := !work + 1
      val _ = charge ()
      val _ = if depth <= 4096 then spend_expansion fuel depth
        else raise CodecFailure (Resource "scope depth/work")
      val _ = if !work <= 4194304 andalso depth <= 4096 then ()
              else raise CodecFailure (Resource "scope depth/work")
    in case t of
        Bound (i,typ) => if i < length env andalso tysame (List.nth(env,i),typ)
                         then () else raise Fail "unbound or mistyped"
      | Apply (f,x,_) => (scope (depth+1) env f; scope (depth+1) env x)
      | Abs (typ,b,_) => scope (depth+1) (typ::env) b
      | _ => () end
    fun root id = let val t = tm id
      val _ = if tysame (typ t,type_recipe ~1 "min" "bool" []) then ()
              else raise Fail "non-boolean goal"
    in scope 0 [] t end
    val _ = app root hyps
    val _ = root result
    fun chain EQUAL f = f () | chain x _ = x
    fun namecmp ((a,b),(c,d)) =
      chain (codec_string_compare (b,d)) (fn () => codec_string_compare (a,c))
    fun cmp_list cmp ([],[]) = EQUAL
      | cmp_list _ ([],_) = LESS | cmp_list _ (_,[]) = GREATER
      | cmp_list cmp (a::aa,b::bb) =
          chain (cmp (a,b)) (fn () => cmp_list cmp (aa,bb))
    fun tycmp pair = (charge (); case pair of
        (V (_,a),V (_,b)) => codec_string_compare (a,b)
      | (V _,_) => LESS | (_,V _) => GREATER
      | (T (_,a,b,x,_),T (_,c,d,y,_)) =>
          chain (namecmp ((a,b),(c,d))) (fn () => cmp_list tycmp (x,y)))
    fun rank (Free _) = 0 | rank (Bound _) = 1 | rank (Const _) = 2
      | rank (Apply _) = 3 | rank (Abs _) = 4
    fun termcmp (a,b) = (charge ();
      if rank a <> rank b then Int.compare (rank a,rank b) else
      case (a,b) of
          (Free (x,t),Free (y,u)) =>
            chain (codec_string_compare (x,y)) (fn () => tycmp (t,u))
        | (Bound (i,_),Bound (j,_)) => Int.compare (i,j)
        | (Const (_,a,b,t),Const (_,c,d,u)) =>
            chain (namecmp ((a,b),(c,d))) (fn () => tycmp (t,u))
        | (Apply (f,x,_),Apply (g,y,_)) =>
            chain (termcmp (f,g)) (fn () => termcmp (x,y))
        | (Abs (t,x,_),Abs (u,y,_)) =>
            chain (tycmp (t,u)) (fn () => termcmp (x,y))
        | _ => raise Fail "term comparator")
    val _ = if ordered termcmp (map tm hyps) then ()
            else raise Fail "noncanonical hypothesis order"
    val seen = Array.array (count,false)
    val next = ref 0
    fun visit depth id = let val _ = charge ()
      val _ = if depth <= 4096 then ()
              else raise CodecFailure (Resource "recipe depth")
      val n = nat id in
      if n >= count then raise Fail "node index" else
      if Array.sub(seen,n) then () else let
        val (bytes,refs) = case Array.sub(references,n) of
            SOME value => value | NONE => raise Fail "node shape"
        val _ = spend_bytes bytes
        val _ = app (visit (depth+1)) refs
        val _ = if n = !next then () else raise Fail "noncanonical node order"
        val _ = next := !next + 1
        val _ = Array.update(seen,n,true)
      in () end end
    val _ = app (visit 0) (hyps @ [result])
    val _ = if !next=count then () else raise Fail "unreachable recipes"
    val free_names = if active then Array.foldr (fn (r, acc) => case r of
        SOME (Tm (Free (name,_))) => dadd name () acc | _ => acc)
        (dempty codec_string_compare) recipes else dempty codec_string_compare
    fun native env names t = (charge (); case t of
        Free (name,typ) => let val hty = holty typ in
          input_hol "free variable" (fn () => Term.mk_var (name,hty)) end
      | Bound (n,_) => List.nth (env,n)
      | Const (i,_,_,typ) =>
          (charge_type typ;
           case native_slot i of
              SOME (NativeConst result) => result
            | _ => raise Fail "missing validated constant")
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
      val (node_key,_) = new_key_index index_charge
        (numeric_key_hash index_charge) count 200000000
      val definitions = ref []
      val next = ref 0
      val bseq = bounded_sequence
      fun node tag fields = let
        val key = atom_key (tag::fields)
        fun make () = let val id = Int.toString (!next)
              val text = bseq tag fields
          in next := !next+1; definitions := text :: !definitions; id end
      in #1 (node_key key make) end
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
       val generated = bounded_goal_text (hs,c)
       val prior_scan = scan_used ()
       val equal = codec_string_compare (generated,s)=EQUAL
       val _ = canonical_scan := !canonical_scan + (scan_used () - prior_scan)
       in if equal then () else raise Fail "noncanonical goal" end else ()
  in () end
