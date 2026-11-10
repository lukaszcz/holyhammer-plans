(* Isolated oracle: identical builder programs and semantic debit ledgers.
   Only optional header admission differs; the eager planner stays unchanged. *)
structure StreamGoalFixture = struct
structure V = Codec.V2Syntax
fun semantic (name,_) = List.exists(fn key=>key=name)
  ["step","decimal","size","output","epoch"]
fun recorded enabled evict data budget stop = codec_guard 1000000 (fn()=>let
  val previous= !V.test_stream_enabled
  val _=V.test_stream_enabled:=enabled
  val meter=V.new_meter()
  val V.Meter {scratch,work,...}=meter
  val builder=V.new_program_builder meter (Vector.length(#goals data))
  val view=V.materializer_with_stream (#capture builder)
    (#stream builder) meter data
  val _=V.test_stream_enabled:=previous
  val _=Vector.appi(fn(i,_)=>ignore(#goal_size view i)) (#goals data)
  val _=if not evict then () else let
    val amount=V.scratch_limit- !scratch+1
    val _=V.reserve meter amount
  in V.release meter amount end
  val _= #enable builder ()
  val _=case budget of NONE=>() | SOME n=>let
    val Codec.Work {expansion,expansion_limit,...}= !work
  in work:=Codec.Work {index=ref 0,expansion=expansion,
    index_limit=n,expansion_limit=expansion_limit} end
  val events=ref([] : (string * IntInf.int) list)
  val index=ref 0
  fun event value=if semantic value then
    (events:=value:: !events;index:= !index+1;
     if stop=SOME(!index) then raise Interrupt else ()) else ()
  val _=V.test_length_event:=event
  val before_calls= !V.test_stream_calls
  val result=Exn.capture(fn()=>
    (Vector.appi(fn(i,_)=> #validate_goal view i) (#goals data);
     Vector.foldr(fn(program,rest)=>
       Word8Vector.foldr(op ::) [] program::rest) [] (#freeze builder()))) ()
  val calls= !V.test_stream_calls-before_calls
  val _=V.test_length_event:=(fn _=>())
  val trace=rev(!events)
  val _= #close builder ()
  val _= #close view ()
  val charge= !scratch
  val value=case result of Exn.Res programs=>SOME programs | _=>NONE
  val error=case result of Exn.Res _=>"ok"
    | Exn.Exn cause=>General.exnMessage cause
in (value,error,trace,charge,calls) end) ()
fun parity () = let
  fun one (n,width,extra)=let
    val data=ScalarGoalFixture.arena n width extra
    val (old,cause,trace,charge,_)=recorded false false data NONE NONE
    val (now,why,events,held,calls)=recorded true false data NONE NONE
  in old=now andalso cause=why andalso trace=events andalso
    charge=0 andalso held=0 andalso calls=Vector.length(#goals data) end
  val base=LengthFixture.arena 0
  val tiny={atoms= #atoms base,descriptors= #descriptors base,
    types=Vector.fromList[V.Var 0],
    terms=V.owned_table(Vector.fromList[V.Free(4,0)]),
    goals=Vector.fromList[{hypotheses=Vector.fromList[],conclusion=0}],
    bindings= #bindings base,documents= #documents base,rows= #rows base}
    :V.arena
  val (old_tiny,cause,trace,charge,_)=recorded false false tiny NONE NONE
  val (new_tiny,why,events,held,calls)=recorded true false tiny NONE NONE
  val minimal=old_tiny=new_tiny andalso cause=why andalso trace=events andalso
    charge=0 andalso held=0 andalso calls=1
in minimal andalso List.all one
  [(0,0,0),(9,9,8),(10,10,9),(255,255,98),
   (256,256,99),(4097,257,256)] end
fun fallback () = let
  val data=ScalarGoalFixture.arena 4097 257 100
  val (old,cause,trace,charge,_)=recorded false false data NONE NONE
  val (now,why,events,held,calls)=recorded true true data NONE NONE
in old=now andalso cause=why andalso trace=events andalso
  charge=0 andalso held=0 andalso calls=0 end
fun limits () = let
  val data=ScalarGoalFixture.arena 4097 257 10
  fun one n=let
    val (old,cause,trace,charge,_)=recorded false false data (SOME n) NONE
    val (now,why,events,held,_)=recorded true false data (SOME n) NONE
  in old=now andalso cause=why andalso trace=events andalso charge=held end
  val (_,_,trace,_,_)=recorded false false data NONE NONE
  val count=length trace
  fun cut n=let
    val (old,cause,events,charge,_)=recorded false false data NONE (SOME n)
    val (now,why,actual,held,_)=recorded true false data NONE (SOME n)
  in old=now andalso cause=why andalso events=actual andalso charge=held end
in List.all one [0,1,4,9,24,64,128,256,1024,4096] andalso
  List.all cut [1,2,count div 4,count div 2,count-1,count] end
fun room () = codec_guard 1000000 (fn()=>let
  val data=ScalarGoalFixture.arena 4097 257 10
  val meter as V.Meter {scratch,...}=V.new_meter()
  val builder=V.new_program_builder meter (Vector.length(#goals data))
  val view=V.materializer_with_stream (#capture builder)
    (#stream builder) meter data
  val _=Vector.appi(fn(i,_)=>ignore(#goal_size view i)) (#goals data)
  val fee= V.stream_header_fee (#header_owner builder)
  fun admits ()=V.test_stream_packed_room meter data view true fee
    (!(#total builder)) (!(#maximum builder)) (IntInf.fromInt Codec.limit)
  fun at n = let val _=V.reserve meter n
    val result=admits()
    val _=V.release meter n
  in result end
  fun boundary lo hi=if hi-lo<=1 then lo else let
    val middle=lo+(hi-lo) div 2
  in if at middle then boundary middle hi else boundary lo middle end
  val n=boundary 0 (V.scratch_limit- !scratch)
  val _=V.reserve meter n
  val live=admits()
  val old_false=not(V.test_stream_packed_room meter data view true 0
    (!(#total builder)) (!(#maximum builder)) (IntInf.fromInt Codec.limit))
  val _= #drop_headers builder ()
  val dead=V.test_stream_packed_room meter data view false 0
    (!(#total builder)) (!(#maximum builder)) (IntInf.fromInt Codec.limit)
  val _=V.reserve meter 1
  val denied=not(V.test_stream_packed_room meter data view false 0
    (!(#total builder)) (!(#maximum builder)) (IntInf.fromInt Codec.limit))
  val _=V.release meter (n+1)
  val _= #close builder ()
  val _= #close view ()
in fee>0 andalso live andalso old_false andalso dead andalso denied
  andalso !scratch=0 end) ()

fun fixed () = codec_guard 1000000 (fn()=>let
  val data=ScalarGoalFixture.arena 4097 257 10
  val prior=V.materializer (V.new_meter()) data
  val _=ignore(#goal_size prior 0)
  val peak= #planning_peak prior ()
  val _= #close prior ()
  val meter as V.Meter {scratch,...}=V.new_meter()
  val builder=V.new_program_builder meter (Vector.length(#goals data))
  val view=V.materializer_with_stream (#capture builder)
    (#stream builder) meter data
  val amount=V.scratch_limit- !scratch-peak-2047
  val _=V.reserve meter amount
  val _=ignore(#goal_size view 0)
  val denied=V.stream_header_fee (#header_owner builder)=0
  val _=V.release meter amount
  val _=Vector.appi(fn(i,_)=>ignore(#goal_size view i)) (#goals data)
  val _= #enable builder ()
  val _=Vector.appi(fn(i,_)=> #validate_goal view i) (#goals data)
  val programs=Vector.foldr(fn(program,rest)=>
    Word8Vector.foldr(op ::) [] program::rest) [] (#freeze builder())
  val _= #close builder ()
  val _= #close view ()
  val (old,_,_,_,_)=recorded false false data NONE NONE
in denied andalso old=SOME programs andalso !scratch=0 end) ()
fun registry () = codec_guard 1000000 (fn()=>let
  val data=ScalarGoalFixture.arena 4097 257 0
  val meter as V.Meter {scratch,evictions,...}=V.new_meter()
  val builder=V.new_program_builder meter (Vector.length(#goals data))
  val view=V.materializer_with_stream (#capture builder)
    (#stream builder) meter data
  val original= !evictions
  val baseline= !scratch
  val _=ignore(#goal_size view 0)
  val fee=V.stream_header_fee (#header_owner builder)
  val registered=length(!evictions)=length original+1
  val current= !evictions
  val _=V.reserve meter 96
  val intruder=ref(NONE : (unit -> unit) option)
  val _=evictions:=intruder::current
  val stopped=Exn.capture (#drop_headers builder) ()
  val held=V.stream_header_fee (#header_owner builder)=fee
  val _=evictions:=current
  val _= #drop_headers builder ()
  val same=PolyML.pointerEq(!evictions,original)
  val _=V.release meter 96
  val clean= !scratch=baseline
  val _= #close builder ()
  val _= #close view ()
in fee>=2048 andalso registered andalso held andalso same andalso clean
  andalso !scratch=0 andalso
  (case stopped of Exn.Exn(CodecFailure(Internal
    "stream registration order"))=>true | _=>false) end) ()

end
fun test_stream_goal_parity ()=StreamGoalFixture.parity()
fun test_stream_goal_fallback ()=StreamGoalFixture.fallback()
fun test_stream_goal_limits ()=StreamGoalFixture.limits()
fun test_stream_goal_room ()=StreamGoalFixture.room()
fun test_stream_goal_fixed ()=StreamGoalFixture.fixed()
fun test_stream_goal_registry ()=StreamGoalFixture.registry()

structure StreamGoalEarly = struct
structure V = Codec.V2Syntax
fun run wire = let
  fun run enabled kind = codec_guard 1000000 (fn()=>let
    val meter as V.Meter {scratch,evictions,...}=V.new_meter()
    val arena=V.parse meter {owner=wire,start=0,len=size wire}
    val previous= !V.test_stream_enabled
    val _=V.test_stream_enabled:=enabled
    val fired=ref false
    val _=test_identity_probe:=(fn at=>if at="stream-preflight" then
      (fired:=true;if kind=0 then raise CodecFailure(Resource "early stream")
       else if kind=1 then raise Fail "early stream"
       else if kind=2 then raise Interrupt
       else Thread.interrupt(Thread.self())) else ())
    val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.private_interrupts (fn _=>V.prepare meter arena)) ()
    val _=test_identity_probe:=(fn _=>())
    val balance= !scratch
    val cause=case result of Exn.Exn error=>General.exnMessage error
      | _=>"unexpected success"
    val retried=V.prepare meter arena
    val size=V.with_prepared retried (fn{legacy_size,view,...}=>
      (#close view ();legacy_size))
    val final= !scratch
    val _=V.test_stream_enabled:=previous
  in (!fired,cause,balance,size,final,length(!evictions)) end) ()
  fun one kind=let val (fired,cause,balance,size,held,registered)=run false kind
    val (fired',cause',balance',size',held',registered')=run true kind
  in fired andalso fired' andalso cause=cause' andalso
    balance=balance' andalso size=size' andalso held=held' andalso
    registered=registered' end
in List.all one [0,1,2,3] end
end
fun test_stream_goal_early wire=StreamGoalEarly.run wire
