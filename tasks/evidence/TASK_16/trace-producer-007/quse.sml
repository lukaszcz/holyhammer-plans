structure QUse :> QUse =
struct

(* Experiment only: disabled in saved heap; activated by the cold entry. *)
val trace_clock : (unit -> int) option ref = ref NONE
val trace_enabled = ref false
val trace_owner : Thread.Thread.thread option ref = ref NONE
val trace_wrong_thread = ref false
val trace_finished = ref false
val trace_lock = Thread.Mutex.mutex ()
val trace_inflight = ref 0
fun trace_locked f = let
  val _ = Thread.Mutex.lock trace_lock
  val result = (f () handle e => (Thread.Mutex.unlock trace_lock; raise e))
  val _ = Thread.Mutex.unlock trace_lock
in result end
fun trace_check_owner () =
  if !trace_enabled then let
    val wrong = case !trace_owner of
        NONE => true
      | SOME owner => not (Thread.Thread.equal (Thread.Thread.self (), owner))
    val _ = if wrong then trace_wrong_thread := true else ()
  in if !trace_wrong_thread then
       raise Fail "trace callback from non-owner thread" else () end
  else ()
fun trace_guard () = trace_locked trace_check_owner
fun trace_enter () = trace_locked (fn () =>
  (trace_check_owner (); trace_inflight := !trace_inflight + 1;
   !trace_enabled))
fun trace_leave () = trace_locked (fn () =>
  trace_inflight := !trace_inflight - 1)
val trace_depth = ref 0
val trace_next = ref 0
val trace_total = ref (0 : IntInf.int)
val trace_last_end = ref 0
val trace_root_start = ref 0
val trace_events : string list ref = ref []
val trace_heap_active = ref false
val trace_heap : (IntInf.int * int * string list * string list *
                  (string * int) list) option ref = ref NONE
val trace_heap_init : string list ref = ref []
val trace_counts : (string * int) list ref = ref []
fun trace_now () = case !trace_clock of NONE => raise Fail "trace clock absent"
  | SOME f => let val n = f () in
      if n <= 0 then raise Fail "trace clock failed" else n end
fun trace_enable path = let
  val lib = Foreign.loadLibrary path
  val f = Foreign.buildCall0
    (Foreign.getSymbol lib "hh25_monotonic_ns", (), Foreign.cLong)
  val stamp = trace_locked (fn () => let
    val _ = if !trace_enabled orelse !trace_finished orelse !trace_depth <> 0 orelse
                   !trace_inflight <> 0 then
              raise Fail "trace activation not quiescent" else ()
    val _ = trace_clock := SOME f
    val stamp = trace_now ()
    val _ = trace_total := 0
    val _ = trace_last_end := 0
    val _ = trace_counts := []
    val _ = trace_events := []
    val _ = trace_next := 0
    val _ = trace_wrong_thread := false
    val _ = trace_owner := SOME (Thread.Thread.self ())
    val _ = trace_enabled := true
  in stamp end)
in print ("TRACE_ENABLED\t" ^ Int.toString stamp ^ "\n");
   TextIO.flushOut TextIO.stdOut
end
fun trace_count kind = let
  fun inc [] = [(kind, 1)]
    | inc ((k,n)::xs) = if k=kind then (k,n+1)::xs else (k,n)::inc xs
in trace_counts := inc (!trace_counts) end
fun trace_record start = let
  val stop = trace_now ()
  val _ = if stop < start orelse start < !trace_last_end then
            raise Fail "trace clock regressed or windows overlap" else ()
  val _ = trace_last_end := stop
  val _ = trace_total := !trace_total + IntInf.fromInt (stop-start)
in trace_next := !trace_next + 1 end
fun trace_pause () =
  trace_locked (fn () => (trace_check_owner (); if !trace_enabled andalso !trace_depth = 1 then
    (trace_record (!trace_root_start); trace_depth := 0; true)
  else false))
fun trace_resume paused =
  trace_locked (fn () => (trace_check_owner (); if paused then
    if !trace_enabled andalso !trace_depth = 0 then
      (trace_root_start := trace_now (); trace_depth := 1)
    else raise Fail "trace resume imbalance"
  else ()))
fun trace_window kind f = let
  val active = trace_enter ()
  fun work () = if not active then f () else let
    val _ = trace_count kind
    val outer = !trace_depth = 0
    val _ = if outer then trace_root_start := trace_now () else ()
    val _ = trace_depth := !trace_depth + 1
    fun finish () = let
      val _ = trace_depth := !trace_depth - 1
      val _ = if outer then trace_record (!trace_root_start) else ()
    in () end
    val result = (f () handle e => (finish (); raise e))
    val _ = finish ()
  in result end
  val result = (work () handle e => (trace_leave (); raise e))
  val _ = trace_leave ()
in result end
fun trace_event kind id f = trace_window kind (fn () =>
  if not (!trace_enabled) then f () else let
    val _ = if size id = 0 orelse size id > 256 orelse
                   length (!trace_events) >= 4096 orelse
                   List.exists (fn x => x = id) (!trace_events) then
              raise Fail "invalid, duplicate or excessive trace event" else ()
    val _ = trace_events := id :: !trace_events
  in f () end)
fun trace_stop () = trace_locked (fn () => let
  val _ = trace_check_owner ()
  val _ = if not (!trace_enabled) orelse !trace_depth <> 0 orelse
                 !trace_inflight <> 0 then
            raise Fail "unbalanced or in-flight trace" else ()
  val stamp = trace_now ()
  val _ = trace_enabled := false
  val _ = trace_owner := NONE
  val _ = trace_finished := true
in stamp end)
fun trace_heap_begin path =
  (if Option.isSome (!trace_heap) then raise Fail "duplicate heap trace" else ();
   trace_enable path; trace_heap_active := true)
fun trace_heap_finish () = let
  val _ = if !trace_heap_active then () else raise Fail "heap trace inactive"
  val _ = ignore (trace_stop ())
  val events = rev (!trace_events)
  val expected = List.concat (map (fn name =>
    map (fn kind => name ^ ":" ^ kind)
        ["check","load","read","hash","event","append"])
    ["bool","coreboolSupport"])
  val _ = if events = expected andalso !trace_total > 0 andalso
                 !trace_next > 0 then ()
          else raise Fail "invalid initial heap trace inventory"
  val initializers = rev (!trace_heap_init)
  val _ = if length initializers = 2 andalso
             List.exists (fn x => x = "Context.sml") initializers andalso
             List.exists (fn x => x = "TheoryReader.sml") initializers then ()
          else raise Fail "missing heap source initialization"
  val _ = trace_heap := SOME (!trace_total,!trace_next,events,initializers,
                             !trace_counts)
  val _ = trace_heap_active := false
  val _ = trace_locked (fn () =>
    (trace_clock := NONE; trace_finished := false;
     trace_counts := []; trace_events := []))
in () end
fun trace_heap_report () = case !trace_heap of
    NONE => ()
  | SOME (total,windows,events,initializers,counts) =>
    (print ("TRACE_HEAP_UNION\t" ^ IntInf.toString total ^ "\t" ^
            Int.toString windows ^ "\n");
     app (fn id => print ("TRACE_HEAP_EVENT\t" ^ id ^ "\n")) events;
     app (fn id => print ("TRACE_HEAP_INIT\t" ^ id ^ "\n")) initializers;
     app (fn (kind,n) => print ("TRACE_HEAP_COUNT\t" ^ kind ^ "\t" ^
                                Int.toString n ^ "\n")) counts)

fun trace_report () = let
  val _ = trace_locked (fn () =>
    if !trace_enabled orelse !trace_wrong_thread then
      raise Fail "invalid trace report" else ())
  fun count (kind,n) = print ("TRACE_COUNT\t" ^ kind ^ "\t" ^ Int.toString n ^ "\n")
  val _ = print ("TRACE_UNION\t" ^ IntInf.toString (!trace_total) ^
                 "\t" ^ Int.toString (!trace_next) ^ "\n")
  val _ = app count (!trace_counts)
  val _ = app (fn id => print ("TRACE_EVENT\t" ^ id ^ "\n"))
              (rev (!trace_events))
  val _ = trace_heap_report ()
in TextIO.flushOut TextIO.stdOut end

val {print = emit, hadError} = HOLSourceParser.trackingPrint print
val failOnError = ref false
val observedNamespace : PolyML.NameSpace.nameSpace option ref = ref NONE
val observedBoundary : (string -> unit) ref = ref (fn _ => ())
val observedRead : (char -> unit) ref = ref (fn _ => ())
val observedViolation : (unit -> unit) ref = ref (fn () => ())

fun use_reader fname {read = infn, fileline, eof} =
  let
    open PolyML
    fun line () = trace_window "quse" (fn () => #line (fileline ()) + 1)
    val (ns,boundary,watch,violation) = trace_window "quse" (fn () =>
      (!observedNamespace,!observedBoundary,!observedRead,!observedViolation))
    fun read () = trace_window "quse" (fn () =>
      case infn () of NONE => NONE | SOME c => (watch c; SOME c))
    val params = trace_window "quse" (fn () =>
      [Compiler.CPFileName fname, Compiler.CPLineNo line] @
      (case ns of NONE => [] | SOME x => [Compiler.CPNameSpace x]))
    fun work () = while not (trace_window "quse" eof) do (
      (case ns of NONE => compiler (read, params) ()
       | SOME _ => trace_window "quse" (fn () => compiler (read, params) ()));
      trace_window "quse" (fn () =>
        if hadError () then violation () else ());
      if !failOnError andalso hadError () then
        OS.Process.exit OS.Process.failure
      else ()
    )
    val _ = trace_window "quse" (fn () => boundary ("QUse.begin:" ^ fname))
    val _ = work () handle e =>
      (trace_window "quse" violation; raise e)
    val _ = trace_window "quse" (fn () => boundary ("QUse.end:" ^ fname))
  in () end

fun prim_use {quietOpen} fname = let
  fun work () = use_reader fname (trace_window "quse" (fn () =>
    HOLSource.fileToReader {quietOpen = quietOpen, print = emit} fname))
  val base = OS.Path.file fname
in if !trace_heap_active andalso
      (base = "Context.sml" orelse base = "TheoryReader.sml") then
     trace_window "heap-init" (fn () =>
       (trace_heap_init := base :: !trace_heap_init; work ()))
   else work ()
end

val use = prim_use {quietOpen = false}


fun useScript fname =
    let
      val istream = trace_window "quse" (fn () => TextIO.openIn fname)
      val reader =
        trace_window "quse" (fn () =>
          HOLSource.streamToReader {quietOpen = false, print = emit} fname istream)
      val _ = use_reader fname reader
              handle e => (trace_window "quse" (fn () => TextIO.closeIn istream);
                           PolyML.Exception.reraise e)
    in
      trace_window "quse" (fn () => TextIO.closeIn istream)
    end

end
