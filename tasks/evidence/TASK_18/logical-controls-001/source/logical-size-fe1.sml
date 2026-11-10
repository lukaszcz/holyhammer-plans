    fun logical_size_by meter
        ({atoms,descriptors,documents,bindings,rows,...}:arena)
        key_length compare_key validate_key = let
      val _ = cells meter (Vector.length atoms) 8
      val controls = Array.array (Vector.length atoms,false)
      fun control i = Array.update(controls,i,true)
      val _ = Vector.app (fn {compatibility,schema,witness}:descriptor =>
        (control compatibility; control schema; Option.app control witness))
        descriptors
      val _ = Vector.app (fn {origins,...}:row =>
        Vector.app control origins) rows
      fun find key = let
        fun search a b = if a=b then NONE else let
          val _ = step meter ()
          val middle = a+(b-a) div 2
        in case compare_key (key,Vector.sub(atoms,middle)) of
            EQUAL => SOME middle | LESS => search a middle
          | GREATER => search (middle+1) b end
      in search 0 (Vector.length atoms) end
      val strings = ref 0 and string_bytes = ref (4:IntInf.int)
      fun add n = (strings := !strings+1;
        string_bytes := !string_bytes+4+IntInf.fromInt n)
      val _ = Vector.appi (fn (i,text) =>
        if Array.sub(controls,i) then add(size text) else ()) atoms
      fun structured key = (validate_key key;case find key of
          SOME i => if Array.sub(controls,i) then () else add(key_length key)
        | NONE => add(key_length key))
      val _ = Vector.appi (fn (i,_) => structured (false,i)) bindings
      val _ = Vector.appi (fn (i,_) => structured (true,i)) documents
      val _ = if !strings <= 4194304 then () else
        raise CodecFailure (Resource "count")
      val descriptor_bytes = Vector.foldl
        (fn ({witness,...}:descriptor,n) => n+16+
          (if Option.isSome witness then 4 else 0)) (4:IntInf.int) descriptors
      fun row_size ({document=d,premises,origins,...}:row,n) = let
        val {subject,features,...} = Vector.sub(documents,d)
        val feature_bytes = Vector.foldl (fn (f,n) =>
          n+4+IntInf.fromInt(decimal_width f)) (0:IntInf.int) features
      in n+36+(case subject of Anonymous _ => 0 | Saved _ => 4)+feature_bytes+
        4*IntInf.fromInt(Vector.length premises+Vector.length origins) end
      val row_bytes = Vector.foldl row_size (4:IntInf.int) rows
      val size = 20+ !string_bytes+descriptor_bytes+row_bytes
      val _ = release meter (32+8*Vector.length atoms)
    in if size <= IntInf.fromInt limit then IntInf.toInt size
       else raise CodecFailure (Resource "wire") end
