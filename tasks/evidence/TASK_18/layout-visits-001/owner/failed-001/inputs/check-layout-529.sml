    fun check_layout meter
        ({atoms,types,terms,goals,bindings,documents,descriptors,rows}:arena) =
    let
      val keys = arena_keys meter (fn i => Vector.sub(descriptors,i))
      fun unique_view values (hash,equal) reason = let
        (* Only already-processed entries are authoritative for duplicate
           lookup. A suffix scan must never see this entry or future rows. *)
        val processed = ref 0
        val index = new_exact_index meter hash equal
          (fn i => table_sub(values,i)) (fn () => !processed)
        val _ = table_appi (fn (i,value) =>
          (case #find index value of SOME _ => raise Fail reason
           | NONE => (processed := i+1; #remember index i))) values
        val _ = #close index ()
      in () end
      fun unique values = unique_view (owned_table values)
      val _ = unique descriptors (#descriptors keys)
        "v2 duplicate table value"
      val _ = unique types (#types keys) "v2 duplicate table value"
      val _ = unique_view terms (#terms keys) "v2 duplicate table value"
      val _ = unique goals (#goals keys) "v2 duplicate table value"
      val _ = unique bindings (#bindings keys) "v2 duplicate table value"
      val _ = unique documents (#documents keys) "v2 duplicate document"
      val _ = cells meter (Vector.length types+table_length terms) 8
      val type_heights = Array.array (Vector.length types,0)
      val term_heights = Array.array (table_length terms,0)
      fun maximum values lookup = Vector.foldl
        (fn (i,n) => Int.max(n,lookup i)) 0 values
      val _ = Vector.appi (fn (i,value) => let
        val height = case value of Var _ => 1
          | Oper (_,_,args) => 1+maximum args
              (fn j => Array.sub(type_heights,j))
        val _ = if height <= 4096 then () else
          raise CodecFailure (Resource "type depth")
      in Array.update(type_heights,i,height) end) types
      fun th i = Array.sub(type_heights,i)
      fun mh i = Array.sub(term_heights,i)
      val _ = table_appi (fn (i,value) => let
        val height = 1+(case value of Free (_,t) => th t
          | Bound (_,t) => th t | Const (_,_,t) => th t
          | Apply (f,x) => Int.max(mh f,mh x)
          | Abs (t,b) => Int.max(th t,mh b))
        val _ = if height <= 4097 then () else
          raise CodecFailure (Resource "recipe depth")
      in Array.update(term_heights,i,height) end) terms
      val _ = release meter
        (32+8*(Vector.length types+table_length terms))
      (* Atom order is lexical; every other table is first-use postorder.
         Shared nodes are visited once, with depth bounded above beforehand. *)
      fun flags n = (cells meter n 8; Array.array(n,false))
      val ua=flags (Vector.length atoms)
      val ud=flags (Vector.length descriptors)
      val ut=flags (Vector.length types)
      val um=flags (table_length terms)
      val ug=flags (Vector.length goals)
      val ub=flags (Vector.length bindings)
      val uk=flags (Vector.length documents)
      val nd=ref 0 and nt=ref 0 and nm=ref 0
      val ng=ref 0 and nb=ref 0 and nk=ref 0
      fun atom i = Array.update(ua,i,true)
      fun first seen next i children =
        (step meter (); if Array.sub(seen,i) then () else
          (children ();
           if i= !next then () else raise Fail "v2 table order";
           next := !next+1; Array.update(seen,i,true)))
      fun descriptor i = first ud nd i (fn () => let
        val {compatibility,schema,witness} = Vector.sub(descriptors,i)
      in atom compatibility; atom schema; Option.app atom witness end)
      fun typ i = first ut nt i (fn () => case Vector.sub(types,i) of
          Var n => atom n
        | Oper (thy,name,args) =>
            (atom thy; atom name; Vector.app typ args))
      fun term i = first um nm i (fn () => case table_sub(terms,i) of
          Free (n,t) => (atom n; typ t) | Bound (_,t) => typ t
        | Const (thy,n,t) => (atom thy; atom n; typ t)
        | Apply (f,x) => (term f; term x) | Abs (t,b) => (typ t; term b))
      fun goal i = first ug ng i (fn () => let
        val {hypotheses,conclusion} = Vector.sub(goals,i)
      in Vector.app term hypotheses; term conclusion end)
      fun binding current i = let
        val {descriptor=d,name,goal=g} = Vector.sub(bindings,i)
        val {compatibility=c,...} = Vector.sub(descriptors,d)
        val {compatibility=expected,...} = Vector.sub(descriptors,current)
        val _ = if c=expected then () else raise Fail "v2 binding context"
      in first ub nb i (fn () =>
        (if d=current then () else raise Fail "v2 binding descriptor";
         atom name; goal g)) end
      fun document i = first uk nk i (fn () => let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
      in descriptor d;
         (case subject of Anonymous g => goal g | Saved b => binding d b);
         refs_app meter atom raw end)
      val _ = Vector.app (fn {document=d,premises,origins,...}:row => let
        val {descriptor=current,...} = Vector.sub(documents,d)
      in document d; Vector.app (binding current) premises;
         Vector.app atom origins end) rows
      val _ = if List.all (fn used => Array.all (fn x => x) used)
        [ua,ud,ut,um,ug,ub,uk] then () else raise Fail "v2 unused table value"
      val _ = release meter (7*32+8*(Vector.length atoms+
        Vector.length descriptors+Vector.length types+table_length terms+
        Vector.length goals+Vector.length bindings+Vector.length documents))
    in () end
