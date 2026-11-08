  type 'a encoding_table = {length:int,sub:int -> 'a}
  type encoding_atom = {text:string,original:int}
  datatype v2_encoding = V2Encoding of
    {atoms:encoding_atom encoding_table,
     descriptors:V2Syntax.descriptor encoding_table,
     types:V2Syntax.typ encoding_table,terms:V2Syntax.term encoding_table,
     goals:V2Syntax.goal encoding_table,
     bindings:V2Syntax.binding encoding_table,
     documents:V2Syntax.document encoding_table,
     rows:V2Syntax.row encoding_table,
     atom_id:int -> int,bytes:int,meter:V2Syntax.meter,close:unit -> unit}

  (* Existing state admission bounds the source identities before planning.
     Each required value is count/physical/source bounded before adoption;
     candidate values and all optional indexes retain scratch accounting. *)
  fun build_v2 meter witness
      (State {observations,bytes=state_bytes,incidences=state_incidences,...}) =
    let
    fun step () = V2Syntax.step meter ()
    fun reserve n = V2Syntax.reserve meter n
    fun fail why = raise Fail ("v2 encode " ^ why)
    fun resource why = raise CodecFailure (Resource ("v2 encode " ^ why))
    val _ = if state_bytes>=0 andalso state_bytes<= #payload_bytes limits
      andalso state_incidences>=0 andalso
      state_incidences<= #total_incidences limits then ()
      else resource "state quotas"
    val physical = ref 52 (* header/CRC and eight table counts *)
    fun wire_bytes amount = if amount<0 orelse amount>limit- !physical then
        resource "wire" else physical := !physical+amount
    fun source_bytes used maximum amount =
      if amount<0 orelse amount>maximum- !used then
        resource "source logical bytes" else used := !used+amount
    val node_source = ref 0
    val atom_source = ref 0
    val goal_source = ref 0
    val binding_source = ref 0
    val document_source = ref 0
    fun compare_int (a,b) = (step (); Int.compare(a,b))
    fun compare_text pair = (step (); codec_string_compare pair)
    fun compare_span pair = (step (); span_compare pair)
    fun equal_vector (left,right) = let
      val n = Vector.length left
      fun loop i = i=n orelse
        (compare_int(Vector.sub(left,i),Vector.sub(right,i))=EQUAL andalso
         loop (i+1))
    in n=Vector.length right andalso loop 0 end
    val seed = Word.fromLargeInt 2166136261
    fun mix (h,n) = (step ();
      Word.*(Word.xorb(h,Word.fromInt n),0w16777619))
    fun fixed tag values = foldl (fn (n,h) => mix(h,n))
      (mix(seed,tag)) values
    fun numbers h values = Vector.foldl (fn (n,h) => mix(h,n)) h values
    fun table maximum hash equal encoded used source_limit guard = let
      val store = V2Syntax.new_store meter maximum
      val index = V2Syntax.new_exact_index meter hash equal
        (#sub store) (#length store)
      fun intern source temporary make = let
        val _ = reserve temporary
        val value = make ()
      in case #find index value of SOME id =>
          (V2Syntax.release meter temporary; id)
        | NONE => let
            val _ = if #length store ()<maximum then () else
              resource "table count"
            val _ = guard ()
            val _ = source_bytes used source_limit source
            val _ = wire_bytes (encoded value)
            val id = #push store value
            (* The candidate is now the authoritative required record. *)
            val _ = V2Syntax.release meter temporary
            val _ = #remember index id
          in id end end
    in {intern=intern,find= #find index,sub= #sub store,
        length= #length store,view= #view store,update= #update store,
        close_index= #close index,discard= #discard store} end
    fun atom_equal (a:encoding_atom,b:encoding_atom) =
      compare_text(#text a,#text b)=EQUAL
    val atoms = table 4194304 (atom_hash o #text) atom_equal
      (fn {text,...}:encoding_atom => 4+size text)
      atom_source (state_bytes+16777216) (fn () => ())
    fun atom value = #intern atoms (size value) 64 (fn () =>
      {text=value,original= #length atoms ()}:encoding_atom)
    fun atom_text i = #text (#sub atoms i)
    fun view s = {owner=s,start=0,len=size s}:frame_span
