    (* Only complete, validated programs become required identity values.
       Candidate array and immutable-copy peaks stay charged until adoption.
       The directory is separately prepaid by the compact factory. *)
    fun new_program_builder meter count = let
      val total=ref (0:IntInf.int)
      val maximum=ref (0:IntInf.int)
      val summaries=ref 0
      val adopted=ref (0:IntInf.int)
      val storage=ref (NONE : Word8Vector.vector option array option)
      val active=ref (NONE : (unit -> unit) option)
      fun summary info = let val amount=packed_bytes info in
        total:= !total+amount;
        maximum:=IntInf.max(!maximum,amount);
        summaries:= !summaries+1
      end
      fun enable () =
        if Option.isSome(!storage) orelse !summaries<>count then
          raise CodecFailure (Internal "packed program admission")
        else storage:=SOME(Array.array(count,NONE))
      fun begin_program i (header:program_header) = case !storage of
          NONE=>NONE
        | SOME values=>if Option.isSome(Array.sub(values,i)) then NONE
          else let
            val info={metadata= #metadata header,node_count= #node_count header,
              hypotheses= #hypotheses header}:goal_summary
            val words=packed_words info
            val charge=IntInf.toInt(packed_bytes info)
            val amount=2*charge
            val buffer=ref (NONE : Word8Array.array option)
            val position=ref 0
            val held=ref false
            fun abort ()=Thread_Attributes.with_attributes
              Thread_Attributes.no_interrupts (fn _=>if not(!held) then ()
                else (buffer:=NONE;held:=false;active:=NONE;
                      release meter amount))
            val _=Thread_Attributes.with_attributes
              Thread_Attributes.no_interrupts (fn original=>let
                val _=reserve meter amount
                val _=held:=true
                val _=active:=SOME abort
                val result=Exn.capture(fn()=>
                  Thread_Attributes.with_attributes original (fn _=>
                    Word8Array.array(4*words,0w0))) ()
              in case result of Exn.Res array=>buffer:=SOME array
                | Exn.Exn error=>(abort();Exn.reraise error) end)
            fun word n = let
              val _=if n>=0 andalso IntInf.fromInt n<=4294967295 then () else
                raise CodecFailure (Internal "packed word range")
              val at= !position
              val array=case !buffer of SOME array=>array | NONE=>
                raise CodecFailure (Internal "closed packed writer")
              val _=if at<=Word8Array.length array-4 then () else
                raise CodecFailure (Internal "packed word bounds")
              fun put delta divisor=Word8Array.update(array,at+delta,
                Word8.fromInt((n div divisor) mod 256))
              val _=put 0 16777216
              val _=put 1 65536
              val _=put 2 256
              val _=put 3 1
            in position:=at+4 end
            fun copy ()=case !buffer of SOME array=>Word8Array.vector array
              | NONE=>raise CodecFailure (Internal "closed packed writer")
            fun complete ()=let
              val _=if !position=4*words then () else
                raise CodecFailure (Internal "packed program size")
              val value=copy ()
            in Thread_Attributes.with_attributes
              Thread_Attributes.no_interrupts (fn _=>
                (buffer:=NONE;Array.update(values,i,SOME value);
                 adopted:= !adopted+IntInf.fromInt charge;
                 held:=false;active:=NONE;release meter amount)) end
            val _=List.app word
              [#length header,#nodes_size header,#hyp_size header,
               #hypotheses header,#conclusion header,#node_count header]
          in SOME {word=word,complete=complete,abort=abort}:program_writer option
          end
      fun freeze () = let
        val _=if Option.isSome(!active) orelse !adopted<> !total then
            raise CodecFailure (Internal "incomplete packed owner") else ()
        fun copied ()=case !storage of NONE=>
              raise CodecFailure (Internal "unpublished packed programs")
          | SOME values=>Vector.tabulate(count,fn i=>
              case Array.sub(values,i) of SOME value=>value | NONE=>
                raise CodecFailure (Internal "missing packed goal"))
        val values=copied ()
        val _=storage:=NONE
      in values end
      fun close ()=Thread_Attributes.with_attributes
        Thread_Attributes.no_interrupts (fn _=>
          (Option.app (fn abort=>abort()) (!active);storage:=NONE))
    in {capture={summary=summary,begin_program=begin_program}:program_capture,
        total=fn()=> !total,maximum=fn()=> !maximum,
        enable=enable,freeze=freeze,close=close} end
