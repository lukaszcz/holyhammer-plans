structure QUse :> QUse =
struct

val {print = emit, hadError} = HOLSourceParser.trackingPrint print
val failOnError = ref false
type observer =
  {namespace : PolyML.NameSpace.nameSpace, command_open : unit -> bool,
   begin_command : unit -> unit, end_command : exn option -> unit,
   boundary : string -> unit, read_chunk : string -> unit,
   violation : unit -> unit}
val observer : observer option ref = ref NONE

datatype 'a result = Result of 'a | Raised of exn
fun uninterruptible action =
  let
    val original = PolyThread.Thread.getAttributes ()
    fun interrupt (PolyThread.Thread.InterruptState _) = true
      | interrupt _ = false
    val deferred = PolyThread.Thread.InterruptState
      PolyThread.Thread.InterruptDefer ::
      List.filter (not o interrupt) original
    (* AsyncOnce prevents a second delivery while the exception handler
       restores the deferred state.  It preserves normal interruptibility. *)
    fun safe (PolyThread.Thread.InterruptState
        PolyThread.Thread.InterruptAsynch) =
          PolyThread.Thread.InterruptState PolyThread.Thread.InterruptAsynchOnce
      | safe attr = attr
    val restored = map safe original
    fun release (Result value) = value
      | release (Raised exn) = PolyML.Exception.reraise exn
    fun restore f =
      let val result =
            ((PolyThread.Thread.setAttributes restored;
              let val value = f ()
                  val _ = PolyThread.Thread.setAttributes deferred
              in Result value end)
             handle exn =>
               (PolyThread.Thread.setAttributes deferred; Raised exn))
      in release result end
    val result = ((PolyThread.Thread.setAttributes deferred;
                   Result (action restore)) handle exn => Raised exn)
    val _ = PolyThread.Thread.setAttributes original
  in release result end

(* Benchmark-only QUse declarations, inserted after uninterruptible.
   The Foreign clock and thread fields require retained native-probe coverage. *)
val benchmark_clock = ref (NONE : Time.time option)
val benchmark_main = ref (NONE : PolyThread.Thread.thread option)
val benchmark_last = ref Time.zeroTime
val benchmark_excluded = ref Time.zeroTime
val benchmark_ordinary_time = ref Time.zeroTime
val benchmark_depth = ref 0
val benchmark_mask = ref 0
val benchmark_begins = ref 0
val benchmark_ends = ref 0
val benchmark_charge_begins = ref 0
val benchmark_charge_ends = ref 0
val benchmark_valid = ref true
val benchmark_pools = ref ([] : (unit -> bool) list)
val benchmark_pool_names = ref ([] : string list)
fun benchmark_registered_pools () = rev (!benchmark_pool_names)
fun benchmark_register_pool name check =
  if List.exists (fn n => n=name) (!benchmark_pool_names) then
    raise Fail "duplicate benchmark pool guard"
  else (benchmark_pool_names := name :: !benchmark_pool_names;
        benchmark_pools := check :: !benchmark_pools)
fun benchmark_threads () = #threadsTotal (PolyML.Statistics.getLocalStats ())
fun benchmark_runtime_idle (total,signals) = total=2 andalso signals=1
fun benchmark_is_main () = case !benchmark_main of
    NONE => false
  | SOME thread => PolyThread.Thread.equal (thread, PolyThread.Thread.self ())
fun benchmark_quiet () =
  let val stats = PolyML.Statistics.getLocalStats ()
  in benchmark_runtime_idle (#threadsTotal stats,#threadsWaitSignal stats)
     andalso PolyThread.Thread.benchmark_no_children () andalso
     List.all (fn check => check ()) (!benchmark_pools) end
fun benchmark_guard () = benchmark_is_main () andalso benchmark_quiet ()
fun benchmark_can_export () = benchmark_quiet () andalso
  not (Option.isSome (!benchmark_clock)) andalso
  !benchmark_depth=0 andalso !benchmark_mask=0 andalso !benchmark_valid
fun benchmark_begin () = uninterruptible (fn _ =>
  case !benchmark_clock of SOME _ => raise Fail "clock already started"
  | NONE =>
    (benchmark_main := SOME (PolyThread.Thread.self ());
     if benchmark_guard () then () else raise Fail "nonquiescent entry";
     benchmark_clock := SOME (hhPostColdMonotonic.now ())))
fun benchmark_tick_impl () =
  let val now = case !benchmark_clock of
          NONE => raise Fail "missing benchmark clock"
        | SOME clock => Time.- (hhPostColdMonotonic.now (),clock)
      val _ = if benchmark_is_main () andalso
                     not (Time.< (now,!benchmark_last)) then ()
              else (benchmark_valid := false;
                    raise Fail "concurrent/nonmonotonic benchmark clock")
      val delta = Time.- (now,!benchmark_last)
      val _ = if !benchmark_depth > 0 then
        benchmark_ordinary_time := Time.+ (!benchmark_ordinary_time,delta)
        else ()
      val _ = if !benchmark_depth > 0 andalso !benchmark_mask = 0 then
        benchmark_excluded := Time.+ (!benchmark_excluded,delta) else ()
  in benchmark_last := now end
fun benchmark_tick () = benchmark_tick_impl () handle exn =>
  (benchmark_valid := false; PolyML.Exception.reraise exn)
fun benchmark_scope_with_tick finish_tick ordinary f =
  uninterruptible (fn restore =>
  if not (Option.isSome (!benchmark_clock)) then restore f
  else let
    val _ = benchmark_tick ()
    val _ = if ordinary then
        (benchmark_depth := !benchmark_depth + 1;
         benchmark_begins := !benchmark_begins + 1)
      else (benchmark_mask := !benchmark_mask + 1;
            benchmark_charge_begins := !benchmark_charge_begins + 1)
    val result = (Result (restore f) handle exn => Raised exn)
    val closed = (Result (finish_tick ()) handle exn =>
      (benchmark_valid := false; Raised exn))
    val _ = if ordinary then
        (benchmark_depth := !benchmark_depth - 1;
         benchmark_ends := !benchmark_ends + 1)
      else (benchmark_mask := !benchmark_mask - 1;
            benchmark_charge_ends := !benchmark_charge_ends + 1)
    val _ = case result of Raised _ => benchmark_valid := false | _ => ()
  in case result of Raised exn => PolyML.Exception.reraise exn
     | Result value => (case closed of Result () => value
         | Raised exn => PolyML.Exception.reraise exn) end)
fun benchmark_scope ordinary f =
  benchmark_scope_with_tick benchmark_tick ordinary f
fun benchmark_ordinary f = benchmark_scope true f
fun benchmark_charge f = benchmark_scope false f
fun benchmark_snapshot () = uninterruptible (fn _ =>
  let val _ = benchmark_tick ()
      val stats = PolyML.Statistics.getLocalStats ()
      val threads = #threadsTotal stats
      val signals = #threadsWaitSignal stats
      val main = benchmark_is_main ()
      val pools = List.all (fn check => check ()) (!benchmark_pools)
      val active = !benchmark_depth + !benchmark_mask
      val valid = !benchmark_valid andalso active=0 andalso
        !benchmark_begins = !benchmark_ends andalso
        !benchmark_charge_begins = !benchmark_charge_ends andalso
        benchmark_runtime_idle (threads,signals) andalso main andalso pools andalso
        PolyThread.Thread.benchmark_no_children ()
  in {elapsed= !benchmark_last, excluded= !benchmark_excluded,
      ordinary= !benchmark_ordinary_time, valid=valid, active=active,
      begins= !benchmark_begins, ends= !benchmark_ends,
      charge_begins= !benchmark_charge_begins,
      charge_ends= !benchmark_charge_ends,
      threads=threads, signals=signals, main=main, pools=pools} end)

type passive_state =
  {initialized : bool, commands : IntInf.int, writes : IntInf.int,
   command_writes : IntInf.int option}
val initialized = ref false
val commands : IntInf.int ref = ref 0
val writes : IntInf.int ref = ref 0
val depth = ref 0
val command_writes : IntInf.int option ref = ref NONE
fun resetPassive () = uninterruptible (fn _ =>
  if !initialized orelse !depth <> 0 then false
  else (initialized := true; commands := 0; writes := 0; true))
fun passiveState () : passive_state =
  {initialized= !initialized,commands= !commands,writes= !writes,
   command_writes= !command_writes}
fun beginPassive () =
  (if !depth=0 then
     (if !initialized then commands:= !commands+1 else ();
      command_writes:=SOME (!writes)) else ();
   depth:= !depth+1)
fun beginRepl () =
  (if !initialized then commands:= !commands+1 else ();
   command_writes:=SOME (!writes); depth:= !depth+1)
fun endPassive () =
  if !depth<=0 then raise Fail "unbalanced passive command"
  else (depth:= !depth-1; if !depth=0 then command_writes:=NONE else ())
fun passiveNamespace (ns : PolyML.NameSpace.nameSpace) = let
  fun enter skip f (name,value) =
    if not (!initialized) then f (name,value)
    else uninterruptible (fn restore =>
      let val result = (restore (fn () => f (name,value)); NONE)
            handle exn => SOME exn
          val _ = if skip andalso name="it" then () else writes:= !writes+1
      in case result of NONE => ()
         | SOME exn => PolyML.Exception.reraise exn end)
in {lookupVal= #lookupVal ns, enterVal=enter true (#enterVal ns),
    allVal= #allVal ns,
    lookupType= #lookupType ns, enterType=enter false (#enterType ns),
    allType= #allType ns,
    lookupFix= #lookupFix ns, enterFix=enter false (#enterFix ns),
    allFix= #allFix ns,
    lookupStruct= #lookupStruct ns, enterStruct=enter false (#enterStruct ns),
    allStruct= #allStruct ns,
    lookupSig= #lookupSig ns, enterSig=enter false (#enterSig ns),
    allSig= #allSig ns,
    lookupFunct= #lookupFunct ns, enterFunct=enter false (#enterFunct ns),
    allFunct= #allFunct ns} : PolyML.NameSpace.nameSpace end

(* Private instrumentation charges these complete observer-only seams. *)
fun source_setup f x = benchmark_charge (fn () => f x)
fun source_work f x = benchmark_charge (fn () => f x)
fun source_fallback f x = benchmark_charge (fn () => f x)
fun source_transition f = uninterruptible (fn _ => f ())

datatype source_input = Cursor of HOLSource.source_reader
                      | Plain of HOLSource.reader

fun use_reader_core (hooks : observer option) fname supplied =
  let
    open PolyML
    val {read=infn,fileline,eof} = case supplied of
        Cursor {reader,...} => reader | Plain reader => reader
    fun transaction restore = let
    val reported = ref false
    fun fail () = uninterruptible (fn _ =>
      if !reported then () else
        (reported:=true;
         case hooks of NONE => ()
           | SOME {violation,...} => source_work violation ()))
    val begun = ref false
    fun cleanup () =
      if !begun then (endPassive (); begun:=false) else ()
    fun run () = let
    val _ = (beginPassive (); begun:=true)
    fun execute () = let
    fun line () = #line (fileline ()) + 1
    fun plain_drain () = case supplied of Cursor {drain,...} => drain ()
      | Plain _ => ()
    fun make_observed (h : observer) = let
      (* Every allocation and adapter below is observer-only setup. *)
      val owner = not (#command_open h ())
      val compiler_failure : exn option ref = ref NONE
      fun raw_callback f x = case !compiler_failure of
          SOME exn => PolyML.Exception.reraise exn
        | NONE => (f x handle exn => uninterruptible (fn _ =>
            (case !compiler_failure of NONE => compiler_failure:=SOME exn
               | SOME _ => ();
             PolyML.Exception.reraise exn)))
      val deliver = raw_callback (#read_chunk h)
      fun invoke_work f = raw_callback f ()
      val unit_work = source_work invoke_work
      val (read,drain) = case supplied of
          Cursor {attach,drain,...} =>
            (attach {deliver=deliver,work=unit_work}; (infn,drain))
        | Plain _ => let
            (* The generic legacy reader has no consumed-span cursor. The
               complete fallback is conservatively charged, not its compiler
               or parser disguised as shared ordinary work. *)
            val chars = Array.array (4096,#"\000")
            val used = ref 0
            fun flush () = if !used=0 then () else let
              val text=CharVector.tabulate (!used,fn i => Array.sub (chars,i))
              val _ = used:=0
            in deliver text end
            val drain = source_work flush
            fun read () = case infn () of NONE => (drain (); NONE)
              | SOME c => (Array.update (chars,!used,c); used:= !used+1;
                  if !used=4096 then drain () else (); SOME c)
          in (raw_callback read,drain) end
      fun before_callback f = let
        fun invoke x = (drain (); raw_callback f x)
      in source_work invoke end
      val ns = #namespace h
      val namespace = {
        lookupVal=before_callback (#lookupVal ns),
        enterVal=before_callback (#enterVal ns),
        allVal=before_callback (#allVal ns),
        lookupType=before_callback (#lookupType ns),
        enterType=before_callback (#enterType ns),
        allType=before_callback (#allType ns),
        lookupFix=before_callback (#lookupFix ns),
        enterFix=before_callback (#enterFix ns),
        allFix=before_callback (#allFix ns),
        lookupStruct=before_callback (#lookupStruct ns),
        enterStruct=before_callback (#enterStruct ns),
        allStruct=before_callback (#allStruct ns),
        lookupSig=before_callback (#lookupSig ns),
        enterSig=before_callback (#enterSig ns),
        allSig=before_callback (#allSig ns),
        lookupFunct=before_callback (#lookupFunct ns),
        enterFunct=before_callback (#enterFunct ns),
        allFunct=before_callback (#allFunct ns)
      } : PolyML.NameSpace.nameSpace
      fun check () = case !compiler_failure of NONE => ()
        | SOME exn => PolyML.Exception.reraise exn
      fun finish status = if not owner then () else let
        val drained = (Result (drain ()) handle exn => Raised exn)
        val primary = case status of SOME exn => SOME exn
          | NONE => (case drained of Raised exn => SOME exn | Result () => NONE)
        (* Abort delivery is independent of forward-work failure gates. *)
        val ended = (Result (#end_command h primary)
                     handle exn => Raised exn)
      in case primary of SOME exn => PolyML.Exception.reraise exn
         | NONE => (case ended of Result () => ()
             | Raised exn => PolyML.Exception.reraise exn) end
      val finish = source_work finish
      fun mark label = (drain (); #boundary h label)
      val mark = source_work mark
      val _ = (if owner then #begin_command h () else ())
        handle exn => ((fail () handle _ => ());
          (finish (SOME exn) handle _ => ()); PolyML.Exception.reraise exn)
    in {read=read,drain=drain,namespace=namespace,check=check,
        finish=finish,mark=mark,observed=true} end
    val ops = case hooks of NONE =>
        {read=infn,drain=plain_drain,namespace=globalNameSpace,
         check=fn () => (),finish=fn _ => (),
         mark=fn _ => plain_drain (),observed=false}
      | SOME h => source_setup make_observed h
    val {read,drain,namespace,check,finish,mark,observed} = ops
    fun release_checked result =
      (check (); case result of Result value => value
        | Raised exn => PolyML.Exception.reraise exn)
    fun checked f = if not observed then f () else let
      (* The ordinary body is outside both seams. Result construction,
         callback-cause checking and release are observer adapter work. *)
      val result = (source_work Result (f ())
                    handle exn => source_work Raised exn)
    in source_work release_checked result end
    fun work () = (mark ("QUse.begin:" ^ fname);
      while not (eof()) do (
        let val declaration = checked (fn () => compiler
          (read,[Compiler.CPFileName fname,Compiler.CPLineNo line,
                 Compiler.CPNameSpace (passiveNamespace namespace)]))
            val _ = drain ()
        in checked declaration end;
        if hadError () then (drain (); fail ()) else ();
        if !failOnError andalso hadError () then
          OS.Process.exit OS.Process.failure else ()
      ); mark ("QUse.end:" ^ fname))
    val result = (restore work; drain (); NONE) handle exn => SOME exn
    val _ = case result of SOME exn =>
          ((drain () handle _ => ()); (fail () handle _ => ());
           (finish (SOME exn) handle _ => ()))
      | NONE => (finish NONE handle exn =>
          ((fail () handle _ => ()); PolyML.Exception.reraise exn))
    in case result of NONE => () | SOME exn => PolyML.Exception.reraise exn end
    val result = (Result (execute ()) handle exn => Raised exn)
    val closed = (Result (cleanup ()) handle exn => Raised exn)
    in case result of Raised exn => PolyML.Exception.reraise exn
       | Result () => (case closed of Result () => ()
           | Raised exn => PolyML.Exception.reraise exn) end
    in run () handle exn =>
      ((fail () handle _ => ()); (cleanup () handle _ => ());
       PolyML.Exception.reraise exn) end
  (* Every reader uses this guard. The compiler loop runs through restore;
     setup and cleanup stay deferred. *)
  in uninterruptible transaction end

fun use_reader_with hooks fname reader =
  source_fallback (fn () => use_reader_core hooks fname (Plain reader)) ()

fun use_source_reader_with hooks fname reader =
  use_reader_core hooks fname (Cursor reader)

fun operation_hooks () = let
    val hooks = !observer
  in hooks end

fun use_reader fname reader = use_reader_with (operation_hooks ()) fname reader

fun reject_open (hooks : observer option) exn =
  ((case hooks of NONE => ()
      | SOME {violation,...} => source_work violation ())
     handle _ => ();
   PolyML.Exception.reraise exn)

fun prim_use {quietOpen} fname =
    let
      val hooks = operation_hooks ()
      val reader =
        HOLSource.fileToSourceReader
          {quietOpen=quietOpen,print=emit,protect=source_transition} fname
        handle exn => reject_open hooks exn
    in use_source_reader_with hooks fname reader end

val use = prim_use {quietOpen = false}


fun useScript fname =
    let
      val hooks = operation_hooks ()
      val istream = TextIO.openIn fname
        handle exn => reject_open hooks exn
      val reader =
        HOLSource.streamToSourceReader
          {quietOpen=false,print=emit,protect=source_transition} fname istream
        handle exn => ((TextIO.closeIn istream handle _ => ());
                       reject_open hooks exn)
      val result = (Result (use_source_reader_with hooks fname reader)
                    handle exn => Raised exn)
      val closed = (Result (TextIO.closeIn istream) handle exn => Raised exn)
    in case result of Raised exn => PolyML.Exception.reraise exn
       | Result () => (case closed of Result () => ()
           | Raised exn => reject_open hooks exn)
    end

end
