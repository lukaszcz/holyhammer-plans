  fun new_recipe_graph live arities fuel descriptors
      active eager count reserve_native = let
    val live : live_validation option = live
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
    val recipes = Array.array (count, NONE : recipe option)
    val references = Array.array (count, NONE : (int * string list) option)
    (* Frame decoding is canonical and injective, so a sequence of exact
       atom IDs is an exact identity for its framed recipe. *)
    val (atom,_) = new_atom_index index_charge atom_hash 200000000 limit
    fun atom_key fields = map atom fields
    val (recipe_key,_) = new_key_index index_charge
      (numeric_key_hash index_charge) count 200000000
    (* Live types are built in recipe order from validated child types.
       Constant instances are checked once; no native goal is assembled. *)
    val native_types = Array.array
      (if active then count else 0, NONE : hol_type option)
    val live_type_ids = Array.array
      (if active andalso Option.isSome live then count else 0,
       NONE : int option)
    fun get i = let val n = nat i in
      if n < count then case Array.sub(recipes,n) of SOME v => v
        | NONE => raise Fail "forward" else raise Fail "node index" end
    fun ty i = case get i of Ty (t,_) => t | _ => raise Fail "type sort"
    fun tydepth i = case get i of Ty (_,d) => d | _ => raise Fail "type sort"
    fun tm i = case get i of Tm t => t | _ => raise Fail "term sort"
    fun typ (Free (_,t)) = t | typ (Bound (_,t)) = t
      | typ (Const (_,_,_,t)) = t
      | typ (Apply (_,_,t)) = t | typ (Abs (_,_,t)) = t
    fun native_type t = let
      val _ = charge ()
      val id = case t of V (i,_) => i | T (i,_,_,_,_) => i
    in if active andalso id >= 0 andalso id < count then
      case Array.sub (native_types,id) of SOME result => result
        | NONE => raise Fail "missing native type"
      else raise Fail "native type index" end
    (* Exact constructor readback, with no unmetered kernel type equality.
       Distinct but equal shared types consume fuel at every unfolded visit. *)
    fun same_native (a,b) = (charge ();
      if PolyML.pointerEq (a,b) then true else
      if Type.is_vartype a then Type.is_vartype b andalso
        same (Type.dest_vartype a,Type.dest_vartype b)
      else if Type.is_vartype b then false else let
        val {Thy=x,Tyop=y,Args=xs} = Type.dest_thy_type a
        val {Thy=u,Tyop=v,Args=ys} = Type.dest_thy_type b
      in same (x,u) andalso same (y,v) andalso same_args (xs,ys) end)
    and same_args (xs,ys) = (charge ();
      if PolyML.pointerEq (xs,ys) then true else case (xs,ys) of
          ([],[]) => true
        | (x::xx,y::yy) => same_native (x,y) andalso same_args (xx,yy)
        | _ => false)
    (* An unfolded-node upper bound also covers key child cells and the
       native value retained by the optional memo. Do not unfold its DAG. *)
    fun retained_cost t names =
      foldl (fn (s,n) => n + IntInf.fromInt (size s))
        (64 + 64 * type_work t) names
    fun memo_id t = let
      val i = case t of V (i,_) => i | T (i,_,_,_,_) => i
    in if i >= 0 andalso i < Array.length live_type_ids then
         Array.sub(live_type_ids,i) else NONE end
    fun memo_type t step = case t of
        V (_,name) => (step (); SOME (LiveVar name))
      | T (_,thy,name,args,_) => let
          fun ids [] acc = SOME (LiveType(thy,name,rev acc))
            | ids (t::ts) acc = (step (); case memo_id t of
                NONE => NONE | SOME i => ids ts (i::acc))
        in step (); ids args [] end
    fun validate_type id t = let
      val _ = charge ()
      val args' = case t of V _ => []
        | T (_,_,_,args,_) => map native_type args
      val amount = retained_cost t (case t of V (_,n) => [n]
        | T (_,thy,name,_,_) => [thy,name])
      val _ = reserve_native amount
      val entry = case live of NONE => NONE | SOME memo =>
        #type_entry memo amount (memo_type t)
      val found = case entry of SOME (_,SOME result) => SOME result
        | _ => NONE
      val result = case found of SOME (_,native) => native | NONE =>
        (case t of
          V (_,n) => input_hol "type variable" (fn () => Type.mk_vartype n)
        | T (_,thy,name,_,_) => input_hol "type constructor" (fn () =>
            Type.mk_thy_type {Thy=thy, Tyop=name, Args=args'}))
      (* Keep the original readback and its scan/expansion debits on hits.
         Only the already successful kernel constructor is omitted. *)
      val _ = case t of
          V (_,n) => if Type.is_vartype result andalso
              same (Type.dest_vartype result,n) then ()
              else raise Fail "type variable readback"
        | T (_,thy,name,_,_) => let
            val _ = if Type.is_vartype result then
                raise Fail "type constructor readback" else ()
            val {Thy,Tyop,Args} = Type.dest_thy_type result
            val _ = if same (Thy,thy) andalso same (Tyop,name) andalso
              same_args (Args,args') then ()
              else raise Fail "type constructor readback"
          in () end
      val shared = case found of SOME (i,_) => SOME i | NONE =>
        (case (live,entry) of (SOME memo,SOME (key,_)) =>
           #remember_type memo key amount result | _ => NONE)
      val _ = Array.update (native_types,id,SOME result)
      val _ = if Array.length live_type_ids=0 then () else
        Array.update(live_type_ids,id,shared)
    in () end
    fun validate_constant thy name typ = let
      (* Kernel ground/type matching can unfold even a cached compact type.
         Retain the corrected saturating precharge before every such call. *)
      val _ = charge_type typ
      val hty = native_type typ
      val amount = retained_cost typ [thy,name]
      val _ = reserve_native amount
      val entry = case live of NONE => NONE | SOME memo =>
        #constant_entry memo amount (fn step =>
          (step (); Option.map (fn i => (thy,name,i)) (memo_id typ)))
      val native = case entry of SOME (_,SOME native) => native | _ =>
        input_hol "constant" (fn () =>
          Term.mk_thy_const {Thy=thy,Name=name,Ty=hty})
      val {Thy=live_thy,Name=live_name,Ty=live_type} =
        Term.dest_thy_const native
      val _ = if same (live_thy,thy) andalso same (live_name,name) andalso
        same_native (live_type,hty) then () else raise Fail "constant readback"
      val _ = case (live,entry) of (SOME memo,SOME (key,NONE)) =>
        #remember_constant memo key amount native | _ => ()
    in () end
    fun node (wire, i) =
      define (map span_text (span_frames wire),#len wire,i)
    and define (parts,wire_bytes,i) = let
      val key = atom_key parts
      val (_,added) = recipe_key key (fn () => ())
      val _ = if added then () else raise Fail "duplicate recipe"
      val recipe = case parts of
          ["v",name] => let val typ = V (i,name)
            val _ = if eager then validate_type i typ else ()
          in Ty (typ,1) end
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
            val _ = if eager then
              (case Type.op_arity {Thy=thy,Tyop=name} of
                 SOME n => if n=length ts then () else raise Fail "type arity"
               | NONE => raise Fail "missing type") else ()
            val typ = type_recipe i thy name ts
            val _ = if eager then validate_type i typ else ()
          in Ty (typ,depth) end
        | ["F",name,t] => Tm (Free (name,ty t))
        | ["B",n,t] => Tm (Bound (nat n,ty t))
        | ["C",thy,name,t] => let val typ = ty t
            val _ = if eager then validate_constant thy name typ else ()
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
      val _ = Array.update(references,i,SOME (wire_bytes,refs))
    in i+1 end
    fun activate i = case get (Int.toString i) of
        Ty (t as V _,_) => validate_type i t
      | Ty (t as T (_,thy,name,args,_),_) =>
          (case Type.op_arity {Thy=thy,Tyop=name} of
             SOME n => if n=length args then () else raise Fail "type arity"
           | NONE => raise Fail "missing type";
           validate_type i t)
      | Tm (Const (_,thy,name,t)) => validate_constant thy name t
      | Tm _ => ()
    fun scope_roots (hyps,result) = let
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
    in app root hyps; root result end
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
    fun ordered_roots hyps = if ordered termcmp (map tm hyps) then ()
            else raise Fail "noncanonical hypothesis order"
    fun canonical_roots (hyps,result) = let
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
    in () end
  in {node=node,define=define,activate=activate,scope=scope_roots,
      ordered=ordered_roots,canonical=canonical_roots} end
