(* Fixture-only: insert inside hhLearnDelta work_before its final end. *)
structure ExactIndexFixture = struct
structure V = Codec.V2Syntax
fun scratch (V.Meter {scratch,...}) = !scratch
fun used_work (V.Meter {work,...}) =
  let val Codec.Work {index,...} = !work in !index end
fun resolves find values = Vector.foldli
  (fn (i,value,ok) => ok andalso find value=SOME i) true values
fun ints meter (values : int vector) = V.new_exact_index meter
  (fn _ => (V.step meter (); 0w0))
  (fn (a,b) => (V.step meter (); a=b))
  (fn i => (V.step meter (); Vector.sub(values,i)))
  (fn () => Vector.length values)
fun vector_hash meter values =
  (Vector.app (fn _ => V.step meter ()) values; 0w0)
fun vector_equal meter (left : int vector,right : int vector) = let
  fun loop i = i=Vector.length left orelse
    (V.step meter (); Vector.sub(left,i)=Vector.sub(right,i) andalso
     loop (i+1))
in Vector.length left=Vector.length right andalso loop 0 end
fun vectors meter equal (values : int vector vector) =
  V.new_exact_index meter (vector_hash meter) equal
    (fn i => (V.step meter (); Vector.sub(values,i)))
    (fn () => Vector.length values)

fun collision () = let
  val meter=V.new_meter ()
  val values=Vector.fromList [11,22,33]
  val index=ints meter values
  val _ = List.app (#remember index) [0,1,2]
  val work_before=used_work meter
  val ok= #indexed index ()=3 andalso resolves (#find index) values andalso
    #find index 44=NONE andalso used_work meter>work_before
  val _ = #close index ()
  val after=scratch meter
  val _ = #close index ()
in ok andalso after=96 andalso scratch meter=after andalso
  #indexed index ()=0 end

fun zero () = let
  fun check room = let
    val meter=V.new_meter ()
    val reserved=V.scratch_limit-room
    val _ = V.reserve meter reserved
    val values=Vector.fromList [4,8,12]
    val index=ints meter values
    val _ = List.app (#remember index) [0,1,2]
    val work_before=used_work meter
    val ok= #indexed index ()=0 andalso resolves (#find index) values andalso
      #find index 99=NONE andalso used_work meter>work_before
    val _ = #close index ()
  in ok andalso scratch meter=reserved end
in check 0 andalso check 2080 end

fun suffix () = let
  val meter=V.new_meter ()
  val reserved=V.scratch_limit-2224
  val _ = V.reserve meter reserved
  val values=Vector.fromList (map Vector.fromList
    [[1,2],[3,4],[3,4],[5,6]])
  val index=vectors meter (vector_equal meter) values
  val _ = List.app (#remember index) [0,1,2,3]
  val work_before=used_work meter
  val ok= #indexed index ()=1 andalso scratch meter=V.scratch_limit andalso
    #find index (Vector.fromList [1,2])=SOME 0 andalso
    #find index (Vector.fromList [3,4])=SOME 1 andalso
    #find index (Vector.fromList [5,6])=SOME 3 andalso
    #find index (Vector.fromList [3,5])=NONE andalso
    used_work meter>work_before
  val _ = #close index ()
in ok andalso scratch meter=reserved+96 end

fun eviction () = let
  val meter=V.new_meter ()
  val values=Vector.fromList [10,20,30,40]
  val index=ints meter values
  val _ = List.app (#remember index) [0,1,2,3]
  val indexed= #indexed index ()=4
  val _ = V.reserve meter (V.scratch_limit-96)
  val work_before=used_work meter
  val ok=indexed andalso #indexed index ()=0 andalso
    scratch meter=V.scratch_limit andalso resolves (#find index) values andalso
    #find index 50=NONE andalso used_work meter>work_before
  val rejected=((V.reserve meter 1; false)
    handle CodecFailure (Resource "v2 scratch") => true)
  val _ = #close index ()
in ok andalso rejected andalso scratch meter=V.scratch_limit end

fun interrupt () = let
  fun check limited = let
    val meter=V.new_meter ()
    val _ = if limited then V.reserve meter (V.scratch_limit-2224) else ()
    val values=Vector.fromList (map Vector.fromList [[1,1],[2,2],[3,3]])
    val remaining=ref 0
    fun equal pair =
      (if !remaining=1 then (remaining := 0; raise Interrupt)
       else if !remaining>1 then remaining := !remaining-1 else ();
       vector_equal meter pair)
    val index=vectors meter equal values
    val _ = List.app (#remember index) [0,1,2]
    val prefix= #indexed index ()
    val charged=scratch meter
    val work_before=used_work meter
    val _ = remaining := 2
    val interrupted=((#find index (Vector.fromList [2,2]); false)
      handle Interrupt => true)
    val stable= #indexed index ()=prefix andalso scratch meter=charged
    val charged_work=used_work meter>work_before
    val recovered=resolves (#find index) values andalso
      #find index (Vector.fromList [4,4])=NONE
    val _ = #close index ()
  in interrupted andalso stable andalso charged_work andalso recovered end
in check false andalso check true end
end
fun test_exact_index_collision () = ExactIndexFixture.collision ()
fun test_exact_index_zero () = ExactIndexFixture.zero ()
fun test_exact_index_suffix () = ExactIndexFixture.suffix ()
fun test_exact_index_eviction () = ExactIndexFixture.eviction ()
fun test_exact_index_interrupt () = ExactIndexFixture.interrupt ()
