open HolKernel boolLib testutils
val batching_load = use
val _ = batching_load "/tmp/hh-observer-batching-004-fjsgjwn4/core/HOLSource.sig"
val _ = print "BATCHING-LOADED /tmp/hh-observer-batching-004-fjsgjwn4/core/HOLSource.sig\n"
val _ = batching_load "/tmp/hh-observer-batching-004-fjsgjwn4/core/HOLSource.sml"
val _ = print "BATCHING-LOADED /tmp/hh-observer-batching-004-fjsgjwn4/core/HOLSource.sml\n"
val _ = batching_load "/tmp/hh-observer-batching-004-fjsgjwn4/core/quse.sig"
val _ = print "BATCHING-LOADED /tmp/hh-observer-batching-004-fjsgjwn4/core/quse.sig\n"
val _ = batching_load "/tmp/hh-observer-batching-004-fjsgjwn4/core/quse.sml"
val _ = print "BATCHING-LOADED /tmp/hh-observer-batching-004-fjsgjwn4/core/quse.sml\n"
open HolKernel boolLib testutils
fun check name b = (tprint name; if b then OK () else die name)
exception CursorStop
val depth = ref 0
val work_calls = ref 0
val protect_depth = ref 0
fun protect f = Thread_Attributes.uninterruptible (fn _ => fn () => let
  val _ = protect_depth:= !protect_depth+1
  val result = Exn.capture f ()
  val _ = protect_depth:= !protect_depth-1
in Exn.release result end) ()
fun work f = let
  val _ = depth:= !depth+1
  val _ = work_calls:= !work_calls+1
  val result = Exn.capture f ()
  val _ = depth:= !depth-1
in Exn.release result end
fun take ({read,...} : HOLSource.reader) = let
  fun loop acc = case read () of NONE => String.implode (rev acc)
    | SOME c => loop (c::acc)
in loop [] end
val args = {quietOpen=true,print=print}
val cursor_args = {quietOpen=true,print=print,protect=protect}
val text = "val _ = ignore \"" ^
  String.implode (List.tabulate (8193,fn _ => #"x")) ^ "\";\n"
fun exercise name legacy (cursor : HOLSource.source_reader) = let
  val expected = take legacy
  val _ = (depth:=0; work_calls:=0)
  val chunks = ref []
  fun deliver s =
    if !depth<>1 orelse !protect_depth<>0 orelse
       size s=0 orelse size s>4096 then
      raise Fail "cursor delivery outside complete work seam"
    else chunks:=s :: !chunks
  val _ = #attach cursor {deliver=deliver,work=work}
  val _ = #drain cursor ()
  val early = null (!chunks)
  val actual = take (#reader cursor)
  val _ = #drain cursor ()
  val delivered = String.concat (rev (!chunks))
in check name (early andalso actual=expected andalso delivered=expected
     andalso !depth=0 andalso !work_calls<100
     andalso List.exists (fn s => size s=4096) (!chunks)) end
val _ = exercise "source cursor string API preserves the legacy char oracle"
  (HOLSource.stringToReader args text)
  (HOLSource.stringToSourceReader cursor_args text)
fun input () = let val pending = ref text in fn _ =>
  if !depth<>0 orelse !protect_depth<>0 then
    raise Fail "ordinary parser entered observer work/protect seam"
  else let val s= !pending in pending:=""; s end end
val _ = exercise "source cursor input parser stays outside observer work"
  (HOLSource.inputToReader args "cursor-input" (input ()))
  (HOLSource.inputToSourceReader cursor_args "cursor-input" (input ()))
val path = OS.FileSys.tmpName ()
val out = TextIO.openOut path
val _ = (TextIO.output (out,text); TextIO.closeOut out)
val _ = exercise "source cursor file API preserves consumed bytes exactly"
  (HOLSource.fileToReader args path)
  (HOLSource.fileToSourceReader cursor_args path)
val stream1 = TextIO.openIn path
val stream2 = TextIO.openIn path
val _ = exercise "source cursor stream API preserves consumed bytes exactly"
  (HOLSource.streamToReader args path stream1)
  (HOLSource.streamToSourceReader cursor_args path stream2)
val _ = (TextIO.closeIn stream1; TextIO.closeIn stream2)
val _ = OS.FileSys.remove path
val expected = take (HOLSource.stringToReader args text)
val once = HOLSource.stringToSourceReader cursor_args text
val original : string list ref = ref []
val replacement = ref false
val _ = #attach once {deliver=fn s => original:=s :: !original,work=work}
val second = Exn.capture (#attach once)
  {deliver=fn _ => replacement:=true,work=work}
val _ = take (#reader once)
val _ = #drain once ()
val _ = check "source cursor attach is once-only and retains its first sink"
  ((case second of Exn.Exn (Fail _) => true | _ => false) andalso
   not (!replacement) andalso String.concat (rev (!original))=expected)
val late = HOLSource.stringToSourceReader cursor_args text
val _ = #read (#reader late) ()
val _ = #read (#reader late) ()
val late_chunks : string list ref = ref []
val _ = #attach late {deliver=fn s => late_chunks:=s :: !late_chunks,work=work}
val _ = #drain late ()
val before_read = null (!late_chunks)
val _ = take (#reader late)
val _ = #drain late ()
val _ = check "source cursor late attach never publishes earlier consumption"
  (before_read andalso String.concat (rev (!late_chunks))=
    String.extract (expected,2,NONE))
fun failing cause = let
  val cursor = HOLSource.stringToSourceReader cursor_args text
  val chunks = ref []
  val raised = ref false
  val read_count = ref 0
  val _ = (depth:=0; work_calls:=0)
  fun deliver s =
    (if !depth=1 then () else raise Fail "missing cursor work scope";
     chunks:=s :: !chunks;
     if size s=4096 andalso not (!raised) then
       (raised:=true; raise cause) else ())
  val _ = #attach cursor {deliver=deliver,work=work}
  fun consume () = case #read (#reader cursor) () of NONE => ()
    | SOME _ => (read_count:= !read_count+1; consume ())
  val result = Exn.capture consume ()
  val stopped_after = !read_count
  val _ = #drain cursor ()
  val prefix = String.concat (rev (!chunks))
  val same = case (cause,result) of
      (CursorStop,Exn.Exn CursorStop) => true
    | (Interrupt,Exn.Exn Interrupt) => true
    | _ => false
  val _ = consume ()
  val _ = #drain cursor ()
in same andalso !raised andalso !depth=0
   andalso prefix=String.substring (expected,0,stopped_after)
   andalso String.concat (rev (!chunks))=expected end
val _ = check "source cursor failing delivery is consumed before retry"
  (failing CursorStop)
val _ = check "source cursor Interrupt retains cause and balanced work scope"
  (failing Interrupt)
fun transition_fault before_commit = let
  val armed = ref false
  val raised = ref false
  fun guarded f =
    if !armed andalso not (!raised) then
      (raised:=true;
       if before_commit then raise Interrupt else (protect f; raise Interrupt))
    else protect f
  val cursor = HOLSource.stringToSourceReader
    {quietOpen=true,print=print,protect=guarded} text
  val chunks = ref []
  val count = ref 0
  fun deliver s = (chunks:=s :: !chunks;
    if size s=4096 then armed:=true else ())
  val _ = #attach cursor {deliver=deliver,work=work}
  fun consume () = case #read (#reader cursor) () of NONE => ()
    | SOME _ => (count:= !count+1; consume ())
  val result = Exn.capture consume ()
  val stopped = !count
  val _ = #drain cursor ()
  val prefix = String.concat (rev (!chunks))
  val _ = consume ()
  val _ = #drain cursor ()
in (case result of Exn.Exn Interrupt => true | _ => false) andalso !raised
   andalso prefix=String.substring (expected,0,stopped)
   andalso String.concat (rev (!chunks))=expected andalso !protect_depth=0 end
val _ = check "source cursor pre-commit interruption retains the old span"
  (transition_fault true)
val _ = check "source cursor post-commit interruption retains the new span"
  (transition_fault false)
fun work_post_fault () = let
  val armed = ref false
  val raised = ref false
  val chunks = ref []
  val count = ref 0
  fun post f = (work f; if !armed andalso not (!raised) then
    (raised:=true; raise Interrupt) else ())
  val cursor = HOLSource.stringToSourceReader cursor_args text
  fun deliver s = (chunks:=s :: !chunks;
    if size s=4096 then armed:=true else ())
  val _ = #attach cursor {deliver=deliver,work=post}
  fun consume () = case #read (#reader cursor) () of NONE => ()
    | SOME _ => (count:= !count+1; consume ())
  val result = Exn.capture consume ()
  val stopped = !count
  val _ = #drain cursor ()
  val prefix = String.concat (rev (!chunks))
  val _ = consume ()
  val _ = #drain cursor ()
in (case result of Exn.Exn Interrupt => true | _ => false) andalso !raised
   andalso prefix=String.substring (expected,0,stopped)
   andalso String.concat (rev (!chunks))=expected andalso !depth=0 end
val _ = check "source cursor work-after-advance fault cannot replay old bytes"
  (work_post_fault ())
(* The conditional operation opts out of empty work explicitly; drain
   retains its observable callback behavior for existing clients. *)
fun pending_delivery () = let
  val cursor = HOLSource.stringToSourceReader cursor_args text
  val calls = ref 0
  val chunks = ref ([] : string list)
  fun observed f = (calls:= !calls+1; work f)
  val _ = #attach cursor {deliver=fn s => chunks:=s :: !chunks,
                         work=observed}
  val _ = #drain_if_pending cursor ()
  val initially_quiet = !calls=0
  val _ = #drain cursor ()
  val old_empty_called = !calls=1
  val first = #read (#reader cursor) ()
  val calls_before = !calls
  val _ = #drain_if_pending cursor ()
  val delivered_once = !calls=calls_before+1 andalso
    String.concat (rev (!chunks)) =
      (case first of SOME c => String.str c | NONE => "")
  val calls_after = !calls
  val _ = #drain_if_pending cursor ()
  val quiet_again = !calls=calls_after
  val _ = #drain cursor ()
  val old_called_again = !calls=calls_after+1
  val _ = take (#reader cursor)
  val _ = #drain_if_pending cursor ()
in initially_quiet andalso old_empty_called andalso delivered_once
   andalso quiet_again andalso old_called_again andalso !depth=0
   andalso String.concat (rev (!chunks))=expected end
val _ = check "conditional drain omits empty work but retains pending delivery"
  (pending_delivery ())
fun pending_work_interrupt nonempty = let
  val cursor = HOLSource.stringToSourceReader cursor_args text
  val armed = ref false
  val raised = ref false
  val chunks = ref ([] : string list)
  fun post f = (work f; if !armed andalso not (!raised) then
    (raised:=true; raise Interrupt) else ())
  val _ = #attach cursor {deliver=fn s => chunks:=s :: !chunks,work=post}
  val _ = if nonempty then ignore (#read (#reader cursor) ()) else ()
  val _ = armed:=true
  val result = Exn.capture (if nonempty then #drain_if_pending cursor
                           else #drain cursor) ()
  val count = length (!chunks)
  val _ = #drain_if_pending cursor ()
  val no_replay = length (!chunks)=count
  val _ = take (#reader cursor)
  val _ = #drain cursor ()
in (case result of Exn.Exn Interrupt => true | _ => false)
   andalso !raised andalso no_replay andalso !depth=0
   andalso count=(if nonempty then 1 else 0)
   andalso String.concat (rev (!chunks))=expected end
val _ = check "ordinary empty drain preserves post-work Interrupt"
  (pending_work_interrupt false)
val _ = check "conditional pending drain preserves post-work Interrupt once"
  (pending_work_interrupt true)
fun pending_reentrant () = let
  val cursor = HOLSource.stringToSourceReader cursor_args text
  val observed = ref (NONE : exn option)
  val entered = ref false
  val chunks = ref ([] : string list)
  fun deliver s =
    (chunks:=s :: !chunks;
     if !entered then () else
       (entered:=true;
        observed:=(case Exn.capture (#drain_if_pending cursor) () of
            Exn.Exn error => SOME error | Exn.Res () => NONE)))
  val _ = #attach cursor {deliver=deliver,work=work}
  val _ = #read (#reader cursor) ()
  val _ = #drain_if_pending cursor ()
  val _ = take (#reader cursor)
  val _ = #drain cursor ()
in (case !observed of SOME (Fail message) =>
      message="reentrant source reader drain" | _ => false)
   andalso !depth=0 andalso String.concat (rev (!chunks))=expected end
val _ = check "conditional drain rejects reentrant empty delivery"
  (pending_reentrant ())
(* A private source copy inserts one-shot faults at otherwise inaccessible
   setup/prefetch windows. Production source has no fault-injection API. *)
structure CursorBusyFault = struct
  val busy = ref (NONE : exn option)
  val prefetch = ref (NONE : exn option)
  val bounds = ref false
  val factory = ref
    (NONE : (HOLSource.source_args -> string -> HOLSource.source_reader) option)
  fun hit cell = case !cell of NONE => ()
    | SOME exn => (cell:=NONE; raise exn)
end
fun replace_once old new text = let
  val (left,right) = Substring.position old (Substring.full text)
  val _ = if Substring.isEmpty right then raise Fail "cursor fixture seam"
          else ()
  val tail = String.extract (Substring.string right,size old,NONE)
  val _ = if String.isSubstring old tail then
            raise Fail "ambiguous cursor fixture seam" else ()
in Substring.string left ^ new ^ tail end
val input_source = TextIO.openIn "HOLSource-under-test.sml"
val private_source = TextIO.inputAll input_source
val _ = TextIO.closeIn input_source
val private_source = replace_once "structure HOLSource :> HOLSource ="
  "structure HOLSourceFault :> HOLSource =" private_source
val private_source = replace_once "else ((busy:=true;"
  "else ((busy:=true; CursorBusyFault.hit CursorBusyFault.busy;" private_source
val private_source = replace_once
  "else let val limit = !i in\n          if !consumed"
  "else let val _ = if !CursorBusyFault.bounds then \
  \(CursorBusyFault.bounds:=false; i:=size (!s)+1; consumed:= !i) \
  \else (); val limit = !i in\n          if !consumed" private_source
val private_source = replace_once "let val next=read ()"
  "let val next=(CursorBusyFault.hit CursorBusyFault.prefetch; read ())"
  private_source ^
  "\nval _ = CursorBusyFault.factory := SOME \
  \HOLSourceFault.stringToSourceReader;"
val private_index = ref 0
fun private_read () = if !private_index=size private_source then NONE else let
  val c=String.sub (private_source,!private_index)
in private_index:= !private_index+1; SOME c end
val _ = while !private_index<size private_source do
  PolyML.compiler (private_read,[]) ()
val private_factory = valOf (!CursorBusyFault.factory)
fun busy_fault cause = let
  val cursor = private_factory cursor_args text
  val chunks = ref []
  val _ = #attach cursor {deliver=fn s => chunks:=s :: !chunks,work=work}
  val _ = CursorBusyFault.busy:=SOME cause
  val result = Exn.capture (fn () => take (#reader cursor)) ()
  val _ = #drain cursor ()
  val _ = take (#reader cursor)
  val _ = #drain cursor ()
  val same = case (cause,result) of
      (CursorStop,Exn.Exn CursorStop) => true
    | (Interrupt,Exn.Exn Interrupt) => true
    | _ => false
in same andalso String.concat (rev (!chunks))=expected andalso !depth=0 end
val _ = check "source cursor busy setup failure leaves its guard reusable"
  (busy_fault CursorStop)
val _ = check "source cursor busy setup Interrupt leaves its guard reusable"
  (busy_fault Interrupt)
fun prefetch_fault () = let
  val cursor = private_factory cursor_args text
  val chunks = ref []
  val chars = ref []
  val _ = #attach cursor {deliver=fn s => chunks:=s :: !chunks,work=work}
  val _ = CursorBusyFault.prefetch:=SOME CursorStop
  fun consume () = case #read (#reader cursor) () of NONE => ()
    | SOME c => (chars:=c :: !chars; consume ())
  val first = Exn.capture consume ()
  val retry = Exn.capture consume ()
  val _ = #drain cursor ()
  val again = Exn.capture consume ()
  val _ = #drain cursor ()
  fun original (Exn.Exn CursorStop) = true | original _ = false
  val prefix = String.implode (rev (!chars))
in original first andalso original retry andalso original again
   andalso String.isPrefix prefix expected
   andalso String.concat (rev (!chunks))=prefix andalso !depth=0 end
val _ = check "source cursor uncertain prefetch progress \
             \poisons with original cause"
  (prefetch_fault ())

fun pending_invalid_bounds () = let
  val cursor = private_factory cursor_args text
  val delivered = ref false
  val _ = #attach cursor {deliver=fn _ => delivered:=true,work=work}
  val _ = CursorBusyFault.bounds:=true
  val result = Exn.capture (#drain_if_pending cursor) ()
  val original = Exn.capture (#drain cursor) ()
  fun invalid (Exn.Exn (Fail message)) =
        message="invalid source reader cursor"
    | invalid _ = false
in invalid result andalso invalid original andalso not (!delivered)
   andalso !depth=0 end
val _ = check "conditional drain validates equal cursors before quiet return"
  (pending_invalid_bounds ())
fun pending_poison () = let
  val cursor = private_factory cursor_args text
  val calls = ref 0
  fun observed f = (calls:= !calls+1; work f)
  val _ = #attach cursor {deliver=fn _ => (),work=observed}
  val _ = CursorBusyFault.prefetch:=SOME CursorStop
  val first = Exn.capture (fn () => take (#reader cursor)) ()
  val calls_before = !calls
  val _ = #drain_if_pending cursor ()
  val kept_work = !calls=calls_before+1
  val retry = Exn.capture (fn () => take (#reader cursor)) ()
  fun stopped (Exn.Exn CursorStop) = true | stopped _ = false
in stopped first andalso stopped retry andalso kept_work andalso !depth=0 end
val _ = check "conditional drain retains work and original prefetch poison"
  (pending_poison ())
