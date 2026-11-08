    (* Exact schema projections are shared by writer and layout indexes. *)
    fun arena_keys meter (descriptor_get:int -> descriptor) = let
      fun charge () = step meter ()
      fun compare_int (a,b) = (charge (); Int.compare(a,b))
      fun equal_vector (left,right) = let
        val n = Vector.length left
        fun loop i = i=n orelse
          (compare_int(Vector.sub(left,i),Vector.sub(right,i))=EQUAL andalso
           loop (i+1))
      in n=Vector.length right andalso loop 0 end
      val seed = Word.fromLargeInt 2166136261
      fun mix (h,n) = (charge ();
        Word.*(Word.xorb(h,Word.fromInt n),0w16777619))
      fun fixed tag values = foldl (fn (n,h) => mix(h,n))
        (mix(seed,tag)) values
      fun numbers h values = Vector.foldl (fn (n,h) => mix(h,n)) h values
    fun descriptor_hash ({compatibility,schema,...}:descriptor) =
      fixed 0 [compatibility,schema]
    fun descriptor_equal (a:descriptor,b:descriptor) =
      compare_int(#compatibility a,#compatibility b)=EQUAL andalso
      compare_int(#schema a,#schema b)=EQUAL
    fun type_hash (Var n) = fixed 0 [n]
      | type_hash (Oper(thy,name,args)) =
          numbers (fixed 1 [thy,name]) args
    fun type_equal (Var a,Var b) = compare_int(a,b)=EQUAL
      | type_equal (Oper(a,b,x),Oper(c,d,y)) =
          compare_int(a,c)=EQUAL andalso compare_int(b,d)=EQUAL andalso
          equal_vector(x,y)
      | type_equal _ = false
    fun term_hash value = case value of
        Free(n,t) => fixed 0 [n,t]
      | Bound(n,t) => fixed 1 [n,t]
      | Const(thy,n,t) => fixed 2 [thy,n,t]
      | Apply(f,x) => fixed 3 [f,x]
      | Abs(t,b) => fixed 4 [t,b]
    fun term_equal pair = case pair of
        (Free(a,b),Free(c,d)) =>
          compare_int(a,c)=EQUAL andalso compare_int(b,d)=EQUAL
      | (Bound(a,b),Bound(c,d)) =>
          compare_int(a,c)=EQUAL andalso compare_int(b,d)=EQUAL
      | (Const(a,b,t),Const(c,d,u)) =>
          compare_int(a,c)=EQUAL andalso compare_int(b,d)=EQUAL andalso
          compare_int(t,u)=EQUAL
      | (Apply(a,b),Apply(c,d)) =>
          compare_int(a,c)=EQUAL andalso compare_int(b,d)=EQUAL
      | (Abs(a,b),Abs(c,d)) =>
          compare_int(a,c)=EQUAL andalso compare_int(b,d)=EQUAL
      | _ => false
    fun goal_hash ({hypotheses,conclusion}:goal) =
      numbers (fixed 0 [conclusion]) hypotheses
    fun goal_equal (a:goal,b:goal) =
      compare_int(#conclusion a,#conclusion b)=EQUAL andalso
      equal_vector(#hypotheses a,#hypotheses b)
    fun binding_compatibility d = #compatibility (descriptor_get d)
    fun binding_hash ({descriptor,name,goal}:binding) =
      fixed 0 [binding_compatibility descriptor,name,goal]
    fun binding_equal (a:binding,b:binding) =
      compare_int(binding_compatibility (#descriptor a),
        binding_compatibility (#descriptor b))=EQUAL andalso
      compare_int(#name a,#name b)=EQUAL andalso
      compare_int(#goal a,#goal b)=EQUAL
    fun subject_hash (Anonymous g) = fixed 0 [g]
      | subject_hash (Saved b) = fixed 1 [b]
    fun subject_equal (Anonymous g,Anonymous h) =
          compare_int(g,h)=EQUAL
      | subject_equal (Saved b,Saved c) =
          compare_int(b,c)=EQUAL
      | subject_equal _ = false
    fun document_hash ({descriptor,subject,raw,...}:document) =
      numbers (mix(subject_hash subject,descriptor)) raw
    fun document_equal (a:document,b:document) =
      compare_int(#descriptor a,#descriptor b)=EQUAL andalso
      subject_equal(#subject a,#subject b) andalso
      equal_vector(#raw a,#raw b)
    in {descriptors=(descriptor_hash,descriptor_equal),
        types=(type_hash,type_equal),terms=(term_hash,term_equal),
        goals=(goal_hash,goal_equal),bindings=(binding_hash,binding_equal),
        documents=(document_hash,document_equal)} end
