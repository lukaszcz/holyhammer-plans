(* Two independent legal limits: aggregate feature/premise incidences and
   semantic payload bytes. The authority is explicitly a test fixture. *)
structure boundarySelftest = struct
open HolKernel boolLib testutils
structure D = hhLearnDelta
structure IO = hhDeltaIO
fun env n = case OS.Process.getEnv n of SOME s => s
  | NONE => raise Fail ("missing " ^ n)
fun check label passed = (tprint label; if passed then OK () else die label)
fun timed f = let val t = Timer.startRealTimer () val x = f ()
  in (x,Timer.checkRealTimer t) end
fun time label t = print ("TIME\t" ^ label ^ "\t" ^ Time.toString t ^ "\n")
val mode = env "HH17_BOUNDARY"
val names = List.tabulate (16,fn i => "fixtureTheory.alias_" ^ Int.toString i)
val facts = map (fn n => (n,TRUTH)) names
fun context key = D.context {environment=Context.snapshot (),
  compatibility=key,schema="boundary-v1",facts=facts}
val old = context "boundary-session"
val current = context "boundary-session"
val authority = SOME (hhAuthority.fixture "first")
fun observe features dependencies provenance = case D.human old
  {subject=D.Anonymous,theorem=TRUTH,features=features,
   dependencies=SOME dependencies,original_count=length dependencies,
   definition=false,provenance=provenance} of
     D.Verified o1 => o1 | _ => raise Fail "boundary observation rejected"
fun insert state observation = D.add {epoch=D.epoch state,
  observation=observation} state
fun accept (transition : D.transition) = case #outcome transition of
    D.Accepted => #state transition | D.Duplicate => #state transition
  | _ => raise Fail "boundary update rejected"
fun repeated n c = CharVector.tabulate (n,fn _ => c)
fun frame_size n = size (Int.toString n) + 1 + n
(* The encoded provenance is sequence "human" [user text], and add charges
   a frame around that exact stored string for a duplicate proof. *)
fun provenance_cost n = frame_size (frame_size 5 + frame_size n)
fun closest target = let
  fun search lo hi = if lo=hi then lo else let
    val mid = lo + (hi-lo+1) div 2
  in if provenance_cost mid <= target then search mid hi
     else search lo (mid-1) end
in search 0 target end
val (state,build_time) = timed (fn () =>
  if mode="incidence" then let
    val common = List.tabulate (255,fn i => "common-" ^ Int.toString i)
    fun features i = ("document-" ^ Int.toString i) :: common
    fun loop i state = if i=4096 then state else
      loop (i+1) (accept (insert state (observe (features i) names "source")))
    val result = loop 0 (D.empty old)
    val usage = D.usage result
    val _ = check "incidence limit accepted exactly"
      (#incidences usage = #total_incidences D.limits andalso
       #observations usage=4096)
    val extra = insert result (observe ["over-limit"] [hd names] "extra")
    val _ = check "additional incidence rejected without mutation"
      ((case #outcome extra of D.Rejected (D.Limit _) => true | _ => false)
       andalso D.usage (#state extra)=usage)
  in result end
  else if mode="payload" then let
    val base = accept (insert (D.empty old) (observe ["payload"] [] "seed"))
    val available = #payload_bytes D.limits - #payload_bytes (D.usage base)
    fun choose small = if small>64 then raise Fail "cannot fill payload"
      else let val target = available - provenance_cost small
               val large = closest target
           in if provenance_cost large=target then (small,large)
              else choose (small+1) end
    val (small,large) = choose 0
    val result = accept (insert (accept (insert base
      (observe ["payload"] [] (repeated large #"x"))) )
      (observe ["payload"] [] (repeated small #"y")))
    val usage = D.usage result
    val _ = check "semantic payload limit accepted exactly"
      (#payload_bytes usage = #payload_bytes D.limits)
    val extra = insert result (observe ["payload"] [] "over-limit")
    val _ = check "additional payload rejected without mutation"
      ((case #outcome extra of D.Rejected (D.Limit _) => true | _ => false)
       andalso D.usage (#state extra)=usage)
  in result end
  else raise Fail "unknown boundary fixture")
val _ = time "build" build_time
val usage = D.usage state
val (wire,encode_time) = timed (fn () => D.encode_snapshot authority state)
val path = env "HH17_BOUNDARY_FILE"
fun decode bytes = D.decode_snapshot {context=current,authority=authority} bytes
fun codec_error error = case error of
    D.Malformed s => "malformed: " ^ s | D.Unsupported s => "unsupported: " ^ s
  | D.Resource s => "resource: " ^ s | D.Io s => "io: " ^ s
  | D.Unauthorized s => "unauthorized: " ^ s | D.Internal s => "internal: " ^ s
fun validate bytes = ((ignore (decode bytes); NONE)
  handle Interrupt => raise Interrupt
       | D.CodecFailure why => let val detail = codec_error why
           val _ = print ("VALIDATION_ERROR\t" ^ detail ^ "\n")
         in SOME (IO.Format detail) end)
val (saved,save_time) = timed
  (fn () => IO.save {path=path,bytes=wire,validate=validate})
val _ = (case saved of IO.Saved _ => ()
  | IO.NotPublished {stage,...} => print ("SAVE_NOT_PUBLISHED\t" ^ stage ^ "\n")
  | IO.PublishedUncertain {stage,...} =>
      print ("SAVE_UNCERTAIN\t" ^ stage ^ "\n"))
val _ = check "boundary snapshot has durable save receipt"
  (case saved of IO.Saved {bytes} => bytes=size wire | _ => false)
val (stored,load_time) = timed (fn () => let
  val bytes = case IO.load {path=path,max_bytes=IO.wire_limit} of
      IO.Loaded bytes => bytes | _ => raise Fail "cannot read boundary snapshot"
in decode bytes end)
val restored = D.snapshot_projection stored
val _ = check "boundary snapshot restores exact active semantic counts"
  (D.usage restored=usage andalso D.document_counts restored=
     D.document_counts state andalso D.premise_counts restored=
       D.premise_counts state andalso D.snapshot_inactive_count stored=0)
val (cleared,reset_time) = timed (fn () => D.stored_reset stored)
val _ = check "boundary reset clears retained records"
  (#observations (D.snapshot_retained_usage cleared)=0)
val _ = print ("BOUNDARY\t" ^ mode ^ "\t" ^
  Int.toString (#payload_bytes usage) ^ "\t" ^
  Int.toString (#incidences usage) ^ "\t" ^ Int.toString (size wire) ^ "\n")
val _ = time "encode" encode_time
val _ = time "save_including_validation" save_time
val _ = time "read_and_decode" load_time
val _ = time "reset" reset_time
end
