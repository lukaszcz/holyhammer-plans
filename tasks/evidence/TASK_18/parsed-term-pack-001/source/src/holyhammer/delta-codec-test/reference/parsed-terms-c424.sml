    fun test_original_parse meter {owner,start,len} : arena = let
      val _ = if start >= 0 andalso start <= size owner andalso len >= 16
        andalso len <= size owner-start andalso len <= limit then ()
        else raise Fail "v2 owner bounds"
      val stop = start+len-8
      val position = ref start
      fun u () = let
        val _ = step meter ()
        val i = !position
        val _ = if 4 <= stop-i then () else raise Fail "v2 truncated"
        val _ = position := i + 4
        val a = Char.ord (String.sub(owner,i))
        val b = Char.ord (String.sub(owner,i+1))
        val c = Char.ord (String.sub(owner,i+2))
        val d = Char.ord (String.sub(owner,i+3))
      in ((a*256+b)*256+c)*256+d end
      fun text () = let
        val n = u ()
        val _ = if n <= stop- !position then ()
          else raise Fail "v2 text bounds"
        val _ = if n <= scratch_limit-64 then reserve meter (n+64)
          else raise CodecFailure (Resource "v2 scratch")
        val value = String.substring(owner,!position,n)
        val _ = position := !position+n
      in value end
      fun many maximum read = let
        val n = u ()
        val _ = if n <= maximum andalso n <= (stop- !position) div 4 then ()
          else raise CodecFailure (Resource "v2 count")
        (* Reserve the accumulator, reversal and vector before building any
           list; parsed element payloads have separate reservations. *)
        val _ = cells meter n 56
        fun loop 0 acc = Vector.fromList (rev acc)
          | loop k acc = loop (k-1) (read ()::acc)
        val values = loop n []
        val _ = release meter (48*n)
      in values end
      fun ref_to n () = reference n (u ())
      fun option read = case u () of 0 => NONE | 1 => SOME (read ())
        | _ => raise Fail "v2 option"
      fun signed () = let
        val value = text ()
        val number = canonical_int value
        val _ = release meter (size value+64)
      in number end
      val _ = if String.substring(owner,start,8)="HHDLTA02" then ()
        else raise CodecFailure (Unsupported "v2 owner version")
      val _ = position := start+8
      val _ = if checksum_view meter {owner=owner,start=start,len=len-8}=
        String.substring(owner,stop,8) then () else raise Fail "CRC"
      val _ = if u ()=stop- !position then () else raise Fail "body length"
      val atoms = many 4194304 text
      val _ = if ordered_vector codec_string_compare atoms then ()
        else raise Fail "v2 atoms"
      val atom = ref_to (Vector.length atoms)
      fun descriptor () = let
        val _ = reserve meter 64
        val c = atom ()
        val s = atom ()
        val witness = option atom
      in {compatibility=c,schema=s,witness=witness}:descriptor end
      val descriptors = many 8192 descriptor
      val descriptor_id = ref_to (Vector.length descriptors)
      val type_next = ref 0
      fun typ () = let
        val _ = reserve meter 64
        val tag = u ()
        val result = case tag of 0 => Var (atom ())
          | 1 => let val thy = atom ()
              val name = atom ()
              val args = many 4194304 (ref_to (!type_next))
            in Oper (thy,name,args) end
          | _ => raise Fail "v2 type tag"
        val _ = type_next := !type_next+1
      in result end
      val types = many 4194304 typ
      val type_id = ref_to (Vector.length types)
      val term_count = u ()
      val _ = if term_count <= 4194304-Vector.length types andalso
        term_count <= (stop- !position) div 4 then ()
        else raise CodecFailure (Resource "v2 count")
      (* Offsets replace retained term records. Validate every field now;
         checked access reconstructs only a fixed-size borrowed value. *)
      val _ = cells meter term_count 8
      val offsets = Vector.tabulate (term_count,fn next => let
        val offset = !position
        val tag = u ()
        val _ = case tag of
            0 => (ignore (atom ()); ignore (type_id ()))
          | 1 => (ignore (u ()); ignore (type_id ()))
          | 2 => (ignore (atom ()); ignore (atom ()); ignore (type_id ()))
          | 3 => (ignore (ref_to next ()); ignore (ref_to next ()))
          | 4 => (ignore (type_id ()); ignore (ref_to next ()))
          | _ => raise Fail "v2 term tag"
      in offset end)
      (* At most one borrowed record per bounded recursive node plus the
         two operands of an exact index comparison can remain live. This
         reservation lasts as long as the wire-backed view; getters cannot
         evict an index whose bucket the comparison is borrowing. *)
      val _ = reserve meter (64*(Int.min(term_count,4096)+2))
      fun term_at_using tick i = let
        val _ = reference term_count i
        val offset = Vector.sub(offsets,i)
        fun word delta = let
          val _ = tick ()
          val at = offset+delta
          val a = Char.ord (String.sub(owner,at))
          val b = Char.ord (String.sub(owner,at+1))
          val c = Char.ord (String.sub(owner,at+2))
          val d = Char.ord (String.sub(owner,at+3))
        in ((a*256+b)*256+c)*256+d end
      in case word 0 of
          0 => Free(word 4,word 8)
        | 1 => Bound(word 4,word 8)
        | 2 => Const(word 4,word 8,word 12)
        | 3 => Apply(word 4,word 8)
        | 4 => Abs(word 4,word 8)
        | _ => raise CodecFailure (Internal "v2 checked term tag") end
      (* Semantic reads retain the owner budget. Exact byte cursors always
         use the current comparison guard, including during public load. *)
      val terms = {length=term_count,sub=term_at_using (step meter),
        cursor_sub=term_at_using (fn()=> (!codec_compare_steps) ())}
        :term table_view
      val term_id = ref_to term_count
      fun goal () = let
        val _ = reserve meter 48
        val hypotheses = many 4194304 term_id
        val conclusion = term_id ()
      in {hypotheses=hypotheses,conclusion=conclusion}:goal end
      val goals = many (#observations limits*21) goal
      val goal_id = ref_to (Vector.length goals)
      fun binding () = let
        val _ = reserve meter 48
        val d=descriptor_id ()
        val n=atom ()
        val g=goal_id ()
      in {descriptor=d,name=n,goal=g}:binding end
      val bindings = many (#observations limits*21) binding
      val binding_id = ref_to (Vector.length bindings)
      fun document () = let
        val _ = reserve meter 80
        val d = descriptor_id ()
        val subject = case u () of 0 => Anonymous (goal_id ())
          | 1 => Saved (binding_id ()) | _ => raise Fail "v2 subject tag"
        val count = u ()
        val _ = if count<= #features limits andalso
          count<=(stop- !position) div 4 then ()
          else raise CodecFailure (Resource "v2 count")
        val first = !position
        val _ = reserve meter 64
        fun references i previous ordered = if i=count then ordered else let
          val value=atom ()
        in references (i+1) value
          (ordered andalso (i=0 orelse previous<value)) end
        val raw_ordered = references 0 0 true
        val features = many (#features limits) signed
        val _ = if raw_ordered andalso ordered_vector Int.compare features
          then () else raise Fail "v2 features"
        (* count was checked against stop before reading every ID; first and
           4*count remain inside this immutable owner's checked body. *)
        val raw = WireRefs {owner=owner,start=first,count=count}
      in {descriptor=d,subject=subject,raw=raw,features=features}:document end
      val documents = many (#documents limits) document
      val document_id = ref_to (Vector.length documents)
      fun row () = let
        val _ = reserve meter 80
        val d = document_id ()
        val premises = many 20 binding_id
        val origins = many 4194304 atom
        val representative = atom ()
        val bytes = u ()
        val incidences = u ()
        val _ = if ordered_vector Int.compare origins andalso
          Vector.exists (fn i => i=representative) origins then ()
          else raise Fail "v2 provenance set"
        val _ = if bytes=8*(1+Vector.length premises) then ()
          else raise Fail "v2 base bytes"
      in {document=d,premises=premises,origins=origins,
          representative=representative,bytes=bytes,incidences=incidences}:row
      end
      val rows = many (#observations limits) row
      val _ = if !position=stop then () else raise Fail "v2 trailing"
    in {atoms=atoms,descriptors=descriptors,types=types,terms=terms,
        goals=goals,bindings=bindings,documents=documents,rows=rows} end
