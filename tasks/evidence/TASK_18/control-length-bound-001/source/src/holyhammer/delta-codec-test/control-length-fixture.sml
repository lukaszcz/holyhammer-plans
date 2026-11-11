structure ControlLengthFixture = struct
structure V=Codec.V2Syntax
fun vec xs=Vector.fromList xs
fun arena texts marked count : V.arena =
  {atoms=vec texts,descriptors=vec(map(fn i=>
     {compatibility=i,schema=i,witness=SOME i})marked),
   types=vec[],terms=V.owned_table(vec[]),goals=vec[],
   bindings=Vector.tabulate(count,fn _=>{descriptor=0,name=0,goal=0}),
   documents=vec[],rows=vec[]}
fun origin_arena() : V.arena =
  {atoms=vec["a","very-long-row-origin"],
   descriptors=vec[{compatibility=0,schema=0,witness=NONE}],
   types=vec[],terms=V.owned_table(vec[]),goals=vec[],bindings=vec[],
   documents=vec[{descriptor=0,subject=V.Anonymous 0,
     raw=V.OwnedRefs(vec[]),features=vec[]}],
   rows=vec[{document=0,premises=vec[],origins=vec[1],representative=1,
     bytes=8,incidences=0}]}
fun label(false,i)="b"^Int.toString i | label(true,i)="d"^Int.toString i
fun result(Exn.Res n)="ok:"^Int.toString n
  | result(Exn.Exn Interrupt)="interrupt"
  | result(Exn.Exn(Fail s))="fail:"^s
  | result(Exn.Exn(CodecFailure(Resource s)))="resource:"^s
  | result(Exn.Exn e)=General.exnMessage e
fun run old pure data keys doc mode cut fail budget room huge=
  codec_guard 1000000(fn()=>let
    val meter as V.Meter{scratch,peak,work=slot,...}=V.new_meter()
    val Codec.Work{expansion,expansion_limit,...}= !slot
    val _=Option.app(fn maximum=>slot:=Codec.Work{index=ref 0,
      index_limit=maximum,expansion=expansion,
      expansion_limit=expansion_limit})budget
    val fill=case room of NONE=>0|SOME n=>V.scratch_limit-n
    val _=V.reserve meter fill
    val saved=(!codec_compare_bytes,!codec_compare_steps)
    val trace=ref([]:string list) val custom=ref false
    val compares=ref 0 val lengths=ref 0 val validations=ref 0
    fun event s=(trace:=s:: !trace;
      if length(!trace)=cut then
        (if fail then raise Fail "observer"else raise Interrupt)else())
    fun second()=(event "step2";(#2 saved)())
    fun first()=(event "step1";codec_compare_steps:=second;(#2 saved)())
    fun install()=(custom:=true;
      codec_compare_bytes:=(fn n=>(event("bytes:"^Int.toString n);
        (#1 saved)n));codec_compare_steps:=first)
    fun restore()=(custom:=false;codec_compare_bytes:= #1 saved;
      codec_compare_steps:= #2 saved)
    val _=if mode=1 then install()else()
    fun value(false,i)=Vector.sub(keys,i) | value(true,_)=doc
    fun key_length key=(lengths:= !lengths+1;
      if !custom orelse not pure then event("length:"^label key)else();
      if huge then Codec.limit else size(value key))
    fun compare(key,atom)=(compares:= !compares+1;
      if !custom orelse not pure then
        event("compare:"^label key^":"^atom)else();
      codec_string_compare(value key,atom))
    fun validate key=(validations:= !validations+1;
      event("validate:"^label key);
      if mode=2 andalso !validations=2 then install()else
      if mode=2 andalso !validations=4 then restore()else();
      if mode=3 then raise Fail "validation first"else())
    val action=if old then V.test_original_compact_logical_size true
      else if pure then V.test_control_bound_new true true
      else V.logical_size_by_mode true
    val answer=Exn.capture
      (fn()=>action meter data key_length compare validate)()
    val Codec.Work{index,...}= !slot
    val metrics=(!scratch-fill,!peak-fill,!index)
    val _=restore()
  in(result answer,rev(!trace),metrics,!compares,!lengths,!validations)end)()
fun simple old data values doc=run old true data(vec values)doc
  0 0 false NONE NONE false
fun same_result(a,_,_,_,_,_) (b,_,_,_,_,_)=a=b
fun values()=let
  val data=arena["aaa","bbbb","zzzz-noncontrol-is-much-longer"][0,1]4
  val keys=["b","aaa","bbbb","ccccc"]
  val a=simple false data keys "" val b=simple true data keys ""
  val long=String.implode(List.tabulate(10000,fn _=> #"z"))
  val witness=arena["a",long][0,1]3
  val w=simple false witness["b",long,long^"x"]""
  val ow=simple true witness["b",long,long^"x"]""
  val empty=arena["unused-long-text"][]3
  val e=simple false empty["","a","a very long key"]""
  val oe=simple true empty["","a","a very long key"]""
  val origin=simple false(origin_arena())[]"middle-key"
  val oo=simple true(origin_arena())[]"middle-key"
  val binary=arena["\000\255","\255\000\255"][0,1]3
  val bin=simple false binary["\000\255","\255\000\255","\255xxxx"]""
  val obin=simple true binary["\000\255","\255\000\255","\255xxxx"]""
in same_result a b andalso same_result w ow andalso same_result e oe andalso
  same_result origin oo andalso same_result bin obin andalso
  #4 a< #4 b andalso #4 e=0 andalso #4 origin>0 andalso
  #5 a=4 andalso #5 e=3 andalso #6 a=4
end
fun observers()=let
  val data=arena["aaa","bbbb","zzzz-noncontrol"][0,1]4
  val keys=vec["long-key-1","bbbb","another-long-key","aaa"]
  fun pair pure mode cut fail=
    let val a=run false pure data keys ""mode cut fail NONE NONE false
        val b=run true pure data keys ""mode cut fail NONE NONE false
    in #1 a= #1 b andalso #2 a= #2 b andalso
      (if pure andalso mode=2 then true else #5 a= #5 b) andalso
      #6 a= #6 b andalso
      (if mode=1 orelse not pure then #3 a= #3 b andalso #4 a= #4 b
       else true)end
in List.all(fn mode=>pair false mode 0 false)[0,1,2,3] andalso
  List.all(fn mode=>pair true mode 0 false)[1,2,3] andalso
  List.all(fn cut=>pair false 0 cut true andalso pair false 0 cut false)
    [1,2,3,4,5,6,7,8,9,10,11,12] andalso
  List.all(fn cut=>pair true 1 cut true)[1,2,3,4,5,6,7,8,9,10]
end
fun limits()=let
  val data=arena["a","b"][0,1]2 val keys=vec["long-key","longer-key"]
  fun one old budget room huge=run old true data keys ""
    0 0 false budget room huge
  val current=one false NONE NONE false
  val prior=one true NONE NONE false
  val bytes=32+8*2
  fun custom old budget room=run old true data keys ""
    1 0 false budget room false
in #1 current= #1 prior andalso #3 current<> #3 prior andalso
  let val(s,p,w)= #3 current val(os,opk,ow)= #3 prior
  in s=os andalso p=opk andalso w<ow end andalso
  String.isPrefix "ok:"(#1(one false(SOME 0)NONE false)) andalso
  #1(one true(SOME 0)NONE false)="resource:index work" andalso
  #1(one false NONE(SOME(bytes-1))false)=
    #1(one true NONE(SOME(bytes-1))false) andalso
  #1(one false NONE NONE true)= #1(one true NONE NONE true) andalso
  #1(one false NONE NONE true)="resource:wire" andalso
  custom false(SOME 0)NONE=custom true(SOME 0)NONE
end
fun interrupts()=let
  val data=arena["aaa","bbbb","zz"][0,1]4
  val keys=vec["long-key-1","bbbb","another-long-key","aaa"]
  fun one mode cut fail=let
    val a=run false true data keys ""mode cut fail NONE NONE false
    val b=run true true data keys ""mode cut fail NONE NONE false
    val retry=run false true data keys ""0 0 false NONE NONE false
  in #1 a= #1 b andalso #2 a= #2 b andalso #6 a= #6 b andalso
    String.isPrefix "ok:"(#1 retry)end
in List.all(fn cut=>one 1 cut false andalso one 1 cut true)
    [1,2,3,4,5,6,7,8,9,10,20,30] andalso
  one 3 0 false andalso one 0 1 false
end
fun with_old flag action=let val saved= !V.test_control_bound_old
  val _=V.test_control_bound_old:=flag
  val answer=Exn.capture action()
  val _=V.test_control_bound_old:=saved
in Exn.release answer end
fun public()=let
  fun one old=with_old old(fn()=>
    (FeatureHashSetFixture.public false,
     FeatureHashSetFixture.malformed false))
in one false=one true end
end
fun test_control_length_values()=ControlLengthFixture.values()
fun test_control_length_observers()=ControlLengthFixture.observers()
fun test_control_length_limits()=ControlLengthFixture.limits()
fun test_control_length_interrupts()=ControlLengthFixture.interrupts()
fun test_control_length_public()=ControlLengthFixture.public()
