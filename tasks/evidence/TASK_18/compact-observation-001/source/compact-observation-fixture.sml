structure CompactObservationFixture = struct
fun failure(CodecFailure(Resource s))="resource:"^s
  | failure(CodecFailure(Malformed s))="malformed:"^s
  | failure(CodecFailure(Internal s))="internal:"^s
  | failure Interrupt="interrupt"
  | failure e=General.exnMessage e
fun run old compact mode authority stop = let
  val theorem=arithmeticTheory.ADD1
  val truth=DB.fetch "bool" "TRUTH"
  val facts=[("p",theorem),("alias",theorem),("pure",truth)]
  fun make_context compatibility schema facts=context
    {environment=Context.snapshot(),compatibility=compatibility,
     schema=schema,facts=facts}
  val source=make_context "compact-observation" "features" facts
  val target=make_context (if mode=3 then "foreign" else "compact-observation")
    (if mode=4 then "other-features" else "features")
    (if mode=1 then List.filter(fn(n,_)=>n<>"alias")facts else facts)
  fun observation subject theorem fs ps origin=case human source
      {subject=subject,theorem=theorem,features=fs,dependencies=SOME ps,
       original_count=length ps,definition=false,provenance=origin} of
        Verified value=>value | _=>raise Fail "observation fixture input"
  val first=observation Anonymous truth ["x","y"]
    ["p","alias","pure"] "z"
  val second=observation Anonymous truth ["x","y"]
    ["p","alias","pure"] "a"
  val saved=observation(Saved "p")theorem ["saved"] ["p","alias"] "saved"
  val pure=observation Anonymous truth ["pure"] ["pure"] "pure"
  val state=foldl(fn(obs,s)=> #state(add{epoch=epoch s,observation=obs}s))
    (empty source)[first,second,saved,pure]
  val wire=encode_snapshot(SOME(hhAuthority.fixture "first"))state
  val previous=(!Codec.test_compact_observation_old,
    !Codec.test_compact_observation_reused,
    !Codec.test_compact_premises_reused,!test_v2_probe,
    !test_identity_probe,!Codec.V2Syntax.test_length_event)
  val _=Codec.test_compact_observation_old:=old
  val _=Codec.test_compact_observation_reused:=0
  val _=Codec.test_compact_premises_reused:=0
  val events=ref([]:(string*IntInf.int)list)
  val calls=ref 0
  fun event value=(events:=value:: !events;calls:= !calls+1;
    if stop=SOME(!calls) then raise Interrupt else ())
  val _=test_v2_probe:=(fn name=>event("v2:"^name,0))
  val _=test_identity_probe:=(fn name=>event("identity:"^name,0))
  val _=Codec.V2Syntax.test_length_event:=(fn(name,n)=>event("meter:"^name,n))
  val _=hhAuthority.fixture_reset_checks()
  val ns_calls=ref 0
  val _=hhAuthority.fixture_check_probe(fn()=>
    (ns_calls:= !ns_calls+1;event("current",IntInf.fromInt(!ns_calls));
     if mode=5 andalso !ns_calls=3 then hhAuthority.fixture_dirty true
     else ()))
  val before_key=Context.snapshot_key(Context.snapshot())
  val before_serial=Context.mutation_serial()
  val answer=Exn.capture(fn()=>test_checked_identity_mode compact NONE
    (fn()=>decode_snapshot{context=target,
      authority=SOME(hhAuthority.fixture authority)}wire))()
  val trace=rev(!events)
  val checks=hhAuthority.fixture_checks()
  val reused= !Codec.test_compact_observation_reused
  val premises= !Codec.test_compact_premises_reused
  val _=hhAuthority.fixture_check_probe(fn()=>())
  val _=hhAuthority.fixture_dirty false
  val (prior_old,prior_reused,prior_ps,prior_v2,prior_identity,prior_meter)=
    previous
  val _=Codec.test_compact_observation_old:=prior_old
  val _=Codec.test_compact_observation_reused:=prior_reused
  val _=Codec.test_compact_premises_reused:=prior_ps
  val _=test_v2_probe:=prior_v2
  val _=test_identity_probe:=prior_identity
  val _=Codec.V2Syntax.test_length_event:=prior_meter
  fun inspect stored=let val projected=snapshot_projection stored
    in (usage projected,premise_counts projected,document_counts projected,
      document_entries projected,observation_entries projected,
      inactive_reasons projected,snapshot_retained_usage stored,
      snapshot_inactive_count stored,encode_retained stored,
      encode_snapshot(SOME(hhAuthority.fixture "first"))projected) end
  val observed=case answer of Exn.Res(stored,stats)=>
      ("ok",SOME(inspect stored), #chosen stats)
    | Exn.Exn e=>(failure e,NONE,0)
  val unchanged=before_key=Context.snapshot_key(Context.snapshot()) andalso
    before_serial=Context.mutation_serial()
in (observed,trace,checks,reused,premises,unchanged) end
fun comparable(a,b,c,_,_,f)=(a,b,c,f)
fun pair compact mode authority stop=
  comparable(run true compact mode authority stop)=
  comparable(run false compact mode authority stop)
fun active()=let
  val ((status,summary,chosen),_,_,reused,premises,unchanged)=
    run false true 0 "second" NONE
  val (_,_,_,old_reused,_,_)=run true true 0 "second" NONE
in status="ok" andalso Option.isSome summary andalso chosen=1 andalso
  reused>0 andalso premises>0 andalso old_reused=0 andalso unchanged andalso
  pair true 0 "second" NONE end
fun aliases()=let
  val ((_,summary,_),_,_,_,_,_)=run false true 0 "second" NONE
  val filtered=case summary of SOME(_,counts,_,_,observations,_,_,_,_,_)=>
      length counts=2 andalso List.exists
        (fn {premises,effective,...}=>length premises>length effective)
        observations
    | NONE=>false
in filtered andalso pair true 0 "second" NONE end
fun fallback()=List.all(fn(compact,mode,authority)=>let
  val ((status,summary,chosen),_,_,reused,_,unchanged)=
    run false compact mode authority NONE
  val generic=not compact orelse mode=3 orelse mode=4
in status="ok" andalso Option.isSome summary andalso unchanged andalso
  (if generic then chosen=0 andalso reused=0 else true) andalso
  (if authority="deny" then reused=0 else true) andalso
  pair compact mode authority NONE end)
  [(true,1,"second"),(true,0,"deny"),(true,3,"second"),
   (true,4,"second"),(false,0,"second")]
fun interrupts()=let
  val (_,events,_,_,_,_)=run false true 0 "second" NONE
  val cuts=Lib.mk_set[1,length events div 2+1,length events]
  fun one cut=let
    val ((status,_,_),_,_,_,_,unchanged)=run false true 0 "second"(SOME cut)
    val ((retry,_,_),_,_,_,_,_)=run false true 0 "second" NONE
  in status="interrupt" andalso retry="ok" andalso unchanged andalso
    pair true 0 "second"(SOME cut) end
in List.all one cuts end
fun fences()=let
  val ((status,_,_),trace,checks,_,_,_)=run false true 5 "second" NONE
  val ((retry,_,_),_,_,_,_,_)=run false true 0 "second" NONE
in status<>"ok" andalso checks>=3 andalso not(null trace) andalso
  retry="ok" andalso pair true 5 "second" NONE end
end
fun test_compact_observation_active()=CompactObservationFixture.active()
fun test_compact_observation_aliases()=CompactObservationFixture.aliases()
fun test_compact_observation_fallback()=CompactObservationFixture.fallback()
fun test_compact_observation_interrupts()=CompactObservationFixture.interrupts()
fun test_compact_observation_fences()=CompactObservationFixture.fences()
