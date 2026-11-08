open HolKernel boolLib testutils
val cursor_load = use
val _ = cursor_load "/tmp/hh-cursor-coalescing-001-8i_ft_te/core/HOLSource.sig"
val _ = print "CURSOR-LOADED /tmp/hh-cursor-coalescing-001-8i_ft_te/core/HOLSource.sig\n"
val _ = cursor_load "/tmp/hh-cursor-coalescing-001-8i_ft_te/core/HOLSource.sml"
val _ = print "CURSOR-LOADED /tmp/hh-cursor-coalescing-001-8i_ft_te/core/HOLSource.sml\n"
val _ = cursor_load "/tmp/hh-cursor-coalescing-001-8i_ft_te/core/quse.sig"
val _ = print "CURSOR-LOADED /tmp/hh-cursor-coalescing-001-8i_ft_te/core/quse.sig\n"
val _ = cursor_load "/tmp/hh-cursor-coalescing-001-8i_ft_te/core/quse.sml"
val _ = print "CURSOR-LOADED /tmp/hh-cursor-coalescing-001-8i_ft_te/core/quse.sml\n"
open HolKernel boolLib testutils
fun check name b = (tprint name; if b then OK () else die name)
exception QueueStop
structure QueueHooks = struct
  val depth = ref 0
  val protected = ref 0
  val maximum = ref 0
  val segments = ref 0
  val busy = ref (NONE : exn option)
  val prefetch = ref (NONE : exn option)
  val bounds = ref false
  val raw = ref (NONE :
    (((unit -> unit) -> unit) -> string list -> HOLSource.source_reader)
    option)
  fun hit cell = case !cell of NONE => ()
    | SOME exn => (cell:=NONE; raise exn)
  fun observe (pieces,bytes) =
    if bytes<0 orelse bytes>4096 orelse length pieces>bytes orelse
       List.exists (fn s => size s=0) pieces orelse
       foldl (fn (s,n) => size s+n) 0 pieces<>bytes then
      raise Fail "invalid bounded queue"
    else (maximum:=Int.max (!maximum,bytes);
          segments:=Int.max (!segments,length pieces))
end
fun protect f = Thread_Attributes.uninterruptible (fn _ => fn () => let
  val _ = QueueHooks.protected:= !QueueHooks.protected+1
  val result = Exn.capture f ()
  val _ = QueueHooks.protected:= !QueueHooks.protected-1
in Exn.release result end) ()
fun work f = let
  val _ = QueueHooks.depth:= !QueueHooks.depth+1
  val result = Exn.capture f ()
  val _ = QueueHooks.depth:= !QueueHooks.depth-1
in Exn.release result end
fun take reader = let
  fun loop acc = case #read (reader : HOLSource.reader) () of
      NONE => String.implode (rev acc)
    | SOME c => loop (c::acc)
in loop [] end
fun replace_once old new text = let
  val (left,right) = Substring.position old (Substring.full text)
  val _ = if Substring.isEmpty right then raise Fail "queue fixture seam"
          else ()
  val tail = String.extract (Substring.string right,size old,NONE)
  val _ = if String.isSubstring old tail then
    raise Fail "ambiguous queue fixture seam" else ()
in Substring.string left ^ new ^ tail end
val input = TextIO.openIn "HOLSource-under-test.sml"
val private_source = TextIO.inputAll input
val _ = TextIO.closeIn input
val private_source = replace_once "structure HOLSource :> HOLSource ="
  "structure HOLSourceQueue =" private_source
val private_source = replace_once
  "else ((busy := true; action (); busy := false)"
  "else ((busy := true; QueueHooks.hit QueueHooks.busy; \
  \action (); busy := false)" private_source
val private_source = replace_once
  "pieces=text::pieces,bytes=total}"
  "pieces=text::pieces,bytes=total}; \
  \val _ = QueueHooks.observe (text::pieces,total)" private_source
val private_source = replace_once "fun state limit = let"
  "fun state limit = let val _ = if !QueueHooks.bounds then \
  \(QueueHooks.bounds:=false; pending:={consumed=limit+1,pieces=[],bytes=0}) \
  \else ()" private_source
val private_source = replace_once "let val next=read ()"
  "let val next=(QueueHooks.hit QueueHooks.prefetch; read ())"
  private_source ^
  "\nval _ = QueueHooks.raw := SOME (fn protect => fn spans => let \
  \val remaining = ref spans; fun next () = \
  \if !QueueHooks.depth<>0 orelse !QueueHooks.protected<>0 then \
  \raise Fail \"ordinary input in observer seam\" else \
  \case !remaining of [] => \"\" | s::ss => (remaining:=ss; s) \
  \in HOLSourceQueue.mkSourceReaderEOFWith true protect \
  \{read=next,fileline=fn _ => {file=\"queue\",line=1,col=1},\
  \close=fn () => ()} end);"
val private_index = ref 0
fun private_read () = if !private_index=size private_source then NONE else let
  val c=String.sub (private_source,!private_index)
in private_index:= !private_index+1; SOME c end
val _ = while !private_index<size private_source do
  PolyML.compiler (private_read,[]) ()
val raw = valOf (!QueueHooks.raw)
fun sink pieces text =
  if !QueueHooks.depth<>1 orelse !QueueHooks.protected<>0 orelse
     size text=0 orelse size text>4096 then
    raise Fail "queue delivery outside complete work seam"
  else pieces:=text :: !pieces
fun attached guarded spans = let
  val cursor = raw guarded spans
  val pieces = ref ([] : string list)
  val _ = #attach cursor {deliver=sink pieces,work=work}
in (cursor,pieces) end
fun tiny n = let
  val _ = (QueueHooks.maximum:=0; QueueHooks.segments:=0)
  val (cursor,pieces) = attached protect (List.tabulate (n,fn _ => "x"))
  val result = take (#reader cursor)
  val _ = #drain cursor ()
  val expected = String.implode (List.tabulate (n,fn _ => #"x"))
  val widths = if n<=4096 then [n] else [4096,n-4096]
in result=expected andalso String.concat (rev (!pieces))=expected
   andalso map size (rev (!pieces))=widths
   andalso !QueueHooks.maximum=Int.min (4096,n)
   andalso !QueueHooks.segments=Int.min (4096,n) end
val _ = check "coalesced tiny spans4095 preserve exact bounded payload"
  (tiny 4095)
val _ = check "coalesced tiny spans4096 flush at the exact queue limit"
  (tiny 4096)
val _ = check "coalesced tiny spans4097 split without dropping the tail"
  (tiny 4097)
val oversized = String.implode (List.tabulate (65537,fn _ => #"z"))
val (large,large_pieces) = attached protect [oversized,"ab"]
val large_actual = take (#reader large)
val _ = #drain large ()
val _ = check "oversized ordinary spans retain only bounded copied pieces"
  (large_actual=oversized ^ "ab" andalso
   String.concat (rev (!large_pieces))=large_actual andalso
   List.all (fn s => size s<=4096) (!large_pieces) andalso
   !QueueHooks.maximum<=4096 andalso !QueueHooks.segments<=4096)
fun prefix_barrier () = let
  val (cursor,pieces) = attached protect ["abc","def"]
  val chars = List.tabulate (4,fn _ => valOf (#read (#reader cursor) ()))
  val quiet = null (!pieces)
  val _ = #drain cursor ()
  val prefix = String.concat (rev (!pieces))
  val rest = take (#reader cursor)
in quiet andalso String.implode chars="abcd" andalso prefix="abcd"
   andalso rest="ef" andalso String.concat (rev (!pieces))="abcdef" end
val _ = check "explicit barrier flushes queued spans and current prefix"
  (prefix_barrier ())
fun late_attach () = let
  val cursor = raw protect ["abc","def"]
  val _ = (#read (#reader cursor) (); #read (#reader cursor) ())
  val pieces = ref ([] : string list)
  val _ = #attach cursor {deliver=sink pieces,work=work}
  val _ = #drain cursor ()
  val quiet = null (!pieces)
  val result = take (#reader cursor)
in quiet andalso result="cdef" andalso
   String.concat (rev (!pieces))=result end
val _ = check "coalesced late attachment omits previously consumed input"
  (late_attach ())
fun once_attach () = let
  val (cursor,pieces) = attached protect ["a","b"]
  val second = Exn.capture (#attach cursor)
    {deliver=fn _ => raise Fail "replacement sink",work=work}
  val _ = take (#reader cursor)
in (case second of Exn.Exn (Fail _) => true | _ => false)
   andalso String.concat (rev (!pieces))="ab" end
val _ = check "coalesced attach remains once-only with captured sink"
  (once_attach ())
fun reentrant () = let
  val cursor = raw protect ["a","b"]
  val seen = ref false
  val pieces = ref ([] : string list)
  fun deliver text = (sink pieces text;
    seen:=(case Exn.capture (#drain_if_pending cursor) () of
      Exn.Exn (Fail "reentrant source reader drain") => true | _ => false))
  val _ = #attach cursor {deliver=deliver,work=work}
  val _ = take (#reader cursor)
in !seen andalso String.concat (rev (!pieces))="ab" end
val _ = check "coalesced delivery rejects even an empty reentrant drain"
  (reentrant ())
fun delivery_fault cause = let
  val cursor = raw protect ["a","b","c"]
  val pieces = ref ([] : string list)
  val raised = ref false
  fun deliver text = (sink pieces text;
    if !raised then () else (raised:=true; raise cause))
  val _ = #attach cursor {deliver=deliver,work=work}
  val result = Exn.capture (fn () => take (#reader cursor)) ()
  val _ = #drain cursor ()
  val _ = take (#reader cursor)
  val same = case (cause,result) of
      (QueueStop,Exn.Exn QueueStop) => true
    | (Interrupt,Exn.Exn Interrupt) => true | _ => false
in same andalso length (!pieces)=1 andalso hd (!pieces)="abc"
   andalso !QueueHooks.depth=0 andalso !QueueHooks.protected=0 end
val _ = check "coalesced failing delivery consumes the batch before retry"
  (delivery_fault QueueStop)
val _ = check "coalesced delivery Interrupt retains cause without replay"
  (delivery_fault Interrupt)
fun transition_fault post = let
  val armed = ref false
  val raised = ref false
  fun guarded f = if !armed andalso not (!raised) then
    (raised:=true;
     if post then (protect f; raise Interrupt) else raise Interrupt)
    else protect f
  val (cursor,pieces) = attached guarded ["a","b","c","d","e"]
  val chars = ref ([] : char list)
  fun read () = case #read (#reader cursor) () of NONE => ()
    | SOME c => (chars:=c :: !chars; read ())
  val _ = List.tabulate (3,fn _ =>
    chars:=valOf (#read (#reader cursor) ()) :: !chars)
  val _ = armed:=true
  val result = Exn.capture read ()
  val _ = #drain cursor ()
  val prefix = String.concat (rev (!pieces))
  val _ = read ()
in (case result of Exn.Exn Interrupt => true | _ => false)
   andalso prefix="abc" andalso String.implode (rev (!chars))="abcde"
   andalso String.concat (rev (!pieces))="abcde" end
val _ = check "coalesced pre-commit interruption preserves queued ownership"
  (transition_fault false)
val _ = check "coalesced post-commit interruption preserves queued ownership"
  (transition_fault true)
fun work_fault () = let
  val cursor = raw protect ["a","b","c","d"]
  val pieces = ref ([] : string list)
  val armed = ref false
  val raised = ref false
  fun post f = (work f; if !armed andalso not (!raised) then
    (raised:=true; raise Interrupt) else ())
  val _ = #attach cursor {deliver=sink pieces,work=post}
  val _ = List.tabulate (2,fn _ => #read (#reader cursor) ())
  val _ = armed:=true
  val result = Exn.capture (fn () => take (#reader cursor)) ()
  val _ = #drain cursor ()
  val prefix = String.concat (rev (!pieces))
  val rest = take (#reader cursor)
in (case result of Exn.Exn Interrupt => true | _ => false)
   andalso prefix="ab" andalso rest="cd"
   andalso String.concat (rev (!pieces))="abcd" end
val _ = check "coalesced work-after-advance failure cannot replay old spans"
  (work_fault ())
fun busy_fault cause = let
  val (cursor,pieces) = attached protect ["a","b"]
  val _ = QueueHooks.busy:=SOME cause
  val result = Exn.capture (fn () => take (#reader cursor)) ()
  val _ = #drain cursor ()
  val actual = take (#reader cursor)
  val same = case (cause,result) of
      (QueueStop,Exn.Exn QueueStop) => true
    | (Interrupt,Exn.Exn Interrupt) => true | _ => false
in same andalso actual="ab" andalso
   String.concat (rev (!pieces))="ab" end
val _ = check "coalesced busy setup failure leaves the guard reusable"
  (busy_fault QueueStop)
val _ = check "coalesced busy setup Interrupt leaves the guard reusable"
  (busy_fault Interrupt)
fun prefetch_fault () = let
  val (cursor,pieces) = attached protect ["a","b","c","d","e"]
  val _ = List.tabulate (3,fn _ => #read (#reader cursor) ())
  val _ = QueueHooks.prefetch:=SOME QueueStop
  val first = Exn.capture (fn () => take (#reader cursor)) ()
  val _ = #drain cursor ()
  val second = Exn.capture (fn () => take (#reader cursor)) ()
  fun original (Exn.Exn QueueStop) = true | original _ = false
in original first andalso original second andalso
   String.concat (rev (!pieces))="abc" end
val _ = check "coalesced prefetch failure preserves original poison and prefix"
  (prefetch_fault ())
val (invalid,_) = attached protect ["a"]
val _ = QueueHooks.bounds:=true
val invalid_result = Exn.capture (#drain_if_pending invalid) ()
val _ = check "coalesced quiet drain validates bounds before returning"
  (case invalid_result of Exn.Exn (Fail "invalid source reader cursor") => true
    | _ => false)
val args = {quietOpen=true,print=print}
val source_args = {quietOpen=true,print=print,protect=protect}
val text = "val _ = List.map String.size [\"a\",\"b\"];\n"
fun real_api legacy cursor = let
  val expected = take legacy
  val pieces = ref ([] : string list)
  val _ = #attach (cursor : HOLSource.source_reader)
    {deliver=sink pieces,work=work}
  val actual = take (#reader cursor)
  val _ = #drain cursor ()
in actual=expected andalso String.concat (rev (!pieces))=expected end
val _ = check "coalesced string factory preserves translated char oracle"
  (real_api (HOLSource.stringToReader args text)
    (HOLSource.stringToCoalescedSourceReader source_args text))
fun source_input () = let val remaining = ref text
  in fn _ => let val s= !remaining in remaining:=""; s end end
val _ = check "coalesced input factory preserves translated char oracle"
  (real_api (HOLSource.inputToReader args "queue" (source_input ()))
    (HOLSource.inputToCoalescedSourceReader source_args "queue"
      (source_input ())))
val path = OS.FileSys.tmpName ()
val out = TextIO.openOut path
val _ = (TextIO.output (out,text); TextIO.closeOut out)
val _ = check "coalesced file factory preserves translated char oracle"
  (real_api (HOLSource.fileToReader args path)
    (HOLSource.fileToCoalescedSourceReader source_args path))
val stream1 = TextIO.openIn path
val stream2 = TextIO.openIn path
val _ = check "coalesced stream factory preserves translated char oracle"
  (real_api (HOLSource.streamToReader args path stream1)
    (HOLSource.streamToCoalescedSourceReader source_args path stream2))
val _ = (TextIO.closeIn stream1; TextIO.closeIn stream2)
val _ = OS.FileSys.remove path
