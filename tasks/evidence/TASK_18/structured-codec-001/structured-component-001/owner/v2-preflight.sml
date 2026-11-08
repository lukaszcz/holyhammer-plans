    (* This pass computes the retained admission bytes from lengths and exact
       structured IDs before constructing any complete compatibility key. *)
    fun payload_preflight meter
        ({atoms,documents,bindings,rows,...}:arena)
        ({binding_size,document_size,...}:materialized) = let
      val _ = cells meter (Vector.length bindings+Vector.length documents) 8
      val seen_bindings = Array.array(Vector.length bindings,false)
      val seen_documents = Array.array(Vector.length documents,false)
      val key_charge = ref 4096
      val _ = reserve meter 4096
      val (proof,_) = new_key_index (step meter)
        (numeric_key_hash (step meter)) (#observations limits) scratch_limit
      fun framed n = IntInf.fromInt(size (Int.toString n)+1)+IntInf.fromInt n
      fun check maximum n = if n <= IntInf.fromInt maximum then () else
        raise CodecFailure (Resource "semantic state")
      val payload = ref (0:IntInf.int)
      val incidences = ref (0:IntInf.int)
      fun row ({document=d,premises,origins,bytes,incidences=n,...}:row) = let
        val amount = 128+32*(Vector.length premises+1)
        val _ = reserve meter amount
        val _ = key_charge := !key_charge+amount
        val (_,added) = proof (d::vector_list premises) (fn () => ())
        val _ = if added then () else raise Fail "v2 duplicate proof"
        val {raw,...} = Vector.sub(documents,d)
        val expected = Vector.length raw*Vector.length premises
        val _ = if n=expected then () else raise Fail "incidences"
        val _ = check (#incidences limits) (IntInf.fromInt n)
        val _ = incidences := !incidences+IntInf.fromInt n
        val _ = check (#total_incidences limits) (!incidences)
        val origin_bytes = Vector.foldl (fn (i,total) =>
          total+framed (size (Vector.sub(atoms,i)))) (0:IntInf.int) origins
        fun premise (i,total) = if Array.sub(seen_bindings,i) then total else
          (Array.update(seen_bindings,i,true); total+framed(binding_size i))
        val premise_bytes = Vector.foldl premise (0:IntInf.int) premises
        val doc_bytes = if Array.sub(seen_documents,d) then 0 else
          (Array.update(seen_documents,d,true); IntInf.fromInt(document_size d))
        val _ = payload := !payload+IntInf.fromInt bytes+
          origin_bytes+premise_bytes+doc_bytes
        val _ = check (#payload_bytes limits) (!payload)
      in () end
      val _ = Vector.app row rows
      val _ = release meter (!key_charge+32+
        8*(Vector.length bindings+Vector.length documents))
    in IntInf.toInt (!payload) end
    local
      datatype prepared = Prepared of
        {arena:arena,view:materialized,legacy_size:int,payload:int,meter:meter}
    in
      fun prepare meter arena = let
        val _ = check_layout meter arena
        val view = materializer meter arena
        val payload = payload_preflight meter arena view
        val size = logical_size meter arena view
      in Prepared {arena=arena,view=view,legacy_size=size,
        payload=payload,meter=meter} end
      fun with_prepared (Prepared value) f = f value
    end
