structure FeatureHashSetFixture = struct
fun old values=unique Int.compare values
fun values()=let
  val edges=List.mapPartial I [Int.minInt,SOME ~1,SOME 0,SOME 1,Int.maxInt]
  val cases=[[],[0],[1,0],[1,1],[2,~1,2,0,~1],edges,rev edges,
    List.tabulate(512,fn i=>i),List.tabulate(512,fn i=>511-i),
    List.tabulate(512,fn i=>(i*37)mod 19-9)]
  val generated=List.tabulate(64,fn n=>List.tabulate(n*8,
    fn i=>(i*97+n*13)mod(n+1)-n))
in List.all(fn input=>unique_feature_hashes input=old input)
     (cases@generated) end
fun result(Exn.Res n)="value:"^Int.toString n
  | result(Exn.Exn Interrupt)="interrupt"
  | result(Exn.Exn(CodecFailure(Malformed s)))="malformed:"^s
  | result(Exn.Exn e)=General.exnMessage e
fun with_old flag action=let
  val saved= !test_hash_set_old
  val _=test_hash_set_old:=flag
  val answer=Exn.capture action()
  val _=test_hash_set_old:=saved
in Exn.release answer end
fun legacy flag mode=with_old flag(fn()=>let
  val events=ref([]:string list)
  val fields=["a","b","c"]
  val key=sequence "document" ["c","s",
    sequence "anonymous" ["goal"],sequence "features" fields]
  fun hash span=let val name=Codec.span_text span
    val _=events:=name:: !events
    val _=if name="b" andalso mode=2 then raise Interrupt else ()
    val _=if name="b" andalso mode=3 then raise Fail "hash failure" else ()
  in if name="b" then ~1 else 2 end
  fun goal _ _ _=events:="goal":: !events
  val expected=if mode=1 then [~1,3] else [~1,2]
  val answer=Exn.capture(fn()=>codec_guard 1000000(fn()=>
    Codec.document_with_hash hash goal true key "c" "s" NONE expected)())()
in(result answer,rev(!events))end)
fun callbacks()=List.all(fn mode=>legacy true mode=legacy false mode)
    [0,1,2,3] andalso
  #2(legacy false 0)=["a","b","c","goal"] andalso
  #2(legacy false 1)=["a","b","c"] andalso
  legacy false 2=("interrupt",["a","b"]) andalso
  #2(legacy false 3)=["a","b"]
fun fixture()=let
  val truth=DB.fetch "bool" "TRUTH"
  val premise=arithmeticTheory.ADD1
  val ctx=context{environment=Context.snapshot(),compatibility="hash sets",
    schema="hash set features",facts=[("p",premise)]}
  val collision=String.implode(map Char.chr
    (if hash_modulo=1002487 then [14,129,194]
     else [2,103,239,128,99,20,144]))
  val fs=["",collision,"ordinary"]
  val _=if hash_string ""=hash_string collision andalso
      hash_string "ordinary">1 then () else raise Fail "hash collision"
  val observation=case human ctx{subject=Anonymous,theorem=truth,
      features=fs,dependencies=SOME["p"],original_count=1,
      definition=false,provenance="hash set fixture"} of
      Verified value=>value | _=>raise Fail "hash set input"
  val state= #state(add{epoch=0,observation=observation}(empty ctx))
in(ctx,state)end
fun summary stored=let val state=snapshot_projection stored
in(encode_retained stored,usage state,premise_counts state,
  document_counts state,observation_entries state)end
fun public flag=with_old flag(fn()=>let
  val _=Array.modify(fn _=>0)test_hash_set_calls
  val(ctx,state)=fixture()
  val authority=SOME(hhAuthority.fixture "first")
  val wire1=test_encode_snapshot_v1 authority state
  val wire2=encode_snapshot authority state
  fun load wire=decode_snapshot{context=ctx,
    authority=SOME(hhAuthority.fixture "second")}wire
  val first=summary(load wire1)
  val second=summary(#1(test_checked_identity_mode true NONE
    (fn()=>load wire2)))
  val sites=List.tabulate(3,fn i=>Array.sub(test_hash_set_calls,i))
in((wire1,wire2,first,second),List.all(fn n=>n>0)sites)end)
fun public_cases()=let val(a,used)=public false
  val(b,old_used)=public true
in a=b andalso used andalso old_used end
fun replace text at value=String.substring(text,0,at)^value^
  String.extract(text,at+size value,NONE)
fun seal text=let val prefix=String.substring(text,0,size text-8)
in prefix^Codec.checksum prefix end
fun u32 wire at=foldl(fn(i,n)=>n*256+Char.ord(String.sub(wire,at+i)))
  0 [0,1,2,3]
fun malformed flag=with_old flag(fn()=>let
  val(ctx,state)=fixture()
  val wire=encode_snapshot(SOME(hhAuthority.fixture "first"))state
  val inner=String.substring(wire,24,u32 wire 20)
  val arena=Codec.V2Syntax.parse(Codec.V2Syntax.new_meter())
    {owner=inner,start=0,len=size inner}
  val {raw,features,...}=Vector.sub(#documents arena,0)
  val _=if Vector.sub(features,0)=0 then () else raise Fail "zero hash"
  val(start,count)=case raw of Codec.V2Syntax.WireRefs{start,count,...}=>
      (start,count) | _=>raise Fail "wire refs"
  val numeric=start+4*count+8
  val _=if String.sub(inner,numeric)= #"0" then () else
    raise Fail "numeric payload"
  val bad=seal(replace wire 24(seal(replace inner numeric "1")))
  val answer=Exn.capture(fn()=>ignore(decode_snapshot{context=ctx,
    authority=SOME(hhAuthority.fixture "second")}bad))()
in case answer of Exn.Exn(CodecFailure(Malformed reason))=>
     if String.isSubstring "feature hashes" reason then reason
     else raise Fail reason
   | _=>raise Fail "expected malformed feature hashes" end)
fun malformed_cases()=malformed true=malformed false
end
fun test_feature_hash_set_values()=FeatureHashSetFixture.values()
fun test_feature_hash_set_callbacks()=FeatureHashSetFixture.callbacks()
fun test_feature_hash_set_public()=FeatureHashSetFixture.public_cases()
fun test_feature_hash_set_malformed()=FeatureHashSetFixture.malformed_cases()
