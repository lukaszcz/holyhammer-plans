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

fun benchmark_mask f x = benchmark_charge (fn () => f x)
fun benchmark_namespace (ns : PolyML.NameSpace.nameSpace) = {
  lookupVal=benchmark_mask (#lookupVal ns),
  enterVal=benchmark_mask (#enterVal ns),
  allVal=benchmark_mask (#allVal ns),
  lookupType=benchmark_mask (#lookupType ns),
  enterType=benchmark_mask (#enterType ns),
  allType=benchmark_mask (#allType ns),
  lookupFix=benchmark_mask (#lookupFix ns),
  enterFix=benchmark_mask (#enterFix ns),
  allFix=benchmark_mask (#allFix ns),
  lookupStruct=benchmark_mask (#lookupStruct ns),
  enterStruct=benchmark_mask (#enterStruct ns),
  allStruct=benchmark_mask (#allStruct ns),
  lookupSig=benchmark_mask (#lookupSig ns),
  enterSig=benchmark_mask (#enterSig ns),
  allSig=benchmark_mask (#allSig ns),
  lookupFunct=benchmark_mask (#lookupFunct ns),
  enterFunct=benchmark_mask (#enterFunct ns),
  allFunct=benchmark_mask (#allFunct ns)
} : PolyML.NameSpace.nameSpace
fun benchmark_observer (hooks : observer) = {
  namespace=benchmark_namespace (#namespace hooks),
  command_open=benchmark_mask (#command_open hooks),
  begin_command=benchmark_mask (#begin_command hooks),
  end_command=benchmark_mask (#end_command hooks),
  boundary=benchmark_mask (#boundary hooks),
  read_chunk=benchmark_mask (#read_chunk hooks),
  violation=benchmark_mask (#violation hooks)
} : observer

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

fun use_reader_with (hooks : observer option) fname
                    {read = infn, fileline, eof} =
  let
    open PolyML
    fun transaction restore = let
    val reported = ref false
    fun fail () = uninterruptible (fn _ =>
      if !reported then () else
        (reported:=true;
         case hooks of NONE => () | SOME {violation,...} => violation ()))
    fun bookkeeping f = case hooks of NONE => uninterruptible (fn _ => f ())
      | SOME _ => f ()
    val begun = ref false
    fun cleanup () = bookkeeping (fn () =>
      if !begun then (endPassive (); begun:=false) else ())
    fun run () = let
    val _ = bookkeeping (fn () => (beginPassive (); begun:=true))
    fun execute () = let
    fun line () = #line (fileline ()) + 1
    (* Keep one coherent observer bundle throughout a file, including nested
       uses. Installation by a declaration applies to the next file. *)
    val owner = case hooks of NONE => false
      | SOME {command_open,...} => not (command_open ())
    val compiler_failure : exn option ref option = case hooks of NONE => NONE
      | SOME _ => SOME (ref NONE)
    fun callback f x = case compiler_failure of NONE => f x
      | SOME saved => (case !saved of
          SOME exn => PolyML.Exception.reraise exn
        | NONE => (f x handle exn =>
            uninterruptible (fn _ =>
              (case !saved of NONE => saved:=SOME exn | SOME _ => ();
               PolyML.Exception.reraise exn))))
    fun check_callback_failure () = case compiler_failure of NONE => ()
      | SOME saved => (case !saved of NONE => ()
          | SOME exn => PolyML.Exception.reraise exn)
    fun checked f = let
      val result = (Result (f ()) handle exn => Raised exn)
      val _ = check_callback_failure ()
    in case result of Result value => value
         | Raised exn => PolyML.Exception.reraise exn end
    val buffer = case hooks of NONE => NONE
      | SOME _ => SOME (Array.array (4096,#"\000"),ref 0)
    fun flush () = case (hooks,buffer) of
        (SOME {read_chunk,...},SOME (chars,used)) =>
          if !used = 0 then () else let
            val text = CharVector.tabulate (!used,fn i => Array.sub (chars,i))
            (* Consume before delivery: nested uses and a failing callback
               must never replay this chunk during cleanup. *)
            val _ = used := 0
          in callback read_chunk text end
      | _ => ()
    fun mark label = case hooks of NONE => ()
      | SOME {boundary,...} => (flush (); boundary label)
    fun finish status = case hooks of SOME {end_command,...} =>
          if owner then (flush (); end_command status) else () | NONE => ()
    val _ = (case hooks of SOME {begin_command,...} =>
          if owner then begin_command () else () | NONE => ())
      handle exn => ((fail () handle _ => ());
                     (finish (SOME exn) handle _ => ());
                     PolyML.Exception.reraise exn)
    val read = case buffer of NONE => infn | SOME (chars,used) => fn () =>
      case infn () of NONE => (flush (); NONE) | SOME c =>
        (Array.update (chars,!used,c); used:= !used+1;
         if !used=4096 then flush () else (); SOME c)
    val read = case hooks of NONE => read | SOME _ => callback read
    fun before_callback f x = (flush (); callback f x)
    fun observed_namespace (ns : PolyML.NameSpace.nameSpace) = {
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
    val namespace = case hooks of NONE => globalNameSpace
      | SOME {namespace,...} => observed_namespace namespace
    fun compile () = let
      fun work () = compiler
        (read, [Compiler.CPFileName fname, Compiler.CPLineNo line,
                Compiler.CPNameSpace (passiveNamespace namespace)])
    in case compiler_failure of NONE => work ()
       | SOME _ =>
           (* Poly/ML may catch a reader or namespace callback exception
              and replace it with a compiler error. Keep the first cause
              before allowing any returned declaration to execute. *)
           checked work
    end
    fun work () = (mark ("QUse.begin:" ^ fname);
      while not (eof()) do (
      let val declaration = compile ()
          val _ = flush ()
      in case compiler_failure of NONE => declaration ()
           | SOME _ => checked declaration end;
      if hadError () then (flush (); fail ()) else ();
      if !failOnError andalso hadError () then
        OS.Process.exit OS.Process.failure
      else ()
      ); mark ("QUse.end:" ^ fname))
    val result = (restore work; flush (); NONE) handle exn => SOME exn
    (* A failing body owns the exception even when delivery or final observer
       cleanup also fails. Each callback still gets its cleanup opportunity. *)
    val _ = case result of SOME exn =>
          ((flush () handle _ => ()); (fail () handle _ => ());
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
  in case hooks of NONE => transaction (fn f => f ())
     | SOME _ => uninterruptible transaction end

fun operation_hooks () = let
    val hooks = Option.map benchmark_observer (!observer)
  in hooks end

fun use_reader fname reader = use_reader_with (operation_hooks ()) fname reader

fun reject_open (hooks : observer option) exn =
  ((case hooks of NONE => () | SOME {violation,...} => violation ())
     handle _ => ();
   PolyML.Exception.reraise exn)

fun prim_use {quietOpen} fname =
    let
      val hooks = operation_hooks ()
      val reader =
        HOLSource.fileToReader {quietOpen = quietOpen, print = emit} fname
        handle exn => reject_open hooks exn
    in use_reader_with hooks fname reader end

val use = prim_use {quietOpen = false}


fun useScript fname =
    let
      val hooks = operation_hooks ()
      val istream = TextIO.openIn fname
        handle exn => reject_open hooks exn
      val reader =
        HOLSource.streamToReader {quietOpen = false, print = emit} fname istream
        handle exn => ((TextIO.closeIn istream handle _ => ());
                       reject_open hooks exn)
      val result = (Result (use_reader_with hooks fname reader)
                    handle exn => Raised exn)
      val closed = (Result (TextIO.closeIn istream) handle exn => Raised exn)
    in case result of Raised exn => PolyML.Exception.reraise exn
       | Result () => (case closed of Result () => ()
           | Raised exn => reject_open hooks exn)
    end

end
