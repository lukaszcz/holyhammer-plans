    (* Packed programs and recipes are immutable, already checked values.
       Only these borrowed tables and an opaque identity token escape. *)
    type packed_keys =
      {programs:Word8Vector.vector vector,atoms:string vector,
       descriptors:descriptor vector,bindings:binding vector,
       documents:document vector,lengths:int vector,token:unit ref}

    fun packed_length ({lengths,...}:packed_keys) i = Vector.sub(lengths,i)
    fun packed_word (program,at) = let
      val offset = 4*at
      fun byte n = Word8.toInt(Word8Vector.sub(program,offset+n))
    in ((byte 0*256+byte 1)*256+byte 2)*256+byte 3 end
    fun packed_frame_length n = decimal_width n+1+n
    fun packed_unframe_length total = let
      fun find width = if width>10 then
          raise CodecFailure (Internal "v2 packed feature length")
        else let val n=total-width-1
        in if n>=0 andalso decimal_width n=width then n
           else find (width+1) end
    in find 1 end

    (* Iterator tasks retain one next index, never a list of node fields,
       hypotheses or features. Recipe nesting is fixed, independent of DAG
       depth and table sizes; atom strings are yielded as borrowed spans. *)
    datatype packed_cursor_task =
        PackedLiteral of string
      | PackedFramed of string
      | PackedPrefix of int
      | PackedDecimal of int
      | PackedGoal of int
      | PackedBinding of int
      | PackedDocument of int
      | PackedNodes of Word8Vector.vector * int * int
      | PackedFields of Word8Vector.vector * int * int * int * int
      | PackedHypotheses of Word8Vector.vector * int * int
      | PackedRaw of refs * int * int

    fun packed_cursor_start lookup (keys:packed_keys) initial = let
      val {atoms,descriptors,bindings,documents,...}=keys
      val document_count=Vector.length documents
      val pending=ref [initial]
      fun atom n = Vector.sub(atoms,n)
      fun program g = lookup g
      fun goal_length g = packed_word(program g,0)
      fun binding_length b = packed_length keys (document_count+b)
      fun raw_length (OwnedRefs values) = Vector.length values
        | raw_length (WireRefs {count,...}) = count
      fun raw_atom (OwnedRefs values,j) = Vector.sub(values,j)
        | raw_atom (WireRefs {owner,start,...},j) = let
            val at=start+4*j
            fun byte n = Char.ord(String.sub(owner,at+n))
          in ((byte 0*256+byte 1)*256+byte 2)*256+byte 3 end
      fun tag 0 = "v" | tag 1 = "t" | tag 2 = "F"
        | tag 3 = "B" | tag 4 = "C" | tag 5 = "A" | tag 6 = "L"
        | tag _ = raise CodecFailure (Internal "v2 packed opcode")
      fun atom_field (opcode,j) = case opcode of
          0 => true | 1 => j<2 | 2 => j=0 | 4 => j<2 | _ => false
      fun next () = case !pending of [] => NONE | task::rest => let
        val _=pending:=rest
        fun tasks values = (pending:=values; next ())
      in case task of
          PackedLiteral text => if size text=0 then next ()
            else SOME(text,0,size text)
        | PackedFramed text =>
            tasks(PackedPrefix(size text)::PackedLiteral text::rest)
        | PackedPrefix n => let val text=Int.toString n ^ ":"
            in SOME(text,0,size text) end
        | PackedDecimal n => let val text=Int.toString n
            in tasks(PackedFramed text::rest) end
        | PackedGoal g => let
            val p=program g
            val nodes_size=packed_word(p,1)
            val hyp_size=packed_word(p,2)
            val h=packed_word(p,3)
            val conclusion=packed_word(p,4)
            val nodes=packed_word(p,5)
          in tasks(PackedFramed "goal-dag"::PackedPrefix nodes_size::
            PackedFramed "nodes"::PackedNodes(p,6+h,nodes)::
            PackedPrefix hyp_size::PackedFramed "hyp"::
            PackedHypotheses(p,6,h)::PackedDecimal conclusion::rest) end
        | PackedBinding b => let
            val {descriptor=d,name,goal}=Vector.sub(bindings,b)
            val {compatibility,...}=Vector.sub(descriptors,d)
          in tasks(PackedFramed "saved-premise"::
            PackedFramed(atom compatibility)::PackedFramed(atom name)::
            PackedPrefix(goal_length goal)::PackedGoal goal::rest) end
        | PackedDocument d => let
            val {descriptor,subject,raw,...}=Vector.sub(documents,d)
            val {compatibility,schema,...}=
              Vector.sub(descriptors,descriptor)
            val (subject_tag,body_length,body)=case subject of
                Anonymous g => ("anonymous",goal_length g,PackedGoal g)
              | Saved b => ("saved",binding_length b,PackedBinding b)
            val subject_length=packed_frame_length(size subject_tag)+
              packed_frame_length body_length
            val feature_frame_length=packed_length keys d-
              packed_frame_length(size "document")-
              packed_frame_length(size(atom compatibility))-
              packed_frame_length(size(atom schema))-
              packed_frame_length subject_length
            val feature_length=packed_unframe_length feature_frame_length
          in tasks(PackedFramed "document"::
            PackedFramed(atom compatibility)::PackedFramed(atom schema)::
            PackedPrefix subject_length::PackedFramed subject_tag::
            PackedPrefix body_length::body::PackedPrefix feature_length::
            PackedFramed "features"::PackedRaw(raw,0,raw_length raw)::rest)
          end
        | PackedNodes(p,at,count) => if count=0 then next () else let
            val opcode=packed_word(p,at)
            val length=packed_word(p,at+1)
            val fields=packed_word(p,at+2)
          in tasks(PackedPrefix length::PackedFramed(tag opcode)::
            PackedFields(p,opcode,at+3,0,fields)::
            PackedNodes(p,at+3+fields,count-1)::rest) end
        | PackedFields(p,opcode,at,j,count) =>
            if j=count then next () else let
              val value=packed_word(p,at+j)
              val field=if atom_field(opcode,j) then
                  PackedFramed(atom value) else PackedDecimal value
            in tasks(field::PackedFields(p,opcode,at,j+1,count)::rest) end
        | PackedHypotheses(p,at,count) => if count=0 then next () else
            tasks(PackedDecimal(packed_word(p,at))::
              PackedHypotheses(p,at+1,count-1)::rest)
        | PackedRaw(raw,j,count) => if j=count then next () else
            tasks(PackedFramed(atom(raw_atom(raw,j)))::
              PackedRaw(raw,j+1,count)::rest)
      end
    in next end

    fun packed_cursor_from lookup (keys:packed_keys) i = let
      val document_count=Vector.length(#documents keys)
      val initial=if i<document_count then PackedDocument i
        else PackedBinding(i-document_count)
    in packed_cursor_start lookup keys initial end

    fun packed_cursor (keys:packed_keys) i =
      packed_cursor_from (fn g=>Vector.sub(#programs keys,g)) keys i

    fun packed_render length next = let
      val buffer=CharArray.array(length,#"\000")
      fun fill position = case next () of NONE =>
          if position=length then CharArray.vector buffer else
            raise CodecFailure (Internal "v2 packed write size")
        | SOME(text,start,count) => let
            val _=if start=0 andalso count=size text andalso
              count<=length-position then () else
                raise CodecFailure (Internal "v2 packed write bounds")
            val _=CharArray.copyVec {src=text,dst=buffer,di=position}
          in fill(position+count) end
    in fill 0 end

    fun packed_text (keys:packed_keys) i =
      packed_render (packed_length keys i) (packed_cursor keys i)

    fun packed_goal_text (keys:packed_keys) g = let
      fun lookup goal = Vector.sub(#programs keys,goal)
      val length=packed_word(lookup g,0)
    in packed_render length
      (packed_cursor_start lookup keys (PackedGoal g)) end

    (* Compare spans in 2048-byte logical chunks, independent of span
       boundaries. Equal chunks incur one debit; a mismatch incurs exactly
       its inclusive prefix within that chunk, matching range comparison. *)
    fun packed_compare_streams (left,left_length,right,right_length) = let
      val left_span=ref("",0,0)
      val right_span=ref("",0,0)
      val limit=Int.min(left_length,right_length)
      fun peek current next = let val (_,_,count)= !current
        in if count>0 then !current else case next () of
            NONE => raise CodecFailure (Internal "v2 packed compare size")
          | SOME span => (current:=span; peek current next)
        end
      fun advance current amount = let val (text,start,count)= !current
        in current:=(text,start+amount,count-amount) end
      fun chunk amount consumed = if consumed=amount then
          ((!codec_compare_bytes) amount; NONE)
        else let
          val (a,astart,acount)=peek left_span left
          val (b,bstart,bcount)=peek right_span right
          val count=Int.min(amount-consumed,Int.min(acount,bcount))
          val order=Substring.compare
            (Substring.substring(a,astart,count),
             Substring.substring(b,bstart,count))
          fun mismatch j = let
            val x=String.sub(a,astart+j)
            val y=String.sub(b,bstart+j)
          in if x=y then mismatch(j+1) else
            ((!codec_compare_bytes) (consumed+j+1);
             SOME(Char.compare(x,y))) end
        in if order=EQUAL then
            (advance left_span count; advance right_span count;
             chunk amount (consumed+count))
           else mismatch 0 end
      fun scan position = if position=limit then
          Int.compare(left_length,right_length)
        else let val amount=Int.min(2048,limit-position)
        in case chunk amount 0 of SOME result => result
          | NONE => scan(position+amount) end
    in scan 0 end

    fun packed_compare (keys:packed_keys) (i,j) = let
      val left_length=packed_length keys i
      val right_length=packed_length keys j
      val token= #token keys
    in codec_key_compare
      (CodecPackedKey(token,i),left_length,
       CodecPackedKey(token,j),right_length)
      (fn()=>packed_compare_streams
        (packed_cursor keys i,left_length,
         packed_cursor keys j,right_length)) end

    fun packed_compare_text_from lookup (keys:packed_keys) (i,text) = let
      val left_length=packed_length keys i
    in codec_key_compare
      (CodecPackedKey(#token keys,i),left_length,CodecTextKey text,size text)
      (fn()=>let val pending=ref true
        fun right () = if !pending then
            (pending:=false; SOME(text,0,size text)) else NONE
      in packed_compare_streams
        (packed_cursor_from lookup keys i,left_length,right,size text)
      end) end

    fun packed_compare_text (keys:packed_keys) pair =
      packed_compare_text_from (fn g=>Vector.sub(#programs keys,g)) keys pair
