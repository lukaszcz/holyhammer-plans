    fun vector_list values = Vector.foldr op:: [] values
    fun check_layout meter
        ({atoms,types,terms,goals,bindings,documents,descriptors,rows}:arena) =
    let
      fun distinct values key_size key = let
        val charged = ref 4096
        val _ = reserve meter 4096
        val (intern,_) = new_key_index (step meter)
          (numeric_key_hash (step meter)) (Vector.length values) scratch_limit
        fun one value = let
          val n = key_size value
          val amount = 128+32*n
          val _ = reserve meter amount
          val _ = charged := !charged+amount
          val (_,added) = intern (key value) (fn () => ())
        in if added then () else raise Fail "v2 duplicate table value" end
        val _ = Vector.app one values
      in !charged end
      fun unique values size key =
        let val charged = distinct values size key
        in release meter charged end
      val _ = unique descriptors (fn _ => 2)
        (fn {compatibility,schema,...}:descriptor => [compatibility,schema])
      val _ = unique types
        (fn Var _ => 2 | Oper (_,_,args) => 3+Vector.length args)
        (fn Var n => [0,n] | Oper (thy,name,args) =>
          1::thy::name::vector_list args)
      val _ = unique terms
        (fn Const _ => 4 | _ => 3)
        (fn Free (n,t) => [0,n,t] | Bound (n,t) => [1,n,t]
          | Const (thy,n,t) => [2,thy,n,t] | Apply (f,x) => [3,f,x]
          | Abs (t,b) => [4,t,b])
      val _ = unique goals
        (fn {hypotheses,...}:goal => 1+Vector.length hypotheses)
        (fn {hypotheses,conclusion}:goal =>
          conclusion::vector_list hypotheses)
      val _ = unique bindings (fn _ => 3)
        (fn {descriptor,name,goal}:binding => [descriptor,name,goal])
      fun vector_compare (left,right) = let
        val n = Int.min(Vector.length left,Vector.length right)
        fun loop i = if i=n then
            Int.compare(Vector.length left,Vector.length right)
          else (step meter (); case Int.compare
            (Vector.sub(left,i),Vector.sub(right,i)) of
              EQUAL => loop (i+1) | order => order)
      in loop 0 end
      fun subject_compare (Anonymous x,Anonymous y) = Int.compare(x,y)
        | subject_compare (Saved x,Saved y) = Int.compare(x,y)
        | subject_compare (Anonymous _,Saved _) = LESS
        | subject_compare (Saved _,Anonymous _) = GREATER
      fun doc_compare (left:document,right:document) =
        (step meter (); case Int.compare(#descriptor left,#descriptor right) of
           EQUAL => (case subject_compare (#subject left,#subject right) of
             EQUAL => vector_compare (#raw left,#raw right) | order => order)
         | order => order)
      val _ = cells meter (Vector.length documents) 192
      val temporary = ref (dempty doc_compare)
      val _ = Vector.app (fn doc =>
        if dmem doc (!temporary) then raise Fail "v2 duplicate document"
        else temporary := dadd doc () (!temporary)) documents
      val _ = temporary := dempty doc_compare
      val _ = release meter (32+192*Vector.length documents)
      val _ = cells meter (Vector.length types+Vector.length terms) 8
      val type_heights = Array.array (Vector.length types,0)
      val term_heights = Array.array (Vector.length terms,0)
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
      val _ = Vector.appi (fn (i,value) => let
        val height = 1+(case value of Free (_,t) => th t
          | Bound (_,t) => th t | Const (_,_,t) => th t
          | Apply (f,x) => Int.max(mh f,mh x)
          | Abs (t,b) => Int.max(th t,mh b))
        val _ = if height <= 4097 then () else
          raise CodecFailure (Resource "recipe depth")
      in Array.update(term_heights,i,height) end) terms
      val _ = release meter
        (32+8*(Vector.length types+Vector.length terms))
      (* Atom order is lexical; every other table is first-use postorder.
         Shared nodes are visited once, with depth bounded above beforehand. *)
      fun flags n = (cells meter n 8; Array.array(n,false))
      val ua=flags (Vector.length atoms)
      val ud=flags (Vector.length descriptors)
      val ut=flags (Vector.length types)
      val um=flags (Vector.length terms)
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
      fun term i = first um nm i (fn () => case Vector.sub(terms,i) of
          Free (n,t) => (atom n; typ t) | Bound (_,t) => typ t
        | Const (thy,n,t) => (atom thy; atom n; typ t)
        | Apply (f,x) => (term f; term x) | Abs (t,b) => (typ t; term b))
      fun goal i = first ug ng i (fn () => let
        val {hypotheses,conclusion} = Vector.sub(goals,i)
      in Vector.app term hypotheses; term conclusion end)
      fun binding i = first ub nb i (fn () => let
        val {descriptor=d,name,goal=g} = Vector.sub(bindings,i)
      in descriptor d; atom name; goal g end)
      fun document i = first uk nk i (fn () => let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
      in descriptor d;
         (case subject of Anonymous g => goal g | Saved b => binding b);
         Vector.app atom raw end)
      val _ = Vector.app (fn {document=d,premises,origins,...}:row =>
        (document d; Vector.app binding premises; Vector.app atom origins)) rows
      val _ = if List.all (fn used => Array.all (fn x => x) used)
        [ua,ud,ut,um,ug,ub,uk] then () else raise Fail "v2 unused table value"
      val _ = release meter (7*32+8*(Vector.length atoms+
        Vector.length descriptors+Vector.length types+Vector.length terms+
        Vector.length goals+Vector.length bindings+Vector.length documents))
    in () end
    (* The legacy string table contains controls/origins, saved identities and
       document keys, not standalone goal strings. Binding/document grammar
       tags are disjoint and their checked structured tables are injective.
       Only arbitrary control atoms can equal a value from another category. *)
    fun logical_size meter
        ({atoms,descriptors,documents,bindings,rows,...}:arena)
        {binding,document,...} = let
      val _ = cells meter (Vector.length atoms) 8
      val controls = Array.array (Vector.length atoms,false)
      fun control i = Array.update(controls,i,true)
      val _ = Vector.app (fn {compatibility,schema,witness}:descriptor =>
        (control compatibility; control schema; Option.app control witness))
        descriptors
      val _ = Vector.app (fn {origins,...}:row => Vector.app control origins) rows
      fun find text = let
        fun search a b = if a=b then NONE else let
          val _ = step meter ()
          val middle = a+(b-a) div 2
        in case codec_string_compare (text,Vector.sub(atoms,middle)) of
            EQUAL => SOME middle | LESS => search a middle
          | GREATER => search (middle+1) b end
      in search 0 (Vector.length atoms) end
      val strings = ref 0 and string_bytes = ref (4:IntInf.int)
      fun add text = (strings := !strings+1;
        string_bytes := !string_bytes+4+IntInf.fromInt(size text))
      val _ = Vector.appi (fn (i,text) =>
        if Array.sub(controls,i) then add text else ()) atoms
      fun structured text = case find text of
          SOME i => if Array.sub(controls,i) then () else add text
        | NONE => add text
      val _ = Vector.appi (fn (i,_) => structured (binding i)) bindings
      val _ = Vector.appi (fn (i,_) => structured (document i)) documents
      val _ = if !strings <= 4194304 then () else
        raise CodecFailure (Resource "count")
      val descriptor_bytes = Vector.foldl
        (fn ({witness,...}:descriptor,n) => n+16+
          (if Option.isSome witness then 4 else 0)) (4:IntInf.int) descriptors
      fun row_size ({document=d,premises,origins,...}:row,n) = let
        val {subject,features,...} = Vector.sub(documents,d)
        val feature_bytes = Vector.foldl (fn (f,n) =>
          n+4+IntInf.fromInt(size (Int.toString f))) (0:IntInf.int) features
      in n+36+(case subject of Anonymous _ => 0 | Saved _ => 4)+feature_bytes+
        4*IntInf.fromInt(Vector.length premises+Vector.length origins) end
      val row_bytes = Vector.foldl row_size (4:IntInf.int) rows
      val size = 20+ !string_bytes+descriptor_bytes+row_bytes
      val _ = release meter (32+8*Vector.length atoms)
    in if size <= IntInf.fromInt limit then IntInf.toInt size
       else raise CodecFailure (Resource "wire") end
