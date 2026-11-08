    datatype meter = Meter of
      {scratch:int ref,peak:int ref,output:int ref,
       work:work ref,aggregate:work ref,
       payload:int ref,source:int ref,
       evictions:((unit -> unit) option ref) list ref}
    val scratch_limit = 33554432
    fun new_meter () = let val work = ref (new_work limit) in Meter
      {scratch=ref 0,peak=ref 0,output=ref 0,work=work,aggregate=work,
       payload=ref 0,source=ref 0,evictions=ref []} end
    fun owner_meter
        (Meter {scratch,peak,output,aggregate,payload,source,evictions,...}) =
      Meter
      {scratch=scratch,peak=peak,output=output,payload=payload,source=source,
       work=ref (new_work limit),aggregate=aggregate,evictions=evictions}
    fun step (Meter {work,aggregate,...}) () = let
      val Work {index,...} = !work
      val Work {index=total,...} = !aggregate
      val _ = spend_index (!work) 1
    in if PolyML.pointerEq(index,total) then ()
       else spend_index (!aggregate) 1 end
    fun reconcile_work
        (Work {index,expansion,...}) bytes = let
      val Work {index_limit,expansion_limit,...} = new_work bytes
      val _ = if !index <= index_limit then () else
        raise CodecFailure (Resource "index work")
      val _ = if !expansion <= expansion_limit then () else
        raise CodecFailure (Resource "expansion work")
    in Work {index=index,expansion=expansion,
      index_limit=index_limit,expansion_limit=expansion_limit} end
    fun owner_work (Meter {work,...}) bytes = let
      val bounded = reconcile_work (!work) bytes
      val _ = work := bounded
    in bounded end
    fun reconcile_total (Meter {aggregate,...}) bytes =
      aggregate := reconcile_work (!aggregate) bytes
    fun reserve (Meter {scratch,peak,evictions,...}) amount = let
      val _ = if amount<0 orelse amount>scratch_limit then
        raise CodecFailure (Resource "v2 scratch") else ()
      val _ = if amount<=scratch_limit- !scratch then () else
        app (fn cell => case !cell of NONE => () | SOME clear => clear ())
          (!evictions)
    in if amount>scratch_limit- !scratch then
         raise CodecFailure (Resource "v2 scratch")
       else (scratch := !scratch+amount;
             peak := Int.max(!peak,!scratch)) end
    fun optional_cells (meter as Meter {scratch,...}) count bytes = let
      val amount = IntInf.fromInt count*IntInf.fromInt bytes+32
    in if count<0 orelse amount>IntInf.fromInt(scratch_limit- !scratch)
       then false else (reserve meter (IntInf.toInt amount); true) end
    fun output (Meter {output,...}) amount =
      if amount < 0 orelse amount > 2147483647 - !output then
        raise CodecFailure (Resource "expanded bytes")
      else (output := !output+amount; spend_bytes amount)
    fun claim_source (Meter {source,...}) amount =
      if amount<0 orelse amount>IntInf.fromInt(limit- !source) then
        raise CodecFailure (Resource "wire")
      else source := !source+IntInf.toInt amount
    fun claim_payload (Meter {payload,...}) amount =
      if amount<0 orelse amount> #payload_bytes limits- !payload then
        raise CodecFailure (Resource "semantic state")
      else payload := !payload+amount
    fun release (Meter {scratch,...}) amount =
      if amount >= 0 andalso amount <= !scratch then
        scratch := !scratch-amount
      else raise CodecFailure (Internal "v2 scratch release")
    fun cells meter count bytes = let
      val n = IntInf.fromInt count * IntInf.fromInt bytes + 32
    in if count < 0 orelse n > IntInf.fromInt scratch_limit then
         raise CodecFailure (Resource "v2 scratch")
       else reserve meter (IntInf.toInt n) end
    (* Optional ID buckets cover exactly [0,indexed). The immutable values
       stay in their authoritative store. No key/edge vector is duplicated.
       Hash/equal/get only inspect values and debit work; they do not reserve
       scratch. A mandatory reservation may evict buckets between operations. *)
    fun new_exact_index meter hash equal get length = let
      val prefix = ref 0
      val buckets = ref (NONE : int list array option)
      val charged = ref 0
      val registration = ref (NONE : (unit -> unit) option ref option)
      val closed = ref false
      fun clear () =
        (buckets := NONE; prefix := 0;
         release meter (!charged); charged := 0)
      val _ = if optional_cells meter 256 8 then let
          val _ = charged := 2080
        in if optional_cells meter 1 64 then let
            val values = Array.array(256,[] : int list)
            val cell = ref (SOME clear)
            val Meter {evictions,...} = meter
            val _ = buckets := SOME values
            val _ = registration := SOME cell
          in evictions := cell:: !evictions end
          else clear () end else ()
      fun scan value i = if i=length () then NONE else
        (step meter ();
         if equal(value,get i) then SOME i else scan value (i+1))
      fun find value =
        if !closed then raise CodecFailure (Internal "closed exact index")
        else case !buckets of NONE => scan value 0 | SOME values => let
          val _ = step meter ()
          val position = slot (hash value)
          fun seek [] = scan value (!prefix)
            | seek (i::rest) = (step meter ();
                if equal(value,get i) then SOME i else seek rest)
        in seek (Array.sub(values,position)) end
      fun remember i =
        if !closed then raise CodecFailure (Internal "closed exact index")
        else if i<> !prefix then () else case !buckets of NONE => ()
          | SOME values => let
              val _ = step meter ()
              val position = slot (hash (get i))
              (* This optional room check never evicts. Borrow the old bucket
                 only afterwards, so no released bucket remains live. *)
              val Meter {scratch,peak,...} = meter
            in if 24>scratch_limit- !scratch then () else
              (scratch := !scratch+24;
               peak := Int.max(!peak,!scratch);
               charged := !charged+24;
               Array.update(values,position,i::Array.sub(values,position));
               prefix := i+1) end
      fun close () = if !closed then () else
        (clear (); closed := true;
         case !registration of NONE => () | SOME cell => cell := NONE)
    in {find=find,remember=remember,close=close,indexed=fn () => !prefix} end
