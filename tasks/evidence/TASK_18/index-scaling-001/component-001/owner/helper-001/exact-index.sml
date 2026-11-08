    (* Full hashes are hints: matching hints still require exact equality.
       ID coverage is the complete prefix [0,indexed). Misses scan its suffix;
       absent/evicted buckets scan every authoritative value. *)
    fun new_exact_index meter hash equal get length = let
      val prefix = ref 0
      val buckets = ref (NONE : (Word.word * int) list array option)
      val charged = ref 0
      val registration = ref (NONE : (unit -> unit) option ref option)
      val closed = ref false
      fun clear () =
        (buckets := NONE; prefix := 0;
         release meter (!charged); charged := 0)
      val _ = if optional_cells meter 256 8 then let
          val _ = charged := 2080
        in if optional_cells meter 1 64 then let
            val values = Array.array(256,[] : (Word.word * int) list)
            val cell = ref (SOME clear)
            val Meter {evictions,...} = meter
            val _ = buckets := SOME values
            val _ = registration := SOME cell
          in evictions := cell:: !evictions end
          else clear () end else ()
      fun position width h =
        Word.toInt(Word.andb(h,Word.fromInt(width-1)))
      fun room amount = let val Meter {scratch,peak,...} = meter in
        if amount<0 orelse amount>scratch_limit- !scratch then false else
          (scratch := !scratch+amount; peak := Int.max(!peak,!scratch); true)
      end
      fun work_room amount = let
        val Meter {work,aggregate,...} = meter
        val Work {index,index_limit,...} = !work
        val Work {index=total,index_limit=total_limit,...} = !aggregate
        val needed = IntInf.fromInt amount
      in needed<=index_limit- !index andalso
         (PolyML.pointerEq(index,total) orelse needed<=total_limit- !total)
      end
      (* No old bucket escapes this helper. Reuse hash/ID pairs but copy each
         list cell, accounting for OLD+NEW arrays and cells before allocation.
         Optional failure leaves the original index/prefix completely valid. *)
      fun replacement () = case !buckets of NONE => NONE | SOME old => let
        val width = Array.length old
        val n = !prefix
      in if n<2*width orelse width>scratch_limit div 16 then NONE else let
        val next = 2*width
        val amount = 32+8*next+24*n
        val visits = next+width+n
      in if not(work_room visits) orelse not(room amount) then NONE else let
        val built = Exn.capture (fn () => let
          val values = Array.tabulate(next,fn _ => (step meter (); []))
          fun migrate [] = ()
            | migrate ((entry as (h,_))::rest) =
                (step meter ();
                 Array.update(values,position next h,
                   entry::Array.sub(values,position next h));
                 migrate rest)
          fun bucket i = if i=width then () else
            (step meter (); migrate (Array.sub(old,i)); bucket (i+1))
          val _ = bucket 0
        in values end) ()
      in case built of
          Exn.Res values => SOME (values,amount,32+8*width+24*n)
        | Exn.Exn error => (release meter amount; Exn.reraise error)
      end end end
      fun grow () = case replacement () of NONE => ()
        | SOME (values,added,obsolete) =>
            (buckets := SOME values;
             charged := !charged+added-obsolete;
             release meter obsolete)
      fun scan value i = if i=length () then NONE else
        (step meter ();
         if equal(value,get i) then SOME i else scan value (i+1))
      fun find value =
        if !closed then raise CodecFailure (Internal "closed exact index")
        else case !buckets of NONE => scan value 0 | SOME values => let
          val _ = step meter ()
          val h = hash value
          fun seek [] = scan value (!prefix)
            | seek ((saved,i)::rest) = (step meter ();
                if saved=h andalso equal(value,get i) then SOME i
                else seek rest)
        in seek (Array.sub(values,position (Array.length values) h)) end
      fun remember i =
        if !closed then raise CodecFailure (Internal "closed exact index")
        else if i<> !prefix then () else
          (grow ();
           (* Borrow the current buckets only after replacement has returned,
              swapped, and released the now-unreachable old bucket storage. *)
           case !buckets of NONE => () | SOME values => let
             val _ = step meter ()
             val h = hash (get i)
           in if not(room 48) then () else
             (charged := !charged+48;
              Array.update(values,position (Array.length values) h,
                (h,i)::Array.sub(values,position (Array.length values) h));
              prefix := i+1) end)
      fun close () = if !closed then () else
        (clear (); closed := true;
         case !registration of NONE => () | SOME cell => cell := NONE)
      fun capacity () = case !buckets of NONE => 0
        | SOME values => Array.length values
    in {find=find,remember=remember,close=close,indexed=fn () => !prefix,
        capacity=capacity} end
