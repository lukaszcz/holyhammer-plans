(* Fixture-only: the actual shared-meter helper supplies all index behavior. *)
structure ExactIndexScalingFixture = struct
structure V = Codec.V2Syntax
fun scratch (V.Meter {scratch,...}) = !scratch
fun used_work (V.Meter {work,...}) =
  let val Codec.Work {index,...} = !work in !index end
fun hints () = let
  fun check forced = let
    val meter=V.new_meter ()
    val values=Vector.fromList [0,256,512,768]
    val comparisons=ref 0
    fun hash value =
      (V.step meter (); if forced then 0w0 else Word.fromInt value)
    fun equal (a:int,b:int) =
      (V.step meter (); comparisons := !comparisons+1; a=b)
    val index=V.new_exact_index meter hash equal
      (fn i => (V.step meter (); Vector.sub(values,i)))
      (fn () => Vector.length values)
    val _ = List.app (#remember index) [0,1,2,3]
    val work_before=used_work meter
    val miss= #find index 1024=NONE
    val miss_compares= !comparisons
    val _ = comparisons := 0
    val hit= #find index 256=SOME 1
    val hit_compares= !comparisons
    val covered= #indexed index ()=4
    val _ = #close index ()
  in covered andalso miss andalso hit andalso
    used_work meter>work_before andalso
    (if forced then miss_compares=4 andalso hit_compares>0
     else miss_compares=0 andalso hit_compares=1) end
in check false andalso check true end
fun growth () = let
  val count=1025
  val values=Vector.tabulate(count+2,
    fn i => if i=count then 17 else if i=count+1 then 4096 else i)
  fun make meter = V.new_exact_index meter
    (fn value => (V.step meter (); Word.fromInt value))
    (fn (a:int,b:int) => (V.step meter (); a=b))
    (fn i => (V.step meter (); Vector.sub(values,i)))
    (fn () => Vector.length values)
  fun remember add stop = List.app add
    (List.tabulate(stop,fn i => i))
  fun prefix_resolves find stop = let
    fun loop i = i=stop orelse (find i=SOME i andalso loop (i+1))
  in loop 0 end
  fun grown () = let
    val meter=V.new_meter ()
    val index=make meter
    val _ = remember (#remember index) 512
    val initial= #capacity index ()=256 andalso #indexed index ()=512
    val _ = #remember (#remember index) 512
    val once= #capacity index ()=512 andalso #indexed index ()=513
    val _ = List.app (#remember index) (List.tabulate(512,fn i => i+513))
    val twice= #capacity index ()=1024 andalso #indexed index ()=count
    val ok=initial andalso once andalso twice andalso
      prefix_resolves (#find index) count andalso
      #find index 17=SOME 17 andalso
      #find index 4096=SOME (count+1) andalso #find index 5000=NONE
    val _ = #close index ()
  in ok andalso scratch meter=96 end
  fun bounded () = let
    val meter=V.new_meter ()
    val index=make meter
    val _ = remember (#remember index) 512
    val reserved=V.scratch_limit-scratch meter-48
    val _ = V.reserve meter reserved
    val _ = #remember (#remember index) 512
    val ok= #capacity index ()=256 andalso #indexed index ()=513 andalso
      scratch meter=V.scratch_limit andalso
      prefix_resolves (#find index) 513 andalso
      #find index 17=SOME 17 andalso #find index 4096=SOME (count+1)
    val _ = #close index ()
  in ok andalso scratch meter=reserved+96 end
  fun interrupted () = let
    val meter=V.new_meter ()
    val index=make meter
    val _ = remember (#remember index) 512
    val charged=scratch meter
    val work_before=used_work meter
    val V.Meter {peak,...}=meter
    val peak_before= !peak
    val _ = V.test_exact_index_step_remaining := 10
    val raised=((#remember index 512; false) handle Interrupt => true)
    val stable= #capacity index ()=256 andalso #indexed index ()=512 andalso
      scratch meter=charged andalso used_work meter>work_before andalso
      !peak>peak_before andalso !V.test_exact_index_step_remaining=0
    val _ = V.test_exact_index_step_remaining := 0
    val _ = #remember index 512
    val recovered= #capacity index ()=512 andalso #indexed index ()=513 andalso
      prefix_resolves (#find index) 513 andalso #find index 17=SOME 17
    val _ = #close index ()
  in raised andalso stable andalso recovered andalso scratch meter=96 end
in grown () andalso bounded () andalso interrupted () end
end
fun test_exact_index_hints () = ExactIndexScalingFixture.hints ()
fun test_exact_index_growth () = ExactIndexScalingFixture.growth ()
