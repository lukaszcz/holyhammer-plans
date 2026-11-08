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
              val Meter {scratch,...} = meter
            in if 24>scratch_limit- !scratch then () else
              (scratch := !scratch+24;
               charged := !charged+24;
               Array.update(values,position,i::Array.sub(values,position));
               prefix := i+1) end
      fun close () = if !closed then () else
        (clear (); closed := true;
         case !registration of NONE => () | SOME cell => cell := NONE)
    in {find=find,remember=remember,close=close,indexed=fn () => !prefix} end
