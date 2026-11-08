(* V2 obtains all exact owner lengths before replay. Legacy dispatch below
   enters the original guard and parser without passing this preflight. *)
fun decode_snapshot_v2 {context=ctx,authority} wire =
  codec_guard Codec.limit (fn () => let
    val generation = Context.mutation_serial ()
    val environment = Context.snapshot ()
    val namespace = hhAuthority.capture_namespace_fence ()
    fun current () = if current_context ctx andalso
      PolyML.pointerEq(environment,Context.snapshot ()) andalso
      generation=Context.mutation_serial () andalso
      (case namespace of NONE => true | SOME _ =>
        namespace_generation_matches namespace) andalso
      (case authority of NONE => true | SOME _ => live_context ctx) then ()
      else raise CodecFailure (Unauthorized "stale v2 capture")
    val _ = current ()
    val _ = if size wire>=24 andalso size wire<=Codec.limit then () else
      raise CodecFailure (Resource "wire length")
    val meter = Codec.V2Syntax.new_meter ()
    val stop = size wire-8
    val _ = if String.substring(wire,stop,8)=
      Codec.V2Syntax.checksum_view meter {owner=wire,start=0,len=stop}
      then () else raise Fail "CRC"
    val position = ref 8
    val u = Codec.row_word wire stop position
    val body_length = u ()
    val _ = if body_length=stop- !position then () else
      raise Fail "body length"
    val _ = if u ()=1 then () else
      raise CodecFailure (Unsupported "groups")
    val owner_count = u ()
    val _ = if owner_count<=64 andalso owner_count<=(stop- !position) div 4
      then () else raise CodecFailure (Resource "owner count")
    fun certify descriptor = case authority of NONE => false
      | SOME token => hhAuthority.certify token descriptor
    (* This is the boundary before any private validation certificate exists. *)
    val _ = current ()
    fun preflight () = let
      val n = u ()
      val start = !position
      val _ = if n>=16 andalso n<=stop-start then () else
        raise Fail "owner bounds"
      val _ = position := start+n
      val magic = String.substring(wire,start,8)
    in if magic="HHDLTA02" then let
        val owner_meter = Codec.V2Syntax.owner_meter meter
        val arena = Codec.V2Syntax.parse owner_meter
          {owner=wire,start=start,len=n}
        val prepared = Codec.V2Syntax.prepare owner_meter arena
        val logical = Codec.V2Syntax.with_prepared prepared
          (fn {legacy_size,...} => legacy_size)
      in (logical,fn () =>
        (2,Codec.decode_v2_owner certify current ctx prepared)) end
      else if magic="HHDLTA01" then
        (n,fn () => (1,Codec.decode certify ctx
          (String.substring(wire,start,n))))
      else raise CodecFailure (Unsupported "wire version") end
    fun owners 0 acc = rev acc
      | owners n acc = let val owner = preflight ()
        in owners (n-1) (owner::acc) end
    val prepared = owners owner_count []
    val stamp_count = u ()
    val _ = if stamp_count<= #observations limits andalso
      stamp_count<=(stop- !position) div 16 then () else
      raise CodecFailure (Resource "stamp count")
    fun stamp () = let val owner=u () val row=u ()
      val origin=u () val time=u ()
    in (owner,row,origin,time) end
    fun stamps 0 acc = rev acc
      | stamps n acc = let val value=stamp ()
        in stamps (n-1) (value::acc) end
    val raw_stamps = stamps stamp_count []
    val _ = if !position=stop then () else raise Fail "trailing bytes"
    val logical = foldl (fn ((n,_),total) =>
      total+4+IntInf.fromInt n)
      (32+16*IntInf.fromInt stamp_count) prepared
    val _ = if logical<=IntInf.fromInt Codec.limit then () else
      raise CodecFailure (Resource "wire")
    val logical = IntInf.toInt logical
    val _ = Codec.V2Syntax.reconcile_total meter logical
    val _ = case !(Codec.scan_budget) of NONE => ()
      | SOME {used,incidences,...} => let
          val bounded = Codec.new_scan logical
          val _ = if !used<= !(#limit bounded) then () else
            raise CodecFailure (Resource "comparison scan")
        in Codec.scan_budget := SOME {used=used,limit= #limit bounded,
          wire=logical,incidences=incidences} end
    val _ = current ()
    fun restore ((_,decode),prior) = let
      val _ = current ()
      val (format,part as Codec.Loaded {retained,witnesses,...}) = decode ()
      val _ = if #observations (usage retained)>0 andalso
        Redblackmap.numItems witnesses=1 then () else
        raise Fail "empty or mixed-descriptor owner"
      val owner = {part=part,writable=false,format=format,
        fence=context_fence ctx}:owner
      val next = owner::prior
      val _ = ignore (totals next)
      val _ = control next (dempty stamp_key_compare)
      val _ = current ()
    in next end
    val owners = rev (foldl restore [] prepared)
    val rows = Vector.fromList
      (map (Vector.fromList o part_rows) owners)
    val previous = ref (NONE : (int*int) option)
    val times = ref (dempty Int.compare)
    fun checked_stamp (owner,row,origin,time) = let
      val _ = case !previous of NONE => () | SOME (a,b) =>
        if a<owner orelse (a=owner andalso b<row) then () else
          raise Fail "stamp order"
      val _ = previous := SOME(owner,row)
      val _ = if time>0 andalso not(dmem time (!times)) then
        times := dadd time () (!times) else raise Fail "stamp time"
      val (source,e) = Vector.sub(Vector.sub(rows,owner),row)
      val origins = Vector.fromList(map #1 (dlist (#provenance e)))
      val origin = Vector.sub(origins,origin)
    in {owner=owner,source=source,origin=origin,time=time}:stamp end
    val stamp_list = map checked_stamp raw_stamps
    val stamps = foldl (fn (s:stamp,table) =>
      dadd (#owner s,#source s) s table)
      (dempty stamp_key_compare) stamp_list
    val _ = control owners stamps
    val max_time = foldl (fn (s:stamp,n) => Int.max(#time s,n)) 0 stamp_list
    val projection = stamp_projection owners stamp_list (project owners ctx)
    val _ = current ()
  in Stored {context=ctx,owners=owners,projection=projection,
    stamps=stamps,next_time=max_time+1} end) ()
fun decode_snapshot request wire =
  if size wire>=8 andalso String.substring(wire,0,8)="HHDLTA02" then
    decode_snapshot_v2 request wire else decode_snapshot_v1 request wire

