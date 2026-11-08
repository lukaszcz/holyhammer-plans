structure QUse :> QUse =
struct

val {print = emit, hadError} = HOLSourceParser.trackingPrint print
val failOnError = ref false
type observer =
  {namespace : PolyML.NameSpace.nameSpace, command_open : unit -> bool,
   begin_command : unit -> unit, end_command : exn option -> unit,
   boundary : string -> unit, read_char : char -> unit,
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

fun use_reader fname {read = infn, fileline, eof} =
  let
    open PolyML
    val hooks = !observer
    fun transaction restore = let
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
    fun mark label = case hooks of NONE => ()
      | SOME {boundary,...} => boundary label
    fun fail () = case hooks of NONE => ()
      | SOME {violation,...} => violation ()
    fun finish status = case hooks of SOME {end_command,...} =>
          if owner then end_command status else () | NONE => ()
    val _ = (case hooks of SOME {begin_command,...} =>
          if owner then begin_command () else () | NONE => ())
      handle exn => (fail (); (finish (SOME exn) handle _ => ());
                     PolyML.Exception.reraise exn)
    fun read () = case infn () of NONE => NONE | SOME c =>
      (case hooks of NONE => () | SOME {read_char,...} => read_char c;
       SOME c)
    val namespace = case hooks of NONE => globalNameSpace
      | SOME {namespace,...} => namespace
    fun work () = (mark ("QUse.begin:" ^ fname);
      while not (eof()) do (
      compiler (read, [Compiler.CPFileName fname, Compiler.CPLineNo line,
                       Compiler.CPNameSpace (passiveNamespace namespace)]) ();
      if hadError () then fail () else ();
      if !failOnError andalso hadError () then
        OS.Process.exit OS.Process.failure
      else ()
      ); mark ("QUse.end:" ^ fname))
    val result = (restore work; NONE) handle exn => SOME exn
    val _ = case result of SOME _ => fail () | NONE => ()
    val _ = finish result
    in case result of NONE => () | SOME exn => PolyML.Exception.reraise exn end
    val result = (Result (execute ()) handle exn => Raised exn)
    val _ = cleanup ()
    in case result of Result () => () | Raised exn =>
      PolyML.Exception.reraise exn end
    in run () handle exn =>
      ((cleanup () handle _ => ()); PolyML.Exception.reraise exn) end
  in case hooks of NONE => transaction (fn f => f ())
     | SOME _ => uninterruptible transaction end

fun reject_open exn =
  ((case !observer of NONE => () | SOME {violation,...} => violation ())
     handle _ => ();
   PolyML.Exception.reraise exn)

fun prim_use {quietOpen} fname =
    (use_reader fname
      (HOLSource.fileToReader {quietOpen = quietOpen, print = emit} fname)
     handle exn => reject_open exn)

val use = prim_use {quietOpen = false}


fun useScript fname =
    let
      val istream = TextIO.openIn fname
      val reader =
        HOLSource.streamToReader {quietOpen = false, print = emit} fname istream
      val _ = use_reader fname reader
              handle e => (TextIO.closeIn istream; PolyML.Exception.reraise e)
    in
      TextIO.closeIn istream
    end handle exn => reject_open exn

end
