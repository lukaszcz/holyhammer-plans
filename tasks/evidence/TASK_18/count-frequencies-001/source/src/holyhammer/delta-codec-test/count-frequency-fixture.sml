structure CountFrequencyFixture = struct
open Codec
fun entries n=List.tabulate(n,fn i=>(2*i,1+i mod 5))
val original=entries 64
fun flat()=freeze_count_frequencies original
fun ordinary()=CountTree(Redblackmap.fromOrderedList Int.compare original)
fun values frequencies=list_count_frequencies frequencies
fun patch_size (CountFlat{patch,...})=Redblackmap.numItems patch
  | patch_size _=raise Fail "expected flat count row"
fun shapes()=List.all(fn n=>let
  val input=entries n
  val frozen=freeze_count_frequencies input
  val shape=case frozen of CountTree _=>n<32
    | CountFlat{keys,values,patch}=>n>=32 andalso
        Vector.length keys=n andalso Vector.length values=n andalso
        Redblackmap.numItems patch=0
in shape andalso list_count_frequencies frozen=input end)
  [0,1,2,31,32,33,64,512]
fun updates()=let
  val initial=flat()
  val changes=[(1,[0,1,3,64,127]),(~1,[0,1]),(~7,[2,128]),
    (1,[128,130]),(~1,[130]),(2,[7,7]),(~2,[7,7])]
  fun step((amount,features),(actual,oracle,good))=let
    val next=adjust_count_frequencies amount features actual
    val expected=adjust_count_frequencies amount features oracle
  in (next,expected,good andalso values next=values expected andalso
       values initial=original) end
  val long=List.tabulate(256,fn i=>
    (if i mod 3=0 then ~1 else 1,[2*(i mod 64),201+i mod 97]))
  val (actual,oracle,good)=foldl step (initial,ordinary(),true) (changes@long)
  val deleted=adjust_count_frequencies ~1 [0] initial
  val reinserted=adjust_count_frequencies 1 [0] deleted
  val extended=adjust_count_frequencies 1 [999] initial
  val erased=adjust_count_frequencies ~1 [999] extended
in good andalso values actual=values oracle andalso
  List.exists(fn(_,n)=>n<0)(values actual) andalso
  not(List.exists(fn(k,_)=>k=0)(values deleted)) andalso
  values reinserted=original andalso patch_size reinserted=0 andalso
  values erased=original andalso patch_size erased=0 end
fun folds()=let
  val changed=adjust_count_frequencies ~7 [2,128]
    (adjust_count_frequencies 1 [1,3,200] (flat()))
  val expected=values changed
  val seen=ref([]:(int*int)list)
  val nested=ref true
  val first=ref true
  val _=fold_count_frequencies(fn(k,n,())=>
    (if !first then (first:=false;nested:=values changed=expected) else ();
     seen:=(k,n):: !seen)) () changed
  val calls=ref 0
  val interrupted=((fold_count_frequencies(fn(_,_,())=>
    (calls:= !calls+1;if !calls=7 then raise Interrupt else ())) () changed;
      false) handle Interrupt=>true | _=>false)
in !nested andalso rev(!seen)=expected andalso interrupted andalso
  values changed=expected end
fun outcome (Exn.Res value)=SOME(values value)
  | outcome (Exn.Exn Interrupt)=NONE
  | outcome (Exn.Exn error)=Exn.reraise error
fun trial frequency stop budget=let
  val prior= !codec_restore_step
  val trace=ref([]:int list)
  val used=ref 0
  val calls=ref 0
  val _=codec_restore_step:=(fn n=>
    (trace:=n:: !trace;calls:= !calls+1;
     if stop=SOME(!calls) then raise Interrupt else ();
     if n>budget- !used then raise CodecFailure(Resource "fixture fuel")
       else used:= !used+n;prior n))
  val result=Exn.capture(fn()=>adjust_count_frequencies 1
    [3,0,7,200,4] frequency)()
  val _=codec_restore_step:=prior
in (result,rev(!trace)) end
fun interrupts()=List.all(fn cut=>let
  val initial=flat()
  val (actual,trace)=trial initial (SOME cut) 250
  val (expected,oldtrace)=trial (ordinary()) (SOME cut) 250
  val (retry,_)=trial initial NONE 250
  val (oldretry,_)=trial (ordinary()) NONE 250
in outcome actual=NONE andalso outcome expected=NONE andalso
  trace=oldtrace andalso values initial=original andalso
  outcome retry=outcome oldretry end) [1,2,3,4,5]
fun quota()=let
  fun limited(Exn.Exn(CodecFailure(Resource "fixture fuel")))=true
    | limited _=false
  val (exact,trace)=trial (flat()) NONE 250
  val (oldexact,oldtrace)=trial (ordinary()) NONE 250
  val (short,shorttrace)=trial (flat()) NONE 249
  val (oldshort,oldshorttrace)=trial (ordinary()) NONE 249
in outcome exact=outcome oldexact andalso trace=oldtrace andalso
  trace=[50,50,50,50,50] andalso limited short andalso limited oldshort
  andalso shorttrace=oldshorttrace end
val saved=ref(NONE:count_frequencies option)
fun save()=let
  val value=adjust_count_frequencies ~1 [0]
    (adjust_count_frequencies 1 [1,200] (flat()))
  val _=saved:=SOME value
in patch_size value=3 andalso values value=
  values(adjust_count_frequencies ~1 [0]
    (adjust_count_frequencies 1 [1,200] (ordinary()))) end
fun resumed()=case !saved of NONE=>false | SOME value=>let
  val old=values value
  val updated=adjust_count_frequencies 1 [0,202] value
in values value=old andalso patch_size updated=3 andalso
  values updated=values(adjust_count_frequencies 1 [0,202]
    (adjust_count_frequencies ~1 [0]
      (adjust_count_frequencies 1 [1,200] (ordinary())))) end
end
fun test_count_frequency_shapes()=CountFrequencyFixture.shapes()
fun test_count_frequency_updates()=CountFrequencyFixture.updates()
fun test_count_frequency_folds()=CountFrequencyFixture.folds()
fun test_count_frequency_interrupts()=CountFrequencyFixture.interrupts()
fun test_count_frequency_quota()=CountFrequencyFixture.quota()
fun test_count_frequency_save()=CountFrequencyFixture.save()
fun test_count_frequency_resumed()=CountFrequencyFixture.resumed()
fun test_count_frequency_state_shapes(State{counts,...})=
  Redblackmap.foldl(fn(_, {frequencies,...}:counts,(trees,flats))=>
    case frequencies of CountTree _=>(trees+1,flats)
      | CountFlat _=>(trees,flats+1)) (0,0) counts
