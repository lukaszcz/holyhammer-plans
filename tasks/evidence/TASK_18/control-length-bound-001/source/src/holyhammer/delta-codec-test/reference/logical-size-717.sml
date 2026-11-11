    fun test_original_compact_logical_size compact meter
        ({atoms,descriptors,documents,bindings,rows,...}:arena)
        key_length compare_key validate_key = let
      val _ = cells meter (Vector.length atoms) 8
      val controls = Array.array (Vector.length atoms,0)
      fun control i = Array.update(controls,i,1)
      val _ = Vector.app (fn {compatibility,schema,witness}:descriptor =>
        (control compatibility; control schema; Option.app control witness))
        descriptors
      val _ = Vector.app (fn {origins,...}:row =>
        Vector.app control origins) rows
      fun standard_hooks () =
        (PolyML.pointerEq (!codec_compare_bytes,spend_scan) andalso
         PolyML.pointerEq (!codec_compare_steps,spend_comparison)) orelse
        (PolyML.pointerEq (!codec_compare_bytes,codec_compare_bytes_noop)
         andalso PolyML.pointerEq
           (!codec_compare_steps,codec_compare_steps_noop))
      fun find fast count key = let
        fun search a b = if a=b then NONE else let
          val _ = step meter ()
          val middle = a+(b-a) div 2
        in case compare_key (key,Vector.sub(atoms,
            if fast then Array.sub(controls,middle) else middle)) of
            EQUAL => SOME middle | LESS => search a middle
          | GREATER => search (middle+1) b end
      in search 0 count end
      val strings = ref 0 and string_bytes = ref (4:IntInf.int)
      fun add n = (strings := !strings+1;
        string_bytes := !string_bytes+4+IntInf.fromInt n)
      (* The write prefix never passes the current atom, so unread marks
         survive. Reuse the existing string counter and charged array. *)
      val _ = Vector.appi (fn (i,text) =>
        if Array.sub(controls,i)=1 then
          (if compact then Array.update(controls,!strings,i) else ();
           add(size text)) else ()) atoms
      val control_count= !strings
      fun member i = if not compact then Array.sub(controls,i)=1 else let
        fun search a b = if a=b then false else let
          val middle=a+(b-a) div 2
          val saved=Array.sub(controls,middle)
        in if i=saved then true else if i<saved then search a middle
           else search (middle+1) b end
      in search 0 control_count end
      fun structured key = let
        val _=validate_key key
        (* Validation may change an observer. Decide only after it returns;
           custom comparisons retain the original all-atom search and its
           cache/debit transcript, even after earlier compact searches. *)
        val fast=compact andalso standard_hooks()
        val found=if fast then
            find true control_count key
          else find false (Vector.length atoms) key
      in case found of SOME i=>
          if fast orelse member i then () else add(key_length key)
        | NONE=>add(key_length key) end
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
