structure ParsedTermPackFixture = struct
structure V=Codec.V2Syntax
fun word n=String.implode(List.tabulate(4,fn i=>Char.chr
  (IntInf.toInt((n div IntInf.pow(256,3-i)) mod 256))))
fun words ns=String.concat(map(word o IntInf.fromInt)ns)
fun text s=word(IntInf.fromInt(size s))^s
fun wire atoms types terms=let
  val body=word(IntInf.fromInt atoms)^String.concat(List.tabulate(atoms,
      fn i=>text("a"^StringCvt.padLeft #"0" 3(Int.toString i))))^
    words[0,types]^String.concat(List.tabulate(types,fn _=>words[0,0]))^
    word(IntInf.fromInt(length terms))^String.concat terms^words[0,0,0,0]
  val raw="HHDLTA02"^word(IntInf.fromInt(size body))^body
in raw^Codec.checksum raw end
fun sample n=wire n n
  [words[0,n-1,n-1],words[1]^word 4294967295^words[n-1],
   words[2,n-1,n-1,n-1],words[3,2,0],words[4,n-1,1]]
fun with_mode old bits action=let
  val saved=(!V.test_pack_old,!V.test_pack_bits,!V.test_pack_tick)
  val _=V.test_pack_old:=old val _=V.test_pack_bits:=bits
  val _=V.test_pack_tick:=(fn()=>())
  val answer=Exn.capture action()
  val(a,b,c)=saved
  val _=V.test_pack_old:=a val _=V.test_pack_bits:=b
  val _=V.test_pack_tick:=c
in Exn.release answer end
fun parsed old bits raw=with_mode old bits(fn()=>let
  val meter=V.new_meter()
  val arena=V.parse meter{owner=raw,start=0,len=size raw}
in(arena,meter)end)
fun all_terms (arena:V.arena)=Vector.tabulate(V.table_length(#terms arena),
  fn i=>V.table_sub(#terms arena,i))
fun work(V.Meter{work,...})=let val Codec.Work{index,...}= !work in index end
fun values()=let
  fun one n=let val raw=sample n
    val(a,m)=parsed false Word.wordSize raw
    val(b,old)=parsed true Word.wordSize raw
    val(c,wide)=parsed false 31 raw
    val initial= !(work m) val old_initial= !(work old)
    val wide_initial= !(work wide)
    val V.Meter{scratch,peak,...}=m
    val V.Meter{scratch=os,peak=opk,...}=old
    val V.Meter{scratch=ws,peak=wpk,...}=wide
  in initial=old_initial andalso initial=wide_initial andalso
    !scratch= !os andalso !scratch= !ws andalso !peak= !opk andalso
    !peak= !wpk andalso all_terms a=all_terms b andalso
    all_terms a=all_terms c andalso
    (case V.table_sub(#terms a,1)of V.Bound(4294967295,t)=>t=n-1|_=>false)
  end
  fun terms n=let
    val raw=wire 1 1(List.tabulate(n,fn i=>if i=0 then words[0,0,0]
      else if i mod 2=0 then words[4,0,i-1]else words[3,i-1,0]))
    val(a,_)=parsed false Word.wordSize raw
    val(b,_)=parsed true Word.wordSize raw
    val(c,_)=parsed false 31 raw
  in all_terms a=all_terms b andalso all_terms a=all_terms c end
  val empty=wire 0 0[]
  val(a,_)=parsed false Word.wordSize empty
  val(b,_)=parsed true Word.wordSize empty
  fun boundary bits expected=with_mode false bits(fn()=>
    (ignore(V.parse(V.new_meter())
      {owner=sample 2,start=0,len=size(sample 2)});
     !V.test_pack_adopted=expected))
in List.all one[1,2,3,4,7,8,9,15,16,17,31,32,33] andalso
  List.all terms[1,2,3,4,5,7,8,9,15,16,17,31,32,33,34,512] andalso
  all_terms a=all_terms b andalso V.table_length(#terms a)=0 andalso
  boundary 35 false andalso boundary 36 (Word.wordSize>=36)
end
fun outcome(Exn.Res t)=SOME t
  | outcome(Exn.Exn _)=NONE
fun result_kind(Exn.Res _)="ok"
  | result_kind(Exn.Exn Interrupt)="interrupt"
  | result_kind(Exn.Exn(CodecFailure(Resource s)))="resource:"^s
  | result_kind(Exn.Exn(Fail s))="fail:"^s
  | result_kind(Exn.Exn e)=General.exnMessage e
fun hooks_one old bits i stop fail=let
  val(a,_)=parsed old bits(sample 3)
  val saved=(!codec_compare_bytes,!codec_compare_steps)
  val trace=ref([]:int list)
  fun second()=(trace:=2:: !trace;
    if length(!trace)=stop then
      (if fail then raise Fail "observer"else raise Interrupt)else())
  fun first()=(trace:=1:: !trace;codec_compare_steps:=second;
    if stop=1 then(if fail then raise Fail "observer"else raise Interrupt)
    else())
  val _=codec_compare_bytes:=(fn _=>())
  val _=codec_compare_steps:=first
  val answer=Exn.capture(fn()=>V.table_cursor_sub(#terms a,i))()
  val _=codec_compare_bytes:= #1 saved val _=codec_compare_steps:= #2 saved
in(result_kind answer,outcome answer,rev(!trace))end
fun hooks()=let
  fun same i stop fail=hooks_one false Word.wordSize i stop fail=
    hooks_one true Word.wordSize i stop fail andalso
    hooks_one false 31 i stop fail=hooks_one true Word.wordSize i stop fail
  val raw=sample 3
  (* Parse under standard hooks, then install a custom observer afterwards. *)
  val(a,_)=parsed false Word.wordSize raw
  fun zero i=let val saved= !codec_compare_steps val count=ref 0
    val _=codec_compare_steps:=(fn()=>count:= !count+1)
    val answer=Exn.capture(fn()=>V.table_cursor_sub(#terms a,i))()
    val _=codec_compare_steps:=saved
  in !count=0 andalso result_kind answer<>"ok" end
in List.all(fn i=>List.all(fn stop=>same i stop false andalso
    same i stop true)[0,1,2,3,4])[0,1,2,3,4] andalso
  zero ~1 andalso zero 5 andalso
  #3(hooks_one false Word.wordSize 2 0 false)=[1,2,2,2]
end
fun work_cases()=let
  fun one old bits=let val(a,m)=parsed old bits(sample 3)
    val start_work= !(work m)
    val _=Vector.app(fn i=>ignore(V.table_sub(#terms a,i)))
      (Vector.fromList[0,1,2,3,4])
  in !(work m)-start_work end
  fun cursor old bits=codec_guard 1000000(fn()=>let
    val(a,_)=parsed old bits(sample 3)
    val used=case !Codec.comparison_budget of SOME n=>n
      |NONE=>raise Fail "comparison budget"
    val start_work= !used
    val _=Vector.app(fn i=>ignore(V.table_cursor_sub(#terms a,i)))
      (Vector.fromList[0,1,2,3,4])
  in !used-start_work end)()
  fun limited i=let val(a,m)=parsed false Word.wordSize(sample 3)
    val V.Meter{work=slot,...}=m
    val Codec.Work{expansion,expansion_limit,...}= !slot
    val _=slot:=Codec.Work{index=ref 0,index_limit=1,
      expansion=expansion,expansion_limit=expansion_limit}
    val first=Exn.capture(fn()=>V.table_sub(#terms a,i))()
    val second=Exn.capture(fn()=>V.table_sub(#terms a,i))()
  in result_kind first="ok" andalso
    result_kind second="resource:index work" end
in one false Word.wordSize=5 andalso one true Word.wordSize=16 andalso
  one false 31=16 andalso cursor false Word.wordSize=5 andalso
  cursor true Word.wordSize=16 andalso cursor false 31=16 andalso
  List.all limited[0,1,2,3,4]
end
fun parse_result old raw stop budget=with_mode old Word.wordSize(fn()=>let
  val meter as V.Meter{work=slot,...}=V.new_meter()
  val Codec.Work{expansion,expansion_limit,...}= !slot
  val _=slot:=Codec.Work{index=ref 0,index_limit=budget,
    expansion=expansion,expansion_limit=expansion_limit}
  val ticks=ref 0
  val _=V.test_pack_tick:=(fn()=>(ticks:= !ticks+1;
    if !ticks=stop then raise Interrupt else()))
  val result=Exn.capture(fn()=>ignore(V.parse meter
    {owner=raw,start=0,len=size raw}))()
in(result_kind result,!(work meter),!ticks)end)
fun errors()=let
  val cases=[sample 3,wire 0 0[],wire 1 1[words[5]],
    wire 1 1[words[0,1,0]],wire 1 1[words[0,0,1]],
    wire 1 1[words[1,0,1]],wire 1 1[words[2,0,1,0]],
    wire 1 1[words[3,0,0]],wire 1 1[words[4,0,0]],
    wire 0 0[words[1,0,0]],wire 1 1[words[2,0,0]]]
  fun same raw stop budget=parse_result false raw stop budget=
    parse_result true raw stop budget
in List.all(fn raw=>List.all(fn stop=>same raw stop 1000000)
    [0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,20,25,30,40,50]
    andalso List.all(fn budget=>same raw 0 budget)
      [0,1,2,3,4,5,6,7,8,9,10,15,20,30,40,50,60,100])cases
end
fun public()=let
  fun once old bits=with_mode old bits(fn()=>
    (FeatureHashSetFixture.public false,
     FeatureHashSetFixture.malformed false))
  val current=once false Word.wordSize
in current=once true Word.wordSize andalso current=once false 31 end
end
fun test_parsed_term_values()=ParsedTermPackFixture.values()
fun test_parsed_term_hooks()=ParsedTermPackFixture.hooks()
fun test_parsed_term_work()=ParsedTermPackFixture.work_cases()
fun test_parsed_term_errors()=ParsedTermPackFixture.errors()
fun test_parsed_term_public()=ParsedTermPackFixture.public()
