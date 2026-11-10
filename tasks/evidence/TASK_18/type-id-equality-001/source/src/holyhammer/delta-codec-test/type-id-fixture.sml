structure TypeIdFixture = struct
open Codec
fun result (Exn.Res ())="ok"
  | result (Exn.Exn Interrupt)="interrupt"
  | result (Exn.Exn (Fail s))="fail:"^s
  | result (Exn.Exn (CodecFailure(Resource s)))="resource:"^s
  | result (Exn.Exn (CodecFailure(Internal s)))="internal:"^s
  | result (Exn.Exn e)="other:"^General.exnMessage e
fun run disabled canonical mode remaining observer =
  codec_guard 1000000 (fn()=>let
    val old_disabled= !test_type_ids_disabled
    val old_bytes= !codec_compare_bytes
    val old_steps= !codec_compare_steps
    val _=test_type_ids_disabled:=disabled
    val events=ref ([]:int list)
    val calls=ref 0
    fun compare ()=(calls:= !calls+1;events:=0:: !events;
      if observer=2 then raise Interrupt else old_steps())
    val _=if observer=0 then () else
      (codec_compare_steps:=compare;
       codec_compare_bytes:=(fn n=>(events:=n:: !events;old_bytes n)))
    val Work{index,expansion,...}=new_work 1000000
    val fuel=Work{index=index,expansion=expansion,
      index_limit=8000000,expansion_limit=4000000}
    val owner=ref()
    val layout=if canonical then PrecheckedLayout owner
      else RetainCanonical(SOME owner)
    val graph=new_recipe_graph NONE (ref(dempty codec_string_compare))
      fuel [] false false 30 (fn _=>()) layout
    fun define i parts=ignore(#verified graph
      (CheckedDefinition(owner,i,parts)))
    fun funty a b=[Text "t",Text "min",Text "fun",Index a,Index b]
    fun prepare ()=let
      val _=define 0 [Text "v",Text "'a"]
      val _=define 1 [Text "t",Text "min",Text "bool"]
      fun deep i=if i=11 then () else
        (define i (funty (if i=2 then 0 else i-1)
          (if i=2 then 0 else i-1));deep(i+1))
      val _=deep 2
      val _=define 11 (funty (if mode=1 then 2 else 10) 1)
      val _=define 12 [Text "C",Text "fixture",Text "P",Index 11]
      val _=define 13 [Text "F",Text "x",Index 10]
      val _=define 14 [Text "B",Index 0,Index 0]
      val _=define 15 [Text "L",Index 0,Index 14]
    in () end
    fun action ()=let
      val _=prepare()
      val _=calls:=0
      val _=events:=[]
      val _=expansion:=4000000-remaining
      val _=if mode=3 then ignore(#verified graph
          (CheckedDefinition(ref(),16,[Text "F",Text "x",Index 0])))
        else if mode=4 then define 16 [Text "F",Text "x",Index 29]
        else define 16 [Text "A",Index 12,
          Index(if mode=1 then 15 else if mode=2 then 14 else 13)]
      val _=if mode>=3 then () else #scope graph ([],Index 16)
    in () end
    val outcome=Exn.capture action ()
    val spent= !expansion-(4000000-remaining)
    val trace=rev(!events)
    val _=codec_compare_bytes:=old_bytes
    val _=codec_compare_steps:=old_steps
    val _=test_type_ids_disabled:=old_disabled
  in (result outcome,spent,trace) end)()
fun semantic ()=List.all(fn mode=>let
    val (a,_,_)=run true true mode 4000000 0
    val (b,_,_)=run false true mode 4000000 0
    val (c,_,_)=run false false mode 4000000 0
    val expected=case mode of 0=>"ok" | 1=>"ok"
      | 2=>"fail:application domain"
      | 3=>"internal:recipe certificate scope" | _=>"fail:forward"
  in a=expected andalso a=b andalso a=c end) [0,1,2,3,4]
fun work ()=let
  val (old,old_work,_)=run true true 0 4000000 0
  val (fast,fast_work,_)=run false true 0 4000000 0
  val (zero,_,_)=run false true 0 0 0
  val (small,_,_)=run false true 0 fast_work 0
  val (short,_,_)=run false true 0 (fast_work-1) 0
in old="ok" andalso fast=old andalso old_work>fast_work+1000 andalso
  zero="resource:expansion work" andalso small="ok" andalso
  short="resource:expansion work" end
fun hooks ()=let
  val old=run true true 0 4000000 1
  val current=run false true 0 4000000 1
  val (good,_,trace)=current
  val irq_old=run true true 0 4000000 2
  val irq_current=run false true 0 4000000 2
  val (interrupted,_,_)=irq_current
  val (retry,_,_)=run false true 0 4000000 0
in good="ok" andalso length trace>1000 andalso old=current andalso
  irq_old=irq_current andalso interrupted="interrupt" andalso retry="ok"
end
fun scope_test disabled depth shared = codec_guard 1000000 (fn()=>let
  val old= !test_type_ids_disabled
  val _=test_type_ids_disabled:=disabled
  val count=if shared then 5+3*depth else 4+depth
  val fuel=Work{index=ref 0,expansion=ref 0,
    index_limit=8000000,expansion_limit=200000000}
  val owner=ref()
  val graph=new_recipe_graph NONE (ref(dempty codec_string_compare))
    fuel [] false false count (fn _=>()) (PrecheckedLayout owner)
  fun define i parts=ignore(#verified graph
    (CheckedDefinition(owner,i,parts)))
  val _=define 0 [Text "t",Text "min",Text "bool"]
  val _=define 1 [Text "t",Text "min",Text "fun",Index 0,Index 0]
  val _=if shared then define 2
      [Text "t",Text "min",Text "fun",Index 0,Index 1] else ()
  val const=if shared then 3 else 2
  val leaf=if shared then 4 else 3
  val _=define const [Text "C",Text "fixture",Text "P",
    Index(if shared then 2 else 1)]
  val _=define leaf [Text "F",Text "p",Index 0]
  fun build 0 last=last
    | build n last=if shared then let
        val i=5+3*(depth-n)
        val _=define i [Text "A",Index const,Index last]
        val _=define(i+1)[Text "A",Index i,Index last]
      in build(n-1)(i+1) end else let
        val i=4+depth-n
        val _=define i [Text "A",Index const,
          Index last]
      in build(n-1)i end
  val outcome=Exn.capture(fn()=>
    #scope graph([],Index(build depth leaf)))()
  val _=test_type_ids_disabled:=old
in result outcome end)()
fun limits ()=
  (* A shared Boolean DAG exceeds the literal expanded-node cap without
     approaching the separate depth or actual-expansion-work limits. *)
  scope_test false 22 true="resource:scope depth/work" andalso
  scope_test true 22 true="resource:scope depth/work" andalso
  List.all(fn disabled=>scope_test disabled 4096 false="ok" andalso
    scope_test disabled 4097 false="resource:scope depth/work") [false,true]
end
fun test_type_ids_semantics ()=TypeIdFixture.semantic()
fun test_type_ids_work ()=TypeIdFixture.work()
fun test_type_ids_hooks ()=TypeIdFixture.hooks()
fun test_type_ids_limits ()=TypeIdFixture.limits()
