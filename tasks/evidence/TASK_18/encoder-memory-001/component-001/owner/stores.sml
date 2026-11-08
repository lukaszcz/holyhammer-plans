    (* Fixed chunks avoid copying a growing authoritative arena. Unoccupied
       pointer slots are scratch; occupying one transfers its storage to the
       guarded required value. Directory metadata remains charged scratch. *)
    fun new_store meter maximum = let
      val width = 1024
      val count = ref 0
      val directories = (maximum+width-1) div width
      val _ = cells meter directories 8
      val blocks = Array.array(directories,NONE)
      val spare = ref 0
      val closed = ref false
      fun sub i = if i<0 orelse i>= !count orelse !closed then
          raise CodecFailure (Internal "arena store index")
        else case Array.sub(blocks,i div width) of NONE =>
          raise CodecFailure (Internal "arena store chunk")
        | SOME values => valOf (Array.sub(values,i mod width))
      fun update (i,value) = if i<0 orelse i>= !count orelse !closed then
          raise CodecFailure (Internal "arena store update")
        else case Array.sub(blocks,i div width) of NONE =>
          raise CodecFailure (Internal "arena store chunk")
        | SOME values => Array.update(values,i mod width,SOME value)
      fun push value = let
        val i = !count
        val _ = if not (!closed) andalso i<maximum then () else
          raise CodecFailure (Resource "v2 arena count")
        val block = i div width
        val offset = i mod width
        val values = case Array.sub(blocks,block) of SOME values => values
          | NONE => let
              val capacity = Int.min(width,maximum-i)
              val amount = 32+8*capacity
              val _ = reserve meter amount
              val values = Array.array(capacity,NONE)
              val _ = spare := !spare+amount
              val _ = Array.update(blocks,block,SOME values)
            in values end
        val _ = Array.update(values,offset,SOME value)
        val transfer = if offset=0 then 40 else 8
        val _ = release meter transfer
        val _ = spare := !spare-transfer
        val _ = count := i+1
      in i end
      fun discard () = if !closed then () else
        (Array.modify (fn _ => NONE) blocks; closed := true;
         release meter (!spare+32+8*directories); spare := 0)
      fun view () = {length= !count,sub=sub}
    in {length=fn () => !count,sub=sub,update=update,push=push,
        discard=discard,view=view} end

    (* Source lookups are hints only. Clearing them cannot change identity;
       a miss reparses source bytes and interns against authoritative values. *)
    fun new_source_cache meter compare = let
      val table = ref (dempty compare)
      val count = ref 0
      val charged = ref 0
      val enabled = ref false
      fun clear () =
        (table := dempty compare; count := 0;
         release meter (!charged); charged := 0)
      val registration = if optional_cells meter 1 64 then let
          val cell = ref (SOME clear)
          val Meter {evictions,...} = meter
          val _ = enabled := true
          val _ = evictions := cell:: !evictions
        in SOME cell end else NONE
      fun find key = if !enabled then Redblackmap.peek(!table,key) else NONE
      fun remember (key,value) = if not (!enabled) then () else
        case find key of SOME _ => () | NONE => let
          val transient = 128*(2*ceil_log2(!count+1)+2)
          (* Reserve before borrowing the old tree. This may clear caches. *)
          val _ = reserve meter transient
          val Meter {scratch,peak,...} = meter
          val _ = if 192>scratch_limit- !scratch then () else
            (scratch := !scratch+192; peak := Int.max(!peak,!scratch);
             charged := !charged+192;
             table := dadd key value (!table); count := !count+1)
          val _ = release meter transient
        in () end
      fun close () =
        (clear (); enabled := false;
         case registration of NONE => () | SOME cell => cell := NONE)
    in {find=find,remember=remember,close=close} end
