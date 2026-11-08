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
(* Exercise the real QUse compiler boundary with a captured mock observer. *)
open HolKernel boolLib testutils
fun check name b = (tprint name; if b then OK () else die name)
exception BulkStop
exception BulkCleanup
val bulk_effect : (unit -> unit) ref = ref (fn () => ())
fun quse_bulk_effect () = (!bulk_effect) ()
val bulk_switch : (unit -> unit) ref = ref (fn () => ())
fun quse_bulk_switch () = (!bulk_switch) ()
val bulk_lookup : (unit -> unit) ref = ref (fn () => ())
val opened = ref false
val chunks : (string * string) list ref = ref []
val trace : string list ref = ref []
val delivered = ref 0
val namespace_calls = ref 0
val begin_calls = ref 0
val end_calls = ref 0
val violations = ref 0
val end_error = ref NONE : exn option ref
val chunk_error = ref NONE : exn option ref
val finish_error = ref NONE : exn option ref
val violation_effect : (unit -> unit) ref = ref (fn () => ())
val command_error = ref NONE : exn option ref
val lookup_error = ref NONE : exn option ref
val enter_error = ref NONE : exn option ref
val namespace_failed = ref false
val callbacks_after_failure = ref 0
fun callback_attempt () = if !namespace_failed then
  callbacks_after_failure:= !callbacks_after_failure+1 else ()
fun namespace_failure exn = (namespace_failed:=true; raise exn)
fun event text = trace := text :: !trace
fun seen label = String.concat (map #2 (List.filter
  (fn (owner,_) => owner=label) (rev (!chunks))))
fun consumed_prefix label text required =
  String.isPrefix required (seen label) andalso
  String.isPrefix (seen label) text
(* QUse observes HOLSource's translated character stream, not physical file
   bytes. In particular, even an empty file produces a final newline. *)
fun reader_text path = let
  val {read,...} = HOLSource.fileToReader {quietOpen=true,print=print} path
  fun take acc = case read () of NONE => String.implode (rev acc)
    | SOME c => take (c::acc)
in take [] end
fun before_eof_whitespace text = let
  fun stop n = if n>0 andalso Char.isSpace (String.sub (text,n-1))
               then stop (n-1) else n
in String.substring (text,0,stop (size text)) end
fun namespace (ns : PolyML.NameSpace.nameSpace) = let
  fun visit f x =
    (callback_attempt (); namespace_calls:= !namespace_calls+1; f x)
in {
  lookupVal=visit (fn name =>
    (if name="quse_bulk_effect" then
       (case !lookup_error of SOME exn => namespace_failure exn
         | NONE => (!bulk_lookup) ()) else ();
     #lookupVal ns name)),
  enterVal=visit (fn pair as (name,_) =>
    (if String.isPrefix "quse_bulk_fault_" name then
       (case !enter_error of SOME exn => namespace_failure exn | NONE => ())
     else (); #enterVal ns pair)),
  allVal=visit (#allVal ns), lookupType=visit (#lookupType ns),
  enterType=visit (#enterType ns), allType=visit (#allType ns),
  lookupFix=visit (#lookupFix ns), enterFix=visit (#enterFix ns),
  allFix=visit (#allFix ns), lookupStruct=visit (#lookupStruct ns),
  enterStruct=visit (#enterStruct ns), allStruct=visit (#allStruct ns),
  lookupSig=visit (#lookupSig ns), enterSig=visit (#enterSig ns),
  allSig=visit (#allSig ns), lookupFunct=visit (#lookupFunct ns),
  enterFunct=visit (#enterFunct ns), allFunct=visit (#allFunct ns)
} : PolyML.NameSpace.nameSpace end
fun hooks label : QUse.observer = {
  namespace=namespace PolyML.globalNameSpace,
  command_open=fn () => (case !command_error of NONE => !opened
    | SOME exn => raise exn),
  begin_command=fn () => (opened:=true; begin_calls:= !begin_calls+1),
  end_command=fn error =>
    (opened:=false; end_calls:= !end_calls+1; end_error:=error;
     event (label ^ ":finish");
     case !finish_error of NONE => () | SOME exn => raise exn),
  boundary=fn text => event (label ^ ":" ^ text),
  read_chunk=fn text =>
    (callback_attempt ();
     if size text > 0 andalso size text <= 4096 then ()
     else raise Fail "invalid source chunk size";
     delivered:= !delivered+1; chunks:=(label,text) :: !chunks;
     event (label ^ ":chunk");
     case !chunk_error of NONE => () | SOME exn => raise exn),
  violation=fn () =>
    (violations:= !violations+1; event (label ^ ":violation");
     (!violation_effect) ())}
fun reset () =
  (QUse.observer:=NONE; opened:=false; chunks:=[]; trace:=[];
   delivered:=0; namespace_calls:=0; begin_calls:=0; end_calls:=0;
   violations:=0; end_error:=NONE; chunk_error:=NONE; finish_error:=NONE;
   command_error:=NONE;
   lookup_error:=NONE; enter_error:=NONE; namespace_failed:=false;
   callbacks_after_failure:=0;
   violation_effect:=(fn () => ());
   bulk_effect:=(fn () => ()); bulk_switch:=(fn () => ());
   bulk_lookup:=(fn () => ()))
fun source text = let
  val path=OS.FileSys.tmpName ()
  val out=TextIO.openOut path
  val _=TextIO.output (out,text)
  val _=TextIO.closeOut out
in path end
fun use_file path = QUse.prim_use {quietOpen=true} path
fun remove path = OS.FileSys.remove path
val _ = reset ()
val empty = source ""
val empty_reader = reader_text empty
val _ = QUse.observer:=SOME (hooks "empty")
val _ = use_file empty
val _ = check "QUse physical empty file preserves the character-reader stream"
  (seen "empty"=empty_reader andalso !begin_calls=1 andalso !end_calls=1
   andalso List.all (fn (_,text) => size text>0) (!chunks))
val _ = remove empty
val _ = reset ()
val text = "val _ = (ignore \"" ^
  String.implode (List.tabulate (8193,fn _ => #"x")) ^
  "\"; quse_bulk_effect ());\n"
val path = source text
val translated = reader_text path
val executed = ref false
val compile_write = ref false
val _ = bulk_lookup:=(fn () =>
  (if String.isSubstring "quse_bulk_effect" (seen "full") then ()
   else raise Fail "namespace callback overtook source";
   #enterVal PolyML.globalNameSpace ("quse_bulk_compile_witness",
     valOf (#lookupVal PolyML.globalNameSpace "TRUTH"));
   compile_write:=true))
val _ = bulk_effect:=(fn () =>
  (if consumed_prefix "full" translated (before_eof_whitespace translated)
   then executed:=true
   else raise Fail "declaration executed before consumed source delivery"))
val _ = QUse.observer:=SOME (hooks "full")
val _ = use_file path
val _ = check "QUse flushes full chunks and the tail before thunk execution"
  (!executed andalso seen "full"=translated andalso !delivered>=3 andalso
   List.exists (fn (_,text) => size text=4096) (!chunks) andalso
   !namespace_calls>0 andalso !end_calls=1)
val _ = check "QUse publishes source before compilation namespace callbacks"
  (!compile_write andalso Option.isSome
    (#lookupVal PolyML.globalNameSpace "quse_bulk_compile_witness"))
val _ = remove path
val _ = reset ()
val inner_text = "val _ = quse_bulk_effect ();\n"
val inner = source inner_text
val inner_translated = reader_text inner
val outer_text = "val _ = (quse_bulk_switch (); QUse.use \"" ^ inner ^
                 "\"; quse_bulk_effect ());\n"
val outer = source outer_text
val outer_translated = reader_text outer
val executions = ref 0
val _ = bulk_effect:=(fn () =>
  (if consumed_prefix "outer" outer_translated
        (before_eof_whitespace outer_translated) andalso
      consumed_prefix "inner" inner_translated
        (before_eof_whitespace inner_translated) then ()
   else raise Fail "nested file overtook parent source";
   executions:= !executions+1))
val _ = bulk_switch:=(fn () => QUse.observer:=SOME (hooks "inner"))
val _ = QUse.observer:=SOME (hooks "outer")
val _ = use_file outer
val ordered = rev (!trace)
fun position text = let
  fun find _ [] = raise Fail ("missing trace item: " ^ text)
    | find n (x::xs) = if x=text then n else find (n+1) xs
in find 0 ordered end
val _ = check "QUse nested uses preserve source order and captured bundles"
  (!executions=2 andalso !begin_calls=1 andalso !end_calls=1 andalso
   seen "outer"=outer_translated andalso
   seen "inner"=inner_translated andalso
   position "outer:chunk" < position ("inner:QUse.begin:" ^ inner) andalso
   position ("inner:QUse.end:" ^ inner) <
     position ("outer:QUse.end:" ^ outer) andalso
   List.last ordered="outer:finish")
val _ = (remove inner; remove outer)
fun failing_chunk cause = let
  val _ = reset ()
  val path = source "val quse_bulk_never_written = 17;\n"
  val _ = chunk_error:=SOME cause
  val _ = finish_error:=SOME BulkCleanup
  val _ = QUse.observer:=SOME (hooks "failure")
  val result = Exn.capture use_file path
  val _ = remove path
  val same = case (cause,result) of
      (BulkStop,Exn.Exn BulkStop) => true
    | (Interrupt,Exn.Exn Interrupt) => true
    | _ => false
in same andalso !delivered=1 andalso !violations=1 andalso !end_calls=1
   andalso Option.isSome (!end_error) andalso
   not (Option.isSome (#lookupVal PolyML.globalNameSpace
                       "quse_bulk_never_written")) end
val _ = check "QUse failing chunk is consumed once and prevents namespace write"
  (failing_chunk BulkStop)
val _ = check "QUse Interrupt survives secondary observer cleanup failures"
  (failing_chunk Interrupt)
val _ = reset ()
val invalid = source "val _ = quse_bulk_effect ();\n"
val _ = bulk_effect:=(fn () => raise BulkStop)
val _ = finish_error:=SOME BulkCleanup
val _ = QUse.observer:=SOME (hooks "parse-failure")
val result = Exn.capture use_file invalid
val _ = remove invalid
val _ = check "QUse body failure owns failing observer cleanup"
  ((case result of Exn.Exn BulkStop => true | _ => false)
   andalso !delivered>=1 andalso !end_calls=1 andalso
   !violations=1 andalso Option.isSome (!end_error))
val _ = reset ()
fun missing_file operation = let
  val _ = reset ()
  val path = OS.FileSys.tmpName ()
  val _ = (OS.FileSys.remove path handle OS.SysErr _ => ())
  val _ = QUse.observer:=SOME (hooks "original")
  val _ = violation_effect:=(fn () =>
    (QUse.observer:=SOME (hooks "replacement"); raise BulkCleanup))
  val result = Exn.capture operation path
in (case result of Exn.Exn (IO.Io _) => true
      | Exn.Exn (OS.SysErr _) => true | _ => false) andalso
   !violations=1 andalso !begin_calls=0 andalso !end_calls=0 andalso
   rev (!trace)=["original:violation"] end
val _ = check "QUse open failure keeps original hooks and exception"
  (missing_file use_file)
val _ = check "QUse.useScript open failure reports one captured violation"
  (missing_file QUse.useScript)
fun swapped_body operation = let
  val _ = reset ()
  val path = source
    "val _ = (quse_bulk_switch (); raise BulkStop);\n"
  val _ = bulk_switch:=(fn () =>
    (QUse.observer:=SOME (hooks "replacement");
     finish_error:=SOME BulkCleanup))
  val _ = QUse.observer:=SOME (hooks "original")
  val result = Exn.capture operation path
  val _ = remove path
in (case result of Exn.Exn BulkStop => true | _ => false) andalso
   !violations=1 andalso !begin_calls=1 andalso !end_calls=1 andalso
   Option.isSome (!end_error) andalso
   not (List.exists (String.isPrefix "replacement:") (!trace)) end
val _ = check "QUse body failure never reports to a replacement bundle"
  (swapped_body use_file)
val _ = check "QUse.useScript body failure keeps one original-bundle abort"
  (swapped_body QUse.useScript)
fun early_failure cause = let
  val _ = reset ()
  val path = source "val quse_bulk_early_never_written = 23;\n"
  val _ = command_error:=SOME cause
  val _ = QUse.observer:=SOME (hooks "original")
  val _ = violation_effect:=(fn () =>
    (QUse.observer:=SOME (hooks "replacement"); raise BulkCleanup))
  val result = Exn.capture use_file path
  val _ = remove path
  val same = case (cause,result) of
      (BulkStop,Exn.Exn BulkStop) => true
    | (Interrupt,Exn.Exn Interrupt) => true
    | _ => false
in same andalso !violations=1 andalso !begin_calls=0 andalso !end_calls=0
   andalso !delivered=0 andalso rev (!trace)=["original:violation"]
   andalso not (Option.isSome (#lookupVal PolyML.globalNameSpace
     "quse_bulk_early_never_written")) end
val _ = check "QUse early command_open failure reports one captured violation"
  (early_failure BulkStop)
val _ = check "QUse early command_open Interrupt owns failing violation cleanup"
  (early_failure Interrupt)
fun failing_namespace entering cause = let
  val _ = reset ()
  val text = if entering then
    "val quse_bulk_fault_first = 17 and quse_bulk_fault_later = 19;\n"
    else "val quse_bulk_fault_lookup = quse_bulk_effect ();\n"
  val path = source text
  val translated = reader_text path
  val _ = if entering then enter_error:=SOME cause
          else lookup_error:=SOME cause
  val _ = finish_error:=SOME BulkCleanup
  val _ = QUse.observer:=SOME (hooks "namespace-failure")
  val result = Exn.capture use_file path
  val _ = remove path
  val same = case (cause,result) of
      (BulkStop,Exn.Exn BulkStop) => true
    | (Interrupt,Exn.Exn Interrupt) => true
    | _ => false
  fun absent name =
    not (Option.isSome (#lookupVal PolyML.globalNameSpace name))
(* Namespace entry follows compiler completion and its full prefix drain.
   A later entry therefore reaches the quiet conditional path; the latched
   raw_callback guard must still suppress every later callback and write. *)
in same andalso !namespace_failed andalso !callbacks_after_failure=0
   andalso (not entering orelse consumed_prefix "namespace-failure"
     translated (before_eof_whitespace translated))
   andalso !violations=1 andalso !end_calls=1
   andalso Option.isSome (!end_error)
   andalso List.all absent ["quse_bulk_fault_first","quse_bulk_fault_later",
                           "quse_bulk_fault_lookup"] end
val _ = check "QUse real compiler lookup failure retains \
             \original callback cause"
  (failing_namespace false BulkStop)
val _ = check "QUse real compiler lookup Interrupt survives secondary cleanup"
  (failing_namespace false Interrupt)
val _ = check "QUse multi-binding enter failure blocks \
             \later callbacks and writes"
  (failing_namespace true BulkStop)
val _ = check "QUse multi-binding enter Interrupt retains \
             \cause and blocks writes"
  (failing_namespace true Interrupt)
val _ = reset ()

(* Explicit policy tests use private source bookkeeping and global queries. *)
fun policy_reset () =
  (QUse.install_observer {hooks=NONE,policy=QUse.Eager}; reset ())
fun policy_hooks label action : QUse.observer = let
  val h = hooks label
in {namespace=PolyML.globalNameSpace,command_open= #command_open h,
    begin_command= #begin_command h,end_command= #end_command h,
    boundary= #boundary h,
    read_chunk=fn text => (#read_chunk h text; action text),
    violation= #violation h} end
fun install_policy h policy =
  QUse.install_observer {hooks=SOME h,policy=policy}
fun policy_run path = let val result = Exn.capture use_file path
  val _ = remove path
in result end
fun succeeded (Exn.Res ()) = true | succeeded _ = false
val policy_text = "val _ = ignore (" ^ String.concat
  (List.tabulate (64,fn _ => "String.size \"x\" + ")) ^ "0);\n"
fun policy_transcript policy = let
  val _ = policy_reset ()
  val path = source policy_text
  val translated = reader_text path
  val h = policy_hooks "policy" (fn _ => ())
  val _ = install_policy h policy
  val result = policy_run path
  val parts = map #2 (rev (!chunks))
in (succeeded result andalso seen "policy"=translated andalso
      !end_calls=1 andalso !violations=0,parts) end
val eager_policy = policy_transcript QUse.Eager
val deferred_policy = policy_transcript QUse.DeferPureQueries
val _ = print ("POLICY-DELIVERIES eager=" ^
  Int.toString (length (#2 eager_policy)) ^ " deferred=" ^
  Int.toString (length (#2 deferred_policy)) ^ "\n")
val _ = check "deferred queries preserve exact source with fewer deliveries"
  (#1 eager_policy andalso #1 deferred_policy andalso
   String.concat (#2 eager_policy)=String.concat (#2 deferred_policy) andalso
   length (#2 deferred_policy)<length (#2 eager_policy))

(* This unregistered observer intentionally changes a global lookup result.
   Global query aliases alone must never authorize deferred notifications. *)
fun policy_mutation target prepare = let
  val _ = policy_reset ()
  val injected = ref false
  val executed = ref false
  val _ = if Option.isSome
    (#lookupVal PolyML.globalNameSpace target) then
      raise Fail "policy mutation target already exists" else ()
  val text = "val _ = " ^ target ^ " ();\n"
  val path = source text
  val _ = bulk_effect:=(fn () => executed:=true)
  val value = valOf (#lookupVal PolyML.globalNameSpace "quse_bulk_effect")
  fun action text = if !injected then () else
    if String.isSubstring target (seen "mutation") then
      (#enterVal PolyML.globalNameSpace (target,value); injected:=true) else ()
  val h = policy_hooks "mutation" action
  val _ = prepare h
  val result = policy_run path
in succeeded result andalso !injected andalso !executed end
val _ = check "unregistered global query aliases retain eager notifications"
  (policy_mutation "quse_policy_unregistered"
    (fn h => QUse.observer:=SOME h))
val _ = check "explicit Eager preserves source-dependent lookup effects"
  (policy_mutation "quse_policy_explicit_eager"
    (fn h => install_policy h QUse.Eager))
val _ = check "supplied and other bundles never inherit deferred permission"
  (policy_mutation "quse_policy_supplied_bundle" (fn h =>
    (install_policy h QUse.DeferPureQueries; QUse.observer:=SOME h))
   andalso policy_mutation "quse_policy_other_bundle" (fn h =>
    (install_policy (policy_hooks "owner" (fn _ => ()))
       QUse.DeferPureQueries; QUse.observer:=SOME h)))

fun policy_revocation name clear = let
  val _ = policy_reset ()
  val armed = ref false
  val injected = ref false
  val executed = ref false
  val value = valOf (#lookupVal PolyML.globalNameSpace "quse_bulk_effect")
  val _ = bulk_effect:=(fn () => executed:=true)
  fun action _ =
    if not (!armed) orelse !injected then ()
    else if String.isSubstring name (seen "revoked") then
      (#enterVal PolyML.globalNameSpace (name,value); injected:=true) else ()
  val h = policy_hooks "revoked" action
  val _ = install_policy h QUse.DeferPureQueries
  val installed = valOf (!QUse.observer)
  val _ = clear installed
  (* The source-dependent action is enabled only after permission is gone. *)
  val _ = armed:=true
  val _ = QUse.observer:=SOME installed
  val result = policy_run (source ("val _ = " ^ name ^ " ();\n"))
in succeeded result andalso !injected andalso !executed end
val _ = check "explicit Eager immediately revokes the same live bundle"
  (policy_revocation "quse_policy_same_eager"
    (fn h => install_policy h QUse.Eager))
val _ = check "explicit clear immediately revokes an exact live bundle"
  (policy_revocation "quse_policy_cleared" (fn _ =>
    QUse.install_observer {hooks=NONE,policy=QUse.Eager}))
val _ = check "observed NONE revokes an exact live bundle registration"
  (policy_revocation "quse_policy_seen_none" (fn _ =>
    (QUse.observer:=NONE;
     if succeeded (policy_run (source "val _ = ();\n")) then ()
     else raise Fail "unobserved control failed")))
val _ = check "observed other bundle revokes the old registration"
  (policy_revocation "quse_policy_seen_other" (fn _ =>
    (QUse.observer:=SOME (policy_hooks "other" (fn _ => ()));
     if succeeded (policy_run (source "val _ = ();\n")) then ()
     else raise Fail "other bundle control failed")))

val _ = policy_reset ()
val aba_hooks = policy_hooks "aba" (fn _ => ())
val _ = install_policy aba_hooks QUse.DeferPureQueries
val aba_installed = valOf (!QUse.observer)
val _ = QUse.observer:=NONE
val _ = QUse.observer:=SOME aba_installed
val aba_path = source policy_text
val aba_result = policy_run aba_path
val aba_parts = map #2 (rev (!chunks))
val _ = check "unobserved exact-bundle ABA retains explicit permission"
  (succeeded aba_result andalso aba_parts= #2 deferred_policy)

val _ = policy_reset ()
val nested_policy_entered = ref false
val _ = bulk_effect:=(fn () => nested_policy_entered:=true)
val nested_target = "quse_policy_nested_target"
val nested_value = valOf
  (#lookupVal PolyML.globalNameSpace "quse_bulk_effect")
fun nested_source _ =
  if String.isSubstring nested_target (seen "nested-eager") then
    #enterVal PolyML.globalNameSpace (nested_target,nested_value) else ()
val nested_policy_hooks = policy_hooks "nested-eager" nested_source
val nested_policy_path = source ("val _ = " ^ nested_target ^ " ();\n")
val outer_policy_path = source
  ("val _ = (quse_bulk_switch (); QUse.use \"" ^ nested_policy_path ^
   "\");\n")
val _ = bulk_switch:=(fn () => QUse.observer:=SOME nested_policy_hooks)
val _ = install_policy (policy_hooks "outer-defer" (fn _ => ()))
  QUse.DeferPureQueries
val nested_policy_result = policy_run outer_policy_path
val _ = remove nested_policy_path
val _ = check "nested swapped bundle keeps eager policy and captured aborts"
  (succeeded nested_policy_result andalso !nested_policy_entered
   andalso !end_calls=1 andalso List.last (rev (!trace))="outer-defer:finish")

fun deferred_failure cause = let
  val _ = policy_reset ()
  val path = source "val quse_policy_never_written = 17;\n"
  val _ = chunk_error:=SOME cause
  val _ = finish_error:=SOME BulkCleanup
  val _ = install_policy (policy_hooks "deferred-fault" (fn _ => ()))
    QUse.DeferPureQueries
  val result = policy_run path
  val _ = (chunk_error:=NONE; finish_error:=NONE; chunks:=[])
  val successor_path = source "val _ = ();\n"
  val successor_text = reader_text successor_path
  val successor = policy_run successor_path
  val recovered = succeeded successor andalso
    seen "deferred-fault"=successor_text
  val same = case (cause,result) of
      (BulkStop,Exn.Exn BulkStop) => true
    | (Interrupt,Exn.Exn Interrupt) => true
    | _ => false
in same andalso recovered andalso !end_calls=2 andalso !violations=1
   andalso not (Option.isSome (#lookupVal PolyML.globalNameSpace
     "quse_policy_never_written")) end
val _ = check "deferred notification failure blocks declaration execution"
  (deferred_failure BulkStop)
val _ = check "deferred Interrupt retains first cause over cleanup failure"
  (deferred_failure Interrupt)

val _ = policy_reset ()
val static_path = source "val _ = quse_policy_missing_static_name;\n"
val _ = finish_error:=SOME BulkCleanup
val _ = install_policy (policy_hooks "static" (fn _ => ()))
  QUse.DeferPureQueries
val static_result = policy_run static_path
val _ = check "deferred StaticErrors owns failing cleanup and one abort"
  ((case static_result of Exn.Exn (Fail "Static Errors") => true | _ => false)
   andalso !end_calls=1 andalso !violations=1 andalso
   String.isSubstring "quse_policy_missing_static_name" (seen "static"))
val _ = policy_reset ()
val body_path = source "val _ = quse_bulk_effect ();\n"
val _ = bulk_effect:=(fn () => raise BulkStop)
val _ = finish_error:=SOME BulkCleanup
val _ = install_policy (policy_hooks "body" (fn _ => ()))
  QUse.DeferPureQueries
val body_result = policy_run body_path
val _ = check "deferred body error remains primary over cleanup failure"
  ((case body_result of Exn.Exn BulkStop => true | _ => false)
   andalso !end_calls=1 andalso !violations=1)

fun weak_policy_owner () = let
  val sentinel = ref ()
  val h = policy_hooks "weak" (fn _ => Weak.touch sentinel)
  val _ = install_policy h QUse.DeferPureQueries
  val _ = QUse.observer:=NONE
in Weak.weak (SOME sentinel) end
val weak_policy_sentinel = weak_policy_owner ()
val _ = PolyML.fullGC ()
val _ = PolyML.fullGC ()
val _ = check "policy registration never strongly retains a cleared bundle"
  (not (Option.isSome (!weak_policy_sentinel)))
val _ = policy_reset ()
(* A live installed generated bundle must retain its weak token across GC. *)
val _ = policy_reset ()
val live_gc_hooks = policy_hooks "live-gc" (fn _ => ())
val _ = install_policy live_gc_hooks QUse.DeferPureQueries
val live_gc_installed = valOf (!QUse.observer)
val _ = PolyML.fullGC ()
val _ = PolyML.fullGC ()
val live_gc_result = policy_run (source policy_text)
val live_gc_parts = map #2 (rev (!chunks))
val _ = check "installed deferred bundle retains authorization across fullGC"
  (succeeded live_gc_result andalso
   PolyML.pointerEq (live_gc_installed,valOf (!QUse.observer)) andalso
   live_gc_parts= #2 deferred_policy)
val _ = policy_reset ()
val barrier_path = source "val quse_deferred_barrier = 19;\n"
val barrier_text = reader_text barrier_path
val barrier_entered = ref false
val barrier_h = policy_hooks "barrier" (fn _ => ())
val barrier_ns = PolyML.globalNameSpace
val barrier_hooks : QUse.observer =
  {command_open= #command_open barrier_h,
   begin_command= #begin_command barrier_h,
   end_command= #end_command barrier_h,boundary= #boundary barrier_h,
   read_chunk= #read_chunk barrier_h,violation= #violation barrier_h,
   namespace={lookupVal= #lookupVal barrier_ns,
     enterVal=fn pair as (name,_) =>
       (if name="quse_deferred_barrier" then
          barrier_entered:=consumed_prefix "barrier" barrier_text
            (before_eof_whitespace barrier_text) else ();
        #enterVal barrier_ns pair),
     allVal= #allVal barrier_ns,lookupType= #lookupType barrier_ns,
     enterType= #enterType barrier_ns,allType= #allType barrier_ns,
     lookupFix= #lookupFix barrier_ns,enterFix= #enterFix barrier_ns,
     allFix= #allFix barrier_ns,lookupStruct= #lookupStruct barrier_ns,
     enterStruct= #enterStruct barrier_ns,allStruct= #allStruct barrier_ns,
     lookupSig= #lookupSig barrier_ns,enterSig= #enterSig barrier_ns,
     allSig= #allSig barrier_ns,lookupFunct= #lookupFunct barrier_ns,
     enterFunct= #enterFunct barrier_ns,allFunct= #allFunct barrier_ns}}
val _ = install_policy barrier_hooks QUse.DeferPureQueries
val barrier_result = policy_run barrier_path
val _ = check "deferred mutations flush queued source before namespace writes"
  (succeeded barrier_result andalso !barrier_entered andalso
   seen "barrier"=barrier_text andalso !end_calls=1)
val _ = policy_reset ()
val evaluation_path = source "val _ = quse_bulk_effect ();\n"
val evaluation_text = reader_text evaluation_path
val evaluated = ref false
val _ = bulk_effect:=(fn () =>
  evaluated:=consumed_prefix "evaluation" evaluation_text
    (before_eof_whitespace evaluation_text))
val _ = install_policy (policy_hooks "evaluation" (fn _ => ()))
  QUse.DeferPureQueries
val evaluation_result = policy_run evaluation_path
val _ = check "deferred compiler return flushes queued source \
             \before evaluation"
  (succeeded evaluation_result andalso !evaluated andalso
   seen "evaluation"=evaluation_text andalso !end_calls=1)
val _ = policy_reset ()
