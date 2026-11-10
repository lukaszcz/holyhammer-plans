fun captured_goal_text_budgeted_with
      ({visits,scan,output,scratch,depth} :
       {visits:int,scan:IntInf.int,output:int,scratch:IntInf.int,depth:int})
      (hs,c) = let
  val _ = if visits >= 0 andalso visits <= #visits captured_identity_limits
      andalso output >= 0 andalso output <= #output captured_identity_limits
      andalso scan >= 0 andalso scan <= #scan captured_identity_limits
      andalso scratch >= 0 andalso scratch <= 268435456
      andalso depth >= 0 andalso depth <= 4096 then ()
    else identity_resource "limits"
  val used = ref 0
  val scanned = ref (0 : IntInf.int)
  (* Monotone allocation reservations bound total scratch allocation, rather
     than claiming an exact live-heap size. Include traversal tasks, graph and
     map cells, and framing temporaries before the corresponding allocation. *)
  val allocated = ref (0 : IntInf.int)
  fun reserve amount =
    if amount < 0 orelse amount > scratch - !allocated then
      identity_resource "scratch"
    else allocated := !allocated+amount
  fun step () =
    if !used < visits then (reserve 64; used := !used+1)
    else identity_resource "visits"
  fun bytes n = let val amount = IntInf.fromInt n in
    step ();
    if n < 0 orelse amount > scan - !scanned then identity_resource "scan"
    else scanned := !scanned+amount
  end
  fun cells n = reserve (64 * IntInf.fromInt n)
  fun table n = let
    fun levels 0 k = k | levels n k = levels (n div 2) (k+1)
  in cells (3+2*levels n 0) end
  fun owned_map _ [] = []
    | owned_map f (x::xs) =
        (step (); cells 1; f x :: owned_map f xs)
  val _ = cells 32
  fun text_compare (a,b) = let
    val n = Int.min(size a,size b)
    fun loop i = if i=n then Int.compare(size a,size b) else let
      val amount = Int.min(2048,n-i)
      val _ = bytes amount
      val _ = bytes amount
      val order = Substring.compare
        (Substring.substring(a,i,amount),Substring.substring(b,i,amount))
    in if order=EQUAL then loop (i+amount) else order end
  in if PolyML.pointerEq(a,b) then EQUAL else loop 0 end
  fun framed_length (length,total) = let
    val _ = step ()
    val prefix = decimal_width length+1
  in if total > output orelse length > output-total orelse
        prefix > output-total-length then identity_resource "output"
     else total+length+prefix end
  fun sequence_length tag lengths =
    foldl framed_length (framed_length(size tag,0)) lengths
  fun text_length tag fields =
    foldl (fn (s,total) => framed_length(size s,total))
      (framed_length(size tag,0)) fields
  fun bseq tag fields = let
    val _ = step ()
    val length = text_length tag fields
    val _ = bytes length
    fun count [] n = n | count (_::xs) n = (step (); count xs (n+1))
    val _ = reserve (3 * IntInf.fromInt length)
    val _ = cells (count fields 4)
  in sequence tag fields end
  fun number i = (cells 1; decimal_text i)
  fun chain EQUAL next = next () | chain order _ = order
  fun lists compare ([],[]) = EQUAL
    | lists _ ([],_) = LESS | lists _ (_,[]) = GREATER
    | lists compare (a::aa,b::bb) =
        (step (); chain (compare(a,b)) (fn () => lists compare (aa,bb)))
  (* KernelSig orders immutable names before theories, then epochs. No
     recursive kernel Type.compare or Term.compare participates here. *)
  fun symbol_compare (a,b) =
    chain (text_compare(KernelSig.name_of a,KernelSig.name_of b)) (fn () =>
      chain (text_compare(KernelSig.seg_of a,KernelSig.seg_of b)) (fn () =>
        Int.compare(KernelSig.epoch_of a,KernelSig.epoch_of b)))
  datatype tyshape = TV of string | TO of KernelSig.kernelid * int list
  datatype tmshape = Free of string * int | Bound of int
    | Const of KernelSig.kernelid * int | Apply of int * int | Abs of int * int
  val types = ref (dempty Int.compare : (int,tyshape) Redblackmap.dict)
  val terms = ref (dempty Int.compare : (int,tmshape) Redblackmap.dict)
  val type_keys = ref (dempty text_compare)
  val term_keys = ref (dempty text_compare)
  val next_type = ref 0 and next_term = ref 0
  val type_depths = ref (dempty Int.compare)
  val type_pointers = ref ([] : (hol_type * int) list)
  val atom_pointers = ref ([] : (term * int) list)
  val large_names = ref false
  fun trim 0 _ = [] | trim _ [] = []
    | trim n (x::xs) = x :: trim (n-1) xs
  fun pointer _ [] = NONE
    | pointer t ((old,id)::rest) =
        (step (); if PolyML.pointerEq(t,old) then SOME id else pointer t rest)
  fun add_type key shape = case Redblackmap.peek(!type_keys,key) of
      SOME id => id
    | NONE => let val id = !next_type
        val height = case shape of TV _ => 1 | TO(_,args) =>
          1 + foldl (fn (i,n) => Int.max(n,dfind i (!type_depths))) 0 args
        val _ = if height <= 4096 then () else identity_resource "type depth"
        val _ = (table id; table id; table id; cells 2)
      in next_type := id+1; type_keys := dadd key id (!type_keys);
         types := dadd id shape (!types);
         type_depths := dadd id height (!type_depths); id end
  fun ty depth t = let val _ = step () in
    if depth >= 4096 then identity_resource "type depth" else
    case pointer t (!type_pointers) of SOME id =>
      if dfind id (!type_depths) <= 4096-depth then id
      else identity_resource "type depth"
    | NONE => let
      val id = if Type.is_vartype t then let val name = Type.dest_vartype t
          in cells 1; add_type (bseq "v" [name]) (TV name) end
        else let
          val {Tyop,Args,...} = Type.dest_thy_typeid t
          val args = owned_map (ty (depth+1)) Args
          val key = bseq "t" (KernelSig.seg_of Tyop :: KernelSig.name_of Tyop ::
            number (KernelSig.epoch_of Tyop) :: owned_map number args)
        in cells 1; add_type key (TO(Tyop,args)) end
      val _ = cells 65
      val _ = type_pointers := (t,id) :: trim 63 (!type_pointers)
    in id end
  end
  fun type_shape id = (step (); dfind id (!types))
  fun term_shape id = (step (); dfind id (!terms))
  fun intern key shape = case Redblackmap.peek(!term_keys,key) of SOME id => id
    | NONE => let val id = !next_term
        val _ = (table id; table id; cells 2)
      in next_term := id+1; term_keys := dadd key id (!term_keys);
         terms := dadd id shape (!terms); id end
  (* Atoms get temporary ordinals, with a bounded pointer-only shortcut.
     No native term/type equality or ordering runs in the writer callback. *)
  fun atom term = let val _ = step () in
    case pointer term (!atom_pointers) of SOME id => id | NONE => let
      val _ = cells 1
      val shape = if is_var term then let val (name,typ) = dest_var term
            val _ = if size name > output then large_names := true else ()
          in Free(name,ty 0 typ) end
        else let val {Name,Ty,...} = Term.dest_thy_constid term
          in Const(Name,ty 0 Ty) end
      val id = !next_term
      val _ = next_term := id+1
      val _ = (table id; cells 67)
      val _ = terms := dadd id shape (!terms)
      val _ = atom_pointers := (term,id) :: trim 63 (!atom_pointers)
    in id end
  end
  fun bound n = (cells 1; intern (bseq "B" [number n]) (Bound n))
  fun apply f x =
    (cells 1; intern (bseq "A" [number f,number x]) (Apply(f,x)))
  fun tycompare (a,b) = (step ();
    if a=b then EQUAL else case (type_shape a,type_shape b) of
        (TV x,TV y) => text_compare(x,y)
      | (TV _,_) => LESS | (_,TV _) => GREATER
      | (TO(x,xs),TO(y,ys)) => chain (symbol_compare(x,y))
          (fn () => lists tycompare (xs,ys)))
  fun abstraction (typ,body) =
    (cells 1; intern (bseq "L" [number typ,number body]) (Abs(typ,body)))
  fun same_var (left,right) = let
    val _ = step ()
    val (name,typ) = dest_var left
    val (other,other_typ) = dest_var right
  in text_compare(name,other)=EQUAL andalso
     tycompare(ty 0 typ,ty 0 other_typ)=EQUAL end
  fun checkpoint logical_depth =
    (step (); if logical_depth <= depth then ()
              else identity_resource "term depth")
  fun read term = Term.fold_raw_using checkpoint
    {var=atom,const=atom,bvar=bound,comb=fn (f,x) => apply f x,
     abs=fn (typ,body) => abstraction (ty 0 typ,body),same_var=same_var} term
  val hypotheses = owned_map read hs
  val conclusion = read c
  (* A binder's spelling is not part of the canonical identity. Only names
     reachable as FREE variables need the output bound, before comparison. *)
  val checked_names = ref (dempty Int.compare)
  fun check_names id = (step ();
    if dmem id (!checked_names) then () else
    (table (!next_term);
     checked_names := dadd id () (!checked_names);
     case term_shape id of Free(name,_) =>
         if size name <= output then () else identity_resource "output"
       | Apply(f,x) => (check_names f; check_names x)
       | Abs(_,body) => check_names body | _ => ()))
  val _ = if !large_names then List.app check_names (conclusion::hypotheses)
          else ()
  fun rank (Free _) = 0 | rank (Bound _) = 1 | rank (Const _) = 2
    | rank (Apply _) = 3 | rank (Abs _) = 4
  fun term_compare (a,b) = (step ();
    if a=b then EQUAL else let val x = term_shape a and y = term_shape b in
      if rank x <> rank y then Int.compare(rank x,rank y) else
      case (x,y) of
          (Free(n,t),Free(m,u)) => chain (text_compare(n,m))
            (fn () => tycompare(t,u))
        | (Bound i,Bound j) => Int.compare(i,j)
        | (Const(n,t),Const(m,u)) => chain (symbol_compare(n,m))
            (fn () => tycompare(t,u))
        | (Apply(f,x),Apply(g,y)) => chain (term_compare(f,g))
            (fn () => term_compare(x,y))
        | (Abs(t,x),Abs(u,y)) => chain (tycompare(t,u))
            (fn () => term_compare(x,y))
        | _ => raise CodecFailure (Internal "captured term comparator") end)
  fun dedup [] = [] | dedup [x] = [x]
    | dedup (x::(rest as y::_)) =
        (step (); if term_compare(x,y)=EQUAL then dedup rest else x::dedup rest)
  val _ = cells (4 * length hypotheses)
  val hypotheses = dedup (Listsort.sort term_compare hypotheses)
  val output_keys = ref (dempty text_compare)
  val definitions = ref []
  val next_output = ref 0 and output_bytes = ref 0
  val emitted_types = ref (dempty Int.compare)
  val emitted_terms = ref ([] : (int * int list * int) list)
  fun emit_node tag fields = let val text = bseq tag fields in
    case Redblackmap.peek(!output_keys,text) of SOME id => id
    | NONE => let
        val amount = decimal_width (size text) + 1 + size text
        val _ = if amount <= output - !output_bytes then ()
          else identity_resource "output"
        val id = !next_output
        val _ = (table id; cells 3)
      in next_output := id+1; output_bytes := !output_bytes+amount;
         output_keys := dadd text id (!output_keys);
         definitions := text :: !definitions; id end
  end
  fun emit_type t = (step (); cells 8;
    case Redblackmap.peek(!emitted_types,t) of SOME id => id | NONE => let
      val id = case type_shape t of TV name => emit_node "v" [name]
        | TO(id,args) => emit_node "t"
            (KernelSig.seg_of id :: KernelSig.name_of id ::
             owned_map (number o emit_type) args)
      val _ = table (!next_type)
    in emitted_types := dadd t id (!emitted_types); id end)
  fun env_type 0 (t::_) = t
    | env_type n (_::rest) = (step (); env_type (n-1) rest)
    | env_type _ [] = raise CodecFailure (Internal "captured bound scope")
  fun prior _ _ [] = NONE
    | prior t env ((old,saved,id)::rest) =
        (step (); if old=t andalso PolyML.pointerEq(env,saved) then SOME id
          else prior t env rest)
  fun emit env t = (step (); cells 8;
    case prior t env (!emitted_terms) of SOME id => id | NONE => let
      val id = case term_shape t of
          Free(name,typ) => emit_node "F" [name,number(emit_type typ)]
        | Bound n => emit_node "B" [number n,number(emit_type(env_type n env))]
        | Const(id,typ) => emit_node "C" [KernelSig.seg_of id,
            KernelSig.name_of id,number(emit_type typ)]
        | Apply(f,x) => emit_node "A" [number(emit env f),number(emit env x)]
        | Abs(typ,body) => let val typ' = emit_type typ
              val _ = cells 1
              val body' = emit (typ::env) body
            in emit_node "L" [number typ',number body'] end
      (* Only fully emitted nodes may shortcut later canonical traversal. *)
      val _ = cells 66
      val _ = emitted_terms := (t,env,id) :: trim 63 (!emitted_terms)
    in id end)
  val hypotheses = owned_map (number o emit []) hypotheses
  val conclusion = number (emit [] conclusion)
  val _ = cells (length (!definitions))
  val definitions = rev (!definitions)
  val nodes_length = text_length "nodes" definitions
  val hyp_length = text_length "hyp" hypotheses
  val _ = sequence_length "goal-dag"
    [nodes_length,hyp_length,size conclusion]
  (* Each bseq reserves all framed strings and concatenation buffers before
     construction; cumulative reservations include overlapping temporaries. *)
in bseq "goal-dag" [bseq "nodes" definitions,
     bseq "hyp" hypotheses,conclusion] end
