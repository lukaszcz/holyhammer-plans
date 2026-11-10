structure NumericDefinitionFixture = struct
open Codec
fun result (Exn.Res ())="ok"
  | result (Exn.Exn Interrupt)="interrupt"
  | result (Exn.Exn(Fail text))="fail:"^text
  | result (Exn.Exn(CodecFailure(Resource text)))="resource:"^text
  | result (Exn.Exn(CodecFailure(Internal text)))="internal:"^text
  | result (Exn.Exn error)="other:"^General.exnMessage error
fun run numeric mode observer stop = codec_guard 1000000 (fn()=>let
  val old_bytes= !codec_compare_bytes
  val old_steps= !codec_compare_steps
  val old_cache= !codec_compare_cache
  val trace=ref([]:int list)
  val calls=ref 0
  fun step ()=(calls:= !calls+1;trace:=0:: !trace;
    if stop=SOME(!calls) then raise Interrupt else old_steps())
  val _=codec_compare_cache:=NONE
  val _=if observer then
    (codec_compare_steps:=step;
     codec_compare_bytes:=(fn n=>(trace:=n:: !trace;old_bytes n))) else ()
  val fuel as Work{index,expansion,...}=new_work 1000000
  val owner=ref()
  val scope=if mode=6 then ref() else owner
  val layout=if mode=7 then RetainCanonical(SOME owner)
    else PrecheckedLayout owner
  val graph=new_recipe_graph NONE (ref(dempty codec_string_compare))
    fuel ["foreign"] false false 32 (fn _=>()) layout
  fun define i fields direct=ignore(#verified graph
    (if numeric then direct else CheckedDefinition(owner,i,fields)))
  fun action ()=let
    val _=define 0 [Text "v",Text "'a"] (CheckedVar(scope,0,"'a"))
    val _=define 1 [Text "t",Text "min",Text "bool"]
      (CheckedOper(scope,1,"min","bool",Vector.fromList[]))
    val _=define 2
      [Text "t",Text "min",Text "fun",Index 1,Index 1]
      (CheckedOper(scope,2,"min","fun",Vector.fromList[1,1]))
    val _=define 3 [Text "F",Text "x",Index 1]
      (CheckedFree(scope,3,"x",1))
    val _=define 4 [Text "B",Index 0,Index 1]
      (CheckedBound(scope,4,0,1))
    val _=define 5 [Text "C",Text "fixture",Text "P",Index 2]
      (CheckedConst(scope,5,"fixture","P",2))
    val _=define 6 [Text "A",Index 5,Index 3]
      (CheckedApply(scope,6,5,3))
    val _=define 7 [Text "L",Index 1,Index 4]
      (CheckedAbs(scope,7,1,4))
    val _=define 8 [Text "A",Index 7,Index 3]
      (CheckedApply(scope,8,7,3))
    val _=define 9
      [Text "t",Text "min",Text "fun",Index 2,Index 1]
      (CheckedOper(scope,9,"min","fun",Vector.fromList[2,1]))
    val _=define 10 [Text "C",Text "fixture",Text "Q",Index 9]
      (CheckedConst(scope,10,"fixture","Q",9))
    val _=define 11 [Text "A",Index 10,Index 7]
      (CheckedApply(scope,11,10,7))
  in case mode of
      0=> #scope graph([],Index 11)
    | 1=>define 12 [Text "F",Text "z",Index 31]
        (CheckedFree(scope,12,"z",31))
    | 2=>define 12 [Text "A",Index 3,Index 3]
        (CheckedApply(scope,12,3,3))
    | 3=>define 12 [Text "A",Index 10,Index 3]
        (CheckedApply(scope,12,10,3))
    | 4=> #scope graph([],Index 4)
    | 5=>define 12 [Text "t",Text "min",Text "bool",Index 0]
        (CheckedOper(scope,12,"min","bool",Vector.fromList[0]))
    | 8=>define 12 [Text "F",Text "z",Index ~1]
        (CheckedFree(scope,12,"z",~1))
    | 9=>define 12 [Text "B",Index ~1,Index 31]
        (CheckedBound(scope,12,~1,31))
    | 10=>define 12 [Text "F",Text "z",Index 3]
        (CheckedFree(scope,12,"z",3))
    | 11=>define 12 [Text "A",Index 0,Index 3]
        (CheckedApply(scope,12,0,3))
    | _=>()
  end
  val direct_before= !test_numeric_direct
  val outcome=Exn.capture action ()
  val used=(!index,!expansion)
  val seen=rev(!trace)
  val directs= !test_numeric_direct-direct_before
  val _=codec_compare_bytes:=old_bytes
  val _=codec_compare_steps:=old_steps
  val _=codec_compare_cache:=old_cache
in (result outcome,used,seen,directs) end)()
fun semantics ()=let
  val (old,work,_,_)=run false 0 false NONE
  val (fast,actual,_,direct)=run true 0 false NONE
in old="ok" andalso fast=old andalso work=actual andalso direct=12 end
fun malformed ()=List.all(fn mode=>let
  val (old,work,_,_)=run false mode false NONE
  val (fast,actual,_,_)=run true mode false NONE
  val expected=case mode of 1=>"fail:forward"
    | 2=>"fail:application function" | 3=>"fail:application domain"
    | 4=>"fail:unbound or mistyped" | 5=>"fail:foreign arity"
    | 8=>"fail:integer" | 9=>"fail:integer"
    | 10=>"fail:type sort" | _=>"fail:term sort"
in old=expected andalso fast=old andalso actual=work end)
  [1,2,3,4,5,8,9,10,11]
  andalso (case run true 6 false NONE of
    ("internal:recipe certificate scope",_,_,0)=>true | _=>false)
  andalso (case run true 7 false NONE of
    ("internal:numeric recipe certificate layout",_,_,0)=>true | _=>false)
fun hooks ()=let
  val (old,work,trace,_)=run false 0 true NONE
  val (fast,actual,seen,direct)=run true 0 true NONE
  fun interrupted cut=let
    val (a,x,t,_)=run false 0 true (SOME cut)
    val (b,y,u,n)=run true 0 true (SOME cut)
  in a="interrupt" andalso a=b andalso x=y andalso t=u andalso n=0 end
in old="ok" andalso old=fast andalso work=actual andalso trace=seen
  andalso not(null trace) andalso direct=0
  andalso List.all interrupted [1,2,3,4]
  andalso semantics() end
fun depth numeric depth=codec_guard 1000000 (fn()=>let
  val owner=ref()
  val fuel=new_work 1000000
  val graph=new_recipe_graph NONE (ref(dempty codec_string_compare))
    fuel [] false false (depth+1) (fn _=>()) (PrecheckedLayout owner)
  fun action ()=let
    val _=ignore(#verified graph(if numeric then CheckedVar(owner,0,"'a")
      else CheckedDefinition(owner,0,[Text "v",Text "'a"])))
    fun loop i=if i>depth then () else
      (ignore(#verified graph(if numeric then
          CheckedOper(owner,i,"fixture","unary",Vector.fromList[i-1])
        else CheckedDefinition(owner,i,
          [Text "t",Text "fixture",Text "unary",Index(i-1)])));
       loop(i+1))
  in loop 1 end
in result(Exn.capture action()) end)()
fun generic canonical=codec_guard 1000000 (fn()=>let
  val owner=ref()
  val fuel as Work{index,expansion,...}=new_work 1000000
  val layout=if canonical then RetainCanonical(SOME owner)
    else PrecheckedLayout owner
  val graph=new_recipe_graph NONE (ref(dempty codec_string_compare))
    fuel [] false false 2 (fn _=>()) layout
  val first=Exn.capture(fn()=>ignore(#define graph(["v","'a"],0,0)))()
  val duplicate=Exn.capture(fn()=>ignore(#define graph(["v","'a"],0,1)))()
 in (result first,result duplicate,!index,!expansion) end)()
fun limits ()=generic false=generic true andalso
  (case generic false of ("ok","fail:duplicate recipe",_,_)=>true
    | _=>false) andalso
  depth false 4095="ok" andalso depth true 4095="ok"
  andalso depth false 4096="resource:type depth"
  andalso depth true 4096="resource:type depth"
end
fun test_numeric_definition_semantics()=NumericDefinitionFixture.semantics()
fun test_numeric_definition_malformed()=NumericDefinitionFixture.malformed()
fun test_numeric_definition_hooks()=NumericDefinitionFixture.hooks()
fun test_numeric_definition_limits()=NumericDefinitionFixture.limits()
fun test_numeric_definition_directs()= !Codec.test_numeric_direct
fun test_numeric_definition_flip action=let
  val old= !Codec.codec_compare_steps
  val direct_before= !Codec.test_numeric_direct
  val fired=ref false
  val calls=ref 0
  val _=Codec.test_numeric_fence_probe:=(fn()=>if !fired then () else
    (fired:=true;let val prior= !Codec.codec_compare_steps in
      Codec.codec_compare_steps:=(fn()=>(calls:= !calls+1;prior())) end))
  val result=Exn.capture action()
  val _=Codec.test_numeric_fence_probe:=(fn()=>())
  val _=Codec.codec_compare_steps:=old
in Exn.release result andalso !fired andalso !calls>0 andalso
  !Codec.test_numeric_direct=direct_before end
