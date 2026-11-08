  (* One checked output buffer; the tables remain authoritative throughout. *)
  fun serialize_v2 (V2Encoding
      {atoms,descriptors,types,terms,goals,bindings,documents,rows,
       atom_id,bytes,meter,close}) = let
    val _ = if bytes>=52 andalso bytes<=limit then () else
      raise CodecFailure (Resource "wire")
    (* The same fixed CRC table reservation as checksum_view. *)
    val _ = V2Syntax.reserve meter 4096
    val result = Exn.capture (fn () => let
      val _ = spend_bytes bytes
      val buffer = CharArray.array(bytes,#"\000")
      val position = ref 0
      fun room n = if n>=0 andalso n<=bytes- !position then () else
        raise CodecFailure (Internal "v2 serialize bounds")
      fun put c = (room 1; CharArray.update(buffer,!position,c);
                   position := !position+1)
      fun literal text = let
        val n = size text
        val _ = room n
        val _ = CharArray.copyVec {src=text,dst=buffer,di= !position}
      in position := !position+n end
      fun word n =
        if n<0 orelse IntInf.fromInt n>(4294967295 : IntInf.int) then
          raise Fail "word"
        else (room 4;
          put (Char.chr(n div 16777216));
          put (Char.chr((n div 65536) mod 256));
          put (Char.chr((n div 256) mod 256));
          put (Char.chr(n mod 256)))
      fun atom i = word (atom_id i)
      fun text value = (word (size value); literal value)
      fun vector write values =
        (word (Vector.length values); Vector.app write values)
      fun table write ({length,sub} : 'a encoding_table) = let
        val _ = word length
        fun loop i = if i=length then () else
          (write (sub i); loop (i+1))
      in loop 0 end
      (* Word magnitude also represents abs(Int.minInt) without Int overflow.
         Decimal feature text keeps Int.toString's canonical '~' spelling. *)
      fun signed n = let
        val negative = n<0
        val magnitude = if negative then Word.-(0w0,Word.fromInt n)
                        else Word.fromInt n
        fun digits value = if value<0w10 then 1 else
          1+digits (Word.div(value,0w10))
        val count = digits magnitude + (if negative then 1 else 0)
        val _ = word count
        val _ = room count
        val start = !position
        val first = start+(if negative then 1 else 0)
        val _ = if negative then put #"~" else ()
        fun emit i value =
          if i<first orelse i>=bytes then
            raise CodecFailure (Internal "v2 decimal bounds")
          else (CharArray.update(buffer,i,
              Char.chr(48+Word.toInt(Word.mod(value,0w10))));
            if i=first then () else emit (i-1) (Word.div(value,0w10)))
        val _ = emit (start+count-1) magnitude
      in position := start+count end
      fun descriptor ({compatibility,schema,witness}:V2Syntax.descriptor) =
        (atom compatibility; atom schema;
         case witness of NONE => word 0
           | SOME id => (word 1; atom id))
      fun typ (V2Syntax.Var n) = (word 0; atom n)
        | typ (V2Syntax.Oper(thy,name,args)) =
            (word 1; atom thy; atom name; vector word args)
      fun term (V2Syntax.Free(n,t)) = (word 0; atom n; word t)
        | term (V2Syntax.Bound(n,t)) = (word 1; word n; word t)
        | term (V2Syntax.Const(thy,name,t)) =
            (word 2; atom thy; atom name; word t)
        | term (V2Syntax.Apply(f,x)) = (word 3; word f; word x)
        | term (V2Syntax.Abs(t,b)) = (word 4; word t; word b)
      fun goal ({hypotheses,conclusion}:V2Syntax.goal) =
        (vector word hypotheses; word conclusion)
      fun binding ({descriptor,name,goal}:V2Syntax.binding) =
        (word descriptor; atom name; word goal)
      fun document ({descriptor,subject,raw,features}:V2Syntax.document) =
        (word descriptor;
         (case subject of V2Syntax.Anonymous g => (word 0; word g)
           | V2Syntax.Saved b => (word 1; word b));
         vector atom raw; vector signed features)
      fun row ({document,premises,origins,representative,bytes,incidences}
          :V2Syntax.row) =
        (word document; vector word premises; vector atom origins;
         atom representative; word bytes; word incidences)
      val _ = literal "HHDLTA02"
      val _ = word (bytes-20)
      val _ = table (fn ({text=value,...}:encoding_atom) => text value) atoms
      val _ = table descriptor descriptors
      val _ = table typ types
      val _ = table term terms
      val _ = table goal goals
      val _ = table binding bindings
      val _ = table document documents
      val _ = table row rows
      val prefix = bytes-8
      val _ = if !position=prefix then () else
        raise CodecFailure (Internal "v2 serialize planned size")
      val crc_table = Vector.tabulate (256,fn n => let
        fun bits 0 w = w
          | bits k w = bits (k-1) (Word32.xorb(Word32.>>(w,0w1),
              if Word32.andb(w,0w1)=0w0 then 0w0 else 0wxedb88320))
      in bits 8 (Word32.fromInt n) end)
      fun crc i w = if i=prefix then Word32.notb w else let
        val c = Char.ord(CharArray.sub(buffer,i))
        val k = Word32.toInt(Word32.andb
          (Word32.xorb(w,Word32.fromInt c),0wxff))
      in crc (i+1) (Word32.xorb(Word32.>>(w,0w8),
           Vector.sub(crc_table,k))) end
      val checksum = crc 0 0wxffffffff
      fun hexadecimal shift = if shift<0 then () else let
        val digit = Word32.toInt(Word32.andb
          (Word32.>>(checksum,Word.fromInt shift),0wxf))
      in put (Char.chr(if digit<10 then 48+digit else 87+digit));
         hexadecimal (shift-4) end
      val _ = hexadecimal 28
      val _ = if !position=bytes then () else
        raise CodecFailure (Internal "v2 serialize final size")
      val _ = spend_bytes bytes
    in CharArray.vector buffer end) ()
    val _ = V2Syntax.release meter 4096
    val wire = Exn.release result
    val _ = close ()
  in wire end
