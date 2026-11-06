(* Restricted fixture only. Sidecar and replay inputs are trusted, not an
   authentication format. All global namespace writes must be observed. *)
structure GlobalPublicFixture =
struct
  structure D = hhLearnDelta
  val request = ref 0
  val name = "task16_global_observation"
  val state_path = "/tmp/public-restart.snapshot"
  val receipt_path = "/tmp/public-restart.receipt"
  fun frame s = Int.toString (size s) ^ ":" ^ s
  fun field s i = let
    fun colon j = if j >= size s then raise Fail "missing frame"
                  else if String.sub (s,j) = #":" then j else colon (j+1)
    val j = colon i
    val n = valOf (Int.fromString (String.substring (s,i,j-i)))
    val start = j+1
    val _ = if n < 0 orelse n > size s-start then raise Fail "bad frame" else ()
  in (String.substring (s,start,n),start+n) end
  fun read path = let val f = TextIO.openIn path
                      val s = TextIO.inputAll f
                      val _ = TextIO.closeIn f
                  in s end
  fun write path s = let val f = TextIO.openOut path
                         val _ = TextIO.output (f,s)
                     in TextIO.closeOut f end
  fun compat state = let
    val docs = D.document_entries state
    val _ = if length docs = 1 then () else raise Fail "expected one document"
    val text = #identity (hd docs)
    val (tag,i) = field text 0
    val _ = if tag = "document" then () else raise Fail "document frame"
    val (value,_) = field text i
  in value end
  fun token () = case GlobalObserver.capture name of
      NONE => raise Fail "global witness unavailable"
    | SOME t => t
  fun id t = valOf (GlobalObserver.lineage t)
  fun save () = let
    val t = token ()
    val state = holyHammer.hh_learning_state ()
    val usage = D.usage state
    val _ = if #active usage = 1 then () else raise Fail "no active observation"
    val _ = D.prototype_save state_path state
    val _ = if GlobalObserver.observed_fresh t then ()
            else raise Fail "witness changed during save"
    val _ = write receipt_path (frame (id t) ^ frame (compat state))
  in print "PUBLIC_SAVE_ACTIVE=1\n" end
  fun load () = let
    val t = token ()
    val sidecar = read receipt_path
    val (saved,i) = field sidecar 0
    val (old,j) = field sidecar i
    val _ = if j = size sidecar andalso saved = id t then ()
            else raise Fail "witness mismatch"
    val ctx = hhNBData.context (holyHammer.nb_library ())
    val state = D.prototype_load_rebind old ctx state_path
    val _ = if GlobalObserver.observed_fresh t then ()
            else raise Fail "witness changed during load"
    val usage = D.usage state
    val _ = if #active usage = 1 then () else raise Fail "restore inactive"
    val _ = holyHammer.nb_set_delta state
    val published = D.usage (holyHammer.hh_learning_state ())
    val _ = if #active published = 1 then () else raise Fail "install inactive"
  in print "PUBLIC_RESTORE_ACTIVE=1\n" end
  fun after error = (GlobalObserver.end_command error;
    case !request of
      1 => (request := 0; save ())
    | 2 => (request := 0; load ())
    | 3 => (request := 0;
        let val rejected = (load (); false)
              handle Fail "witness mismatch" => true
            val _ = if rejected then ()
                    else raise Fail "rebound load was not rejected"
        in print "REBOUND_REJECTED\n" end)
    | _ => ())
end
