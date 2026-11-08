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
fun event text = trace := text :: !trace
fun seen label = String.concat (map #2 (List.filter
  (fn (owner,_) => owner=label) (rev (!chunks))))
fun consumed_prefix label text required =
  String.isPrefix required (seen label) andalso
  String.isPrefix (seen label) text
fun namespace (ns : PolyML.NameSpace.nameSpace) = let
  fun visit f x = (namespace_calls:= !namespace_calls+1; f x)
in {
  lookupVal=visit (fn name =>
    (if name="quse_bulk_effect" then (!bulk_lookup) () else ();
     #lookupVal ns name)), enterVal=visit (#enterVal ns),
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
    (if size text > 0 andalso size text <= 4096 then ()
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
val _ = QUse.observer:=SOME (hooks "empty")
val _ = use_file empty
val _ = check "QUse empty source omits chunk delivery"
  (!delivered=0 andalso !begin_calls=1 andalso !end_calls=1)
val _ = remove empty
val _ = reset ()
val text = String.implode (List.tabulate (8193,fn _ => #" ")) ^
           "val _ = quse_bulk_effect ();\n"
val path = source text
val executed = ref false
val compile_write = ref false
val _ = bulk_lookup:=(fn () =>
  (if String.isSubstring "quse_bulk_effect" (seen "full") then ()
   else raise Fail "namespace callback overtook source";
   #enterVal PolyML.globalNameSpace ("quse_bulk_compile_witness",
     valOf (#lookupVal PolyML.globalNameSpace "TRUTH"));
   compile_write:=true))
val _ = bulk_effect:=(fn () =>
  (if consumed_prefix "full" text
        (String.substring (text,0,size text-2)) then executed:=true
   else raise Fail "declaration executed before consumed source delivery"))
val _ = QUse.observer:=SOME (hooks "full")
val _ = use_file path
val _ = check "QUse flushes full chunks and the tail before thunk execution"
  (!executed andalso seen "full"=text andalso !delivered>=3 andalso
   !namespace_calls>0 andalso !end_calls=1)
val _ = check "QUse publishes source before compilation namespace callbacks"
  (!compile_write andalso Option.isSome
    (#lookupVal PolyML.globalNameSpace "quse_bulk_compile_witness"))
val _ = remove path
val _ = reset ()
val inner_text = "val _ = quse_bulk_effect ();\n"
val inner = source inner_text
val outer_text = "val _ = (quse_bulk_switch (); QUse.use \"" ^ inner ^
                 "\"; quse_bulk_effect ());\n"
val outer = source outer_text
val executions = ref 0
val _ = bulk_effect:=(fn () =>
  (if consumed_prefix "outer" outer_text
        (String.substring (outer_text,0,size outer_text-2)) andalso
      consumed_prefix "inner" inner_text
        (String.substring (inner_text,0,size inner_text-2)) then ()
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
   seen "outer"=outer_text andalso seen "inner"=inner_text andalso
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
val _ = reset ()
