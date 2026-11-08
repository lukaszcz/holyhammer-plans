(* ========================================================================== *)
(* FILE          : TheoryReader.sml                                           *)
(* DESCRIPTION   : Read theory data from disk                                 *)
(*                                                                            *)
(* AUTHOR        : Thibault Gauthier, University of Innsbruck                 *)
(* DATE          : 2017                                                       *)
(* ========================================================================== *)

structure TheoryReader :> TheoryReader =
struct

type thm      = Thm.thm;
type term     = Term.term
type hol_type = Type.hol_type

open HolKernel SharingTables RawTheory_dtype RawTheoryReader

fun temp_encoded_update sdata thyname {data,ty} =
    QUse.benchmark_charge (fn () =>
    Theory.LoadableThyData.temp_encoded_update {
      thy = thyname,
      thydataty = ty,
      shared_readmaps = {strings = read_string sdata, terms = read_term sdata},
      data = data
    })


(* Experimental early one-read provenance. Only a trusted heap builder may
   seal the ledger; this is not an authorization API for arbitrary ML code. *)
type import_event = {name:string, hash:string, parents:(string * string) list,
                     digest:string,
                     bindings:(Thm.thm * DB_dtype.thminfo) Symtab.table}
val import_events : import_event list ref = ref []
val import_clean = ref true
val max_import_bytes = 4 * 1024 * 1024
val max_imports = 4096
val max_control_bytes = 16 * 1024 * 1024
val import_control_bytes = ref 0
val import_binding_count = ref 0
fun frame s = Int.toString (size s) ^ ":" ^ s
fun sha text = case TheorySHA256.digest text of
    SOME digest => digest
  | NONE => raise Fail "provenance digest byte limit"
(* Private benchmark counters; exceptions are re-raised unchanged. *)
val benchmark_prepare = ref Time.zeroTime
val benchmark_dictionary = ref Time.zeroTime
val benchmark_database = ref Time.zeroTime
val benchmark_active_reads = ref 0
val benchmark_buffer = ref Time.zeroTime
val benchmark_hashing = ref Time.zeroTime
val benchmark_ledger = ref Time.zeroTime
val benchmark_wrapper = ref Time.zeroTime
val benchmark_bootstrap = ref Time.zeroTime
val benchmark_checkpoint = ref Time.zeroTime
val benchmark_bootclock = ref (NONE : hhPostColdTimer.real_timer option)
val benchmark_boot_finished = ref false
val benchmark_valid = ref true
val benchmark_lock = PolyThread.Mutex.mutex ()
fun benchmark_locked f =
  Thread_Attributes.uninterruptible (fn _ => fn () =>
    let val _ = PolyThread.Mutex.lock benchmark_lock
        val result = Exn.capture f ()
        val _ = PolyThread.Mutex.unlock benchmark_lock
    in Exn.release result end) ()
fun benchmark_begin_bootstrap () = benchmark_locked (fn () =>
  case !benchmark_bootclock of
      NONE => benchmark_bootclock := SOME (hhPostColdTimer.startRealTimer ())
    | SOME _ => (benchmark_valid := false; raise Fail "bootstrap already started"))
fun benchmark_incremental () = benchmark_locked (fn () =>
  {prepare = !benchmark_prepare, buffer = !benchmark_buffer,
   hashing = !benchmark_hashing, ledger = !benchmark_ledger,
   dictionary = !benchmark_dictionary, database = !benchmark_database,
   wrapper = !benchmark_wrapper, bootstrap = !benchmark_bootstrap,
   valid = !benchmark_valid andalso !benchmark_active_reads = 0 andalso
           !benchmark_boot_finished})
fun benchmark_charge cell f =
  Thread_Attributes.uninterruptible (fn restore => fn () =>
    let val clock = hhPostColdTimer.startRealTimer ()
        val result = Exn.capture (restore f) ()
        val elapsed = hhPostColdTimer.checkRealTimer clock
        val _ = benchmark_locked (fn () =>
          (cell := Time.+ (!cell, elapsed);
           case result of Exn.Exn _ => benchmark_valid := false | _ => ()))
    in Exn.release result end) ()
fun benchmark_mask_measure cell f = QUse.benchmark_charge
  (fn () => benchmark_charge cell f)
fun prepare path =
  let
    val f = HFS_NameMunge.toFSfn false BinIO.openIn path
    val result = Exn.capture (fn () => BinIO.inputN (f,max_import_bytes+1)) ()
    val _ = BinIO.closeIn f
    val bytes = Exn.release result
  in if Word8Vector.length bytes > max_import_bytes then
       (* Preserve ordinary imports beyond the authority bound; no later
          seal can authorize this process after the fallback read. *)
       (import_clean := false; (load_raw_thydata {path=path}, ""))
     else let
       val text = benchmark_mask_measure benchmark_buffer
         (fn () => Byte.bytesToString bytes)
       val digest = benchmark_mask_measure benchmark_hashing (fn () => sha text)
       val stream = benchmark_mask_measure benchmark_buffer
         (fn () => TextIO.openString text)
       val parsed = Exn.capture (fn () => HOLsexp.fromStream stream) ()
       val _ = benchmark_mask_measure benchmark_buffer
         (fn () => TextIO.closeIn stream)
       val raw = case RawTheoryReader.decode (Exn.release parsed) of
           SOME r => r | NONE => raise Fail "invalid raw theory"
     in (raw,digest) end
  end
fun event_text ({name,hash,parents,digest,...}:import_event) =
  String.concat (map frame ([name,hash,digest] @
    map (fn (n,h) => frame n ^ frame h) parents))
datatype bootstrap_receipt = BR of
  {digest:string, context:Context.t, serial:IntInf.int,
   events:import_event list}
type graph_entry = {name:string,hash:string,parents:(string * string) list}
type namespace_value = PolyML.NameSpace.Values.value
type heap_checkpoint = {context:Context.t, serial:IntInf.int,
                        restores:IntInf.int, events:import_event list,
                        graph:graph_entry list,
                        theorems:(string * namespace_value) list}
(* Match the theorem-valued top-level bindings used by the learner without
   adding an AI dependency to the baseline heap. The `it` binding is not a
   learner input and changes during normal compiler operation. *)
fun theorem_values () = let
  val values = #allVal PolyML.globalNameSpace ()
  val _ = if length values <= 65536 then () else raise Fail "namespace limit"
  fun theorem (name,value) =
    if name = "it" then false else let
      val chunks = ref []
      val ty = PolyML.NameSpace.Values.typeof value
      val pretty = PolyML.NameSpace.Values.printType (ty,0,NONE)
      val _ = PolyML.prettyPrint (fn x => chunks := x :: !chunks,80) pretty
      val text = String.concat (rev (!chunks))
    in text = "thm" orelse String.isSuffix ".thm" text end
in List.filter theorem values end
fun same_theorem_values ([],[]) = true
  | same_theorem_values ((n,v)::xs,(m,w)::ys) =
      n=m andalso PolyML.pointerEq (v,w) andalso same_theorem_values (xs,ys)
  | same_theorem_values _ = false
val heap_checkpoint : heap_checkpoint option ref = ref NONE
type repl_checkpoint = {context:Context.t, serial:IntInf.int,
                        theorems:(string * namespace_value) list}
val repl_checkpoint : repl_checkpoint option ref = ref NONE
val sealed_receipt : bootstrap_receipt option ref = ref NONE
val interrupt_after_seal = ref false
fun test_interrupt_after_seal () = interrupt_after_seal := true
fun bootstrap_names () = map #name (rev (!import_events))
fun bootstrap_digest (BR {digest,...}) = digest

(* Both the complete graph and each imported binding inventory must still
   match. This is a live process check, not an authentication mechanism. *)
fun imports_current context events =
  let
    fun valid_graph {name,hash,parents} =
      if name = "min" then hash = "" andalso null parents
      else List.exists (fn (e:import_event) =>
        #name e = name andalso #hash e = hash andalso #parents e = parents)
        events
    fun valid_binding (e:import_event) =
      let
        fun same ((owner,name),(th,info)) =
          owner = #name e andalso
          (case Symtab.lookup (#bindings e) name of
             NONE => false
           | SOME (old,oldinfo) =>
               PolyML.pointerEq (th,old) andalso info = oldinfo)
      in case DB.bounded_thy_in context (#name e) of
           NONE => false
         | SOME actual => length actual = Symtab.size (#bindings e) andalso
                          List.all same actual end
  in case Theory.bounded_graph_in context of
       NONE => false
     | SOME graph =>
         let fun occurrences name = length
               (List.filter (fn {name=n,...} => n=name) graph)
         in length graph = length events + 1 andalso
            occurrences "min" = 1 andalso
            List.all (fn (e:import_event) => occurrences (#name e) = 1) events
            andalso List.all valid_graph graph andalso
            List.all valid_binding events end
  end

fun load_thydata_from_dat (r as {thyname,path,hash}) =
  Thread_Attributes.uninterruptible (fn restore_outer => fn () =>
  let val _ = benchmark_locked (fn () =>
        (if !benchmark_active_reads <> 0 then benchmark_valid := false else ();
         benchmark_active_reads := !benchmark_active_reads + 1))
      val outer_clock = hhPostColdTimer.startRealTimer ()
      val work_elapsed = ref Time.zeroTime
      val result = Exn.capture (restore_outer (fn () =>
  Thread_Attributes.uninterruptible (fn restore_attributes => fn () =>
    let
      fun work () =
       let
      open HOLsexp
      val (rawthy as {parents,tables,exports,name=stored_name,...}, digest) =
            benchmark_charge benchmark_prepare (fn () => prepare path)
      fun mungename {thy,hash} = (thy,hash)
      val event_size = benchmark_mask_measure benchmark_ledger (fn () => let
        val event_stub = {name=thyname,hash=hash,digest=digest,
                          parents=map mungename parents,bindings=Symtab.empty}
        val event_size = size (event_text event_stub)
        val _ = if length (!import_events) >= max_imports orelse
                   event_size > max_control_bytes - !import_control_bytes orelse
                   List.exists (fn ({name,...}:import_event) => name=thyname)
                               (!import_events)
                then import_clean := false else ()
        in event_size end)
      val _ = thyname = stored_name orelse
              raise TheoryReader
                    ("reading at " ^ path ^ " for theory " ^ thyname ^
                     " and got theory called " ^ stored_name ^ " instead")
      val _ = Theory.link_parents (thyname, hash) (map mungename parents)
      val {types=new_types,consts=new_consts} = #newsig rawthy
      fun before_types () = Theory.incorporate_types thyname new_types
      fun before_terms tyv =
          Theory.incorporate_consts
            thyname
            (map (fn (n,i) => (n,Vector.sub(tyv,i))) new_consts)
      val share_data =
            dec_sdata {
              before_types = before_types,
              before_terms = before_terms,
              tables = tables,
              exports = exports
            }
    val {theorems = named_thms,...} = export_from_sharing_data share_data

    val thmdict = benchmark_mask_measure benchmark_dictionary (fn () =>
        List.foldl (fn ((n,th,i), D) => Symtab.update (n, (th,i)) D)
                   Symtab.empty
                   named_thms)
    val (binding_count,event) = benchmark_mask_measure benchmark_ledger (fn () => let
      val binding_count = length named_thms
      val _ = if binding_count > 65536 orelse
                     binding_count > 262144 - !import_binding_count
              then import_clean := false else ()
      val event = {name=thyname,hash=hash,digest=digest,
                   parents=map mungename parents,bindings=thmdict}
      in (binding_count,event) end)
    val _ = benchmark_mask_measure benchmark_database
      (fn () => DB.bindl_import thyname named_thms)
    val _ =
        app (temp_encoded_update share_data thyname) (
          force "thydata" (
            Option.map (map (fn (ty,d) => {data=d,ty=ty})) o
            list_decode(pair_decode(string_decode, SOME))
          )
          (#thydata rawthy)
        )
  in
    benchmark_mask_measure benchmark_ledger (fn () =>
      Thread_Attributes.uninterruptible (fn _ => fn () =>
        (if !import_clean then
           (import_events := event :: !import_events;
            import_control_bytes := !import_control_bytes + event_size;
            import_binding_count := !import_binding_count + binding_count)
         else ();
         thmdict)) ())
       end
      val work_clock = hhPostColdTimer.startRealTimer ()
      val result = Exn.capture (restore_attributes work) ()
      val _ = work_elapsed := hhPostColdTimer.checkRealTimer work_clock
    in
      case result of
          Exn.Res value => value
        | Exn.Exn Interrupt => (import_clean := false; raise Interrupt)
        | Exn.Exn e => (import_clean := false;
                        raise TheoryReader ("Exception raised: " ^
                                            General.exnMessage e))
    end) ()
)) ()
      val total = hhPostColdTimer.checkRealTimer outer_clock
      val _ = benchmark_locked (fn () =>
        (benchmark_active_reads := !benchmark_active_reads - 1;
         (case result of Exn.Exn _ => benchmark_valid := false | _ => ());
         if Time.< (total,!work_elapsed) then benchmark_valid := false
         else benchmark_wrapper := Time.+ (!benchmark_wrapper,
                Time.- (total,!work_elapsed))))
  in Exn.release result end) ()

(* Hook for alternative theorem sources. Default is to read from .dat files. *)
val load_thydata_fn :
    ({thyname:string,path:string,hash:string} ->
     (Thm.thm * DB_dtype.thminfo) Symtab.table) ref
    = ref load_thydata_from_dat

val benchmark_elapsed = ref Time.zeroTime
val benchmark_calls = ref 0
fun benchmark_imports () = benchmark_locked (fn () =>
  {elapsed = !benchmark_elapsed, calls = !benchmark_calls})
fun load_thydata args =
  Thread_Attributes.uninterruptible (fn restore => fn () =>
    let val clock = hhPostColdTimer.startRealTimer ()
        val result = Exn.capture (restore (fn () =>
          if PolyML.pointerEq (!load_thydata_fn, load_thydata_from_dat) then
            load_thydata_from_dat args
          else (benchmark_locked (fn () => benchmark_valid := false);
                import_clean := false; (!load_thydata_fn) args))) ()
        val elapsed = hhPostColdTimer.checkRealTimer clock
        val _ = benchmark_locked (fn () =>
          (benchmark_elapsed := Time.+ (!benchmark_elapsed,elapsed);
           benchmark_calls := !benchmark_calls + 1;
           case result of Exn.Exn _ => benchmark_valid := false | _ => ()))
    in Exn.release result end) ()

(* Called only by the trusted buildheap driver after loading its declared
   inputs and before writing the heap. A caller in a running HOL process
   cannot replace its build provenance. Failure disables portable startup. *)
fun record_heap_checkpoint () =
  Thread_Attributes.uninterruptible (fn restore => fn () =>
    let val result = Exn.capture (restore (fn () =>
          benchmark_charge benchmark_checkpoint (fn () =>
  if OS.Process.getEnv "HOL_LEARNING_HEAP_BUILD" <> SOME "1" orelse
     not (case CommandLine.arguments () of "buildheap"::_ => true
          | _ => false)
  then raise Fail "heap checkpoint is reserved for buildheap"
  else let
    val context = Context.snapshot ()
    val serial = Context.mutation_serial ()
    val restores = Context.restore_serial ()
    val events = !import_events
    val graph = Theory.bounded_graph_in context
    val theorems = theorem_values ()
    val ok = !import_clean andalso
      PolyML.pointerEq (!load_thydata_fn, load_thydata_from_dat) andalso
      not (Option.isSome (!sealed_receipt)) andalso
      imports_current context events andalso
      PolyML.pointerEq (context, Context.snapshot ()) andalso
      serial = Context.mutation_serial ()
  in heap_checkpoint :=
       if ok then Option.map (fn entries =>
         {context=context,serial=serial,restores=restores,events=events,
          graph=entries,theorems=theorems}) graph
       else NONE
  end
))) ()
        val _ = benchmark_locked (fn () =>
          case (result,!benchmark_bootclock) of
              (Exn.Res _,SOME clock) =>
                (benchmark_bootstrap := hhPostColdTimer.checkRealTimer clock;
                 benchmark_boot_finished := true)
            | _ => benchmark_valid := false)
    in Exn.release result end) ()

(* The interactive driver calls this once after its trusted standard prelude,
   with user configuration disabled and no command-line objects. *)
fun record_repl_namespace () =
  if OS.Process.getEnv "HOL_LEARNING_STARTUP" <> SOME "1" orelse
     not (List.exists (fn x => x = "--noconfig") (CommandLine.arguments ()))
     orelse Option.isSome (!repl_checkpoint) then
    raise Fail "untrusted REPL bootstrap"
  else case !heap_checkpoint of
      NONE => ()
    | SOME {context=heap,serial,restores,events,graph,...} => let
        val current = Context.snapshot ()
        val stamp = Context.mutation_serial ()
        (* The standard trusted prelude sets only the current-theory field
           from NONE to scratch. All signatures and session slots must stay
           pointer-identical, and no restore may occur. *)
        val prelude =
          (PolyML.pointerEq (heap,current) andalso serial = stamp) orelse
          (Context.current_thy heap = NONE andalso
           Context.current_thy current = SOME "scratch" andalso
           Context.differences heap current = ["current theory"])
      in if prelude andalso restores = Context.restore_serial () andalso
           PolyML.pointerEq (events,!import_events) andalso
           Theory.bounded_graph_in current = SOME graph andalso
           imports_current current events andalso
           PolyML.pointerEq (current,Context.snapshot ()) andalso
           stamp = Context.mutation_serial ()
        then repl_checkpoint := SOME {context=current,serial=stamp,
                                      theorems=theorem_values ()} else () end

fun bootstrap_fresh (BR {context,serial,events,...}) =
  !import_clean andalso PolyML.pointerEq (!import_events,events) andalso
  PolyML.pointerEq (!load_thydata_fn,load_thydata_from_dat) andalso
  serial=Context.mutation_serial () andalso
  PolyML.pointerEq (context, Context.snapshot ())

(* A trusted builder seals before arbitrary code or unobserved mutation.
   Repeating an interrupted handoff returns only the same fresh receipt. *)
fun bootstrap_seal expected =
  (case !sealed_receipt of
     SOME (receipt as BR {events,...}) =>
       if map #name (rev events) = expected andalso bootstrap_fresh receipt
       then SOME receipt else NONE
   | NONE => let
    val context = Context.snapshot ()
    val serial = Context.mutation_serial ()
    val events = !import_events
    val ordered = rev events
    fun valid ({name,hash,parents,...}:import_event) =
      Theory.hash_in context name = hash andalso
      Theory.parents_in context name = map #1 parents andalso
      List.all (fn (p,h) => Theory.hash_in context p = h andalso
        (p="min" orelse List.exists
          (fn ({name,hash,...}:import_event) => name=p andalso hash=h)
          events)) parents
    val ok = !import_clean andalso
      PolyML.pointerEq (!load_thydata_fn,load_thydata_from_dat) andalso
      map #name ordered = expected andalso List.all valid ordered andalso
      imports_current context ordered andalso
      PolyML.pointerEq (context, Context.snapshot ()) andalso
      serial = Context.mutation_serial ()
  in if ok then
       let val digest = sha (String.concat (map (frame o event_text) ordered))
           val receipt = BR {digest=digest,context=context,serial=serial,
                             events=events}
       in Thread_Attributes.uninterruptible (fn _ => fn () =>
            if Option.isSome (!sealed_receipt) orelse
               not (bootstrap_fresh receipt) then NONE
            else (sealed_receipt := SOME receipt;
                  if !interrupt_after_seal then
                    (interrupt_after_seal := false; raise Interrupt)
                  else SOME receipt)) () end
     else NONE end)
  handle Interrupt => raise Interrupt | _ => NONE

(* The immutable build checkpoint supplies the initial import order. No
   ambient theory or DB mutation is accepted before observation starts. *)
fun bootstrap_heap_status () =
  case !heap_checkpoint of
      NONE => "no trusted heap checkpoint"
    | SOME {context=heap,serial=stamp,events,graph,theorems,...} => let
        val expected = case CommandLine.arguments () of
            "repl"::_ => !repl_checkpoint
          | _ => SOME {context=heap,serial=stamp,theorems=theorems}
      in case expected of NONE => "trusted REPL namespace unavailable"
       | SOME {context,serial,theorems} =>
         if not (PolyML.pointerEq (context,Context.snapshot ())) then
           "context changed since startup: " ^
             String.concatWith "," (Context.differences context
               (Context.snapshot ()))
         else if serial <> Context.mutation_serial () then
           "context mutated since startup"
         else if not (PolyML.pointerEq (events,!import_events)) then
           "imports changed before observation"
         else if Theory.bounded_graph_in context <> SOME graph then
           "theory graph changed since heap checkpoint"
         else if not (same_theorem_values (theorems,theorem_values ())) then
           "theorem namespace changed before observation"
         else if not (imports_current context events) then
           "heap imports no longer match their bindings"
         else "ready"
      end
  handle Interrupt => raise Interrupt | _ => "bootstrap check failed"

fun bootstrap_from_heap () =
  if bootstrap_heap_status () <> "ready" then NONE else
  case !heap_checkpoint of
      NONE => NONE
    | SOME {events,...} => bootstrap_seal (map #name (rev events))
  handle Interrupt => raise Interrupt | _ => NONE

(* An observed default-reader import may extend, but never replace, the
   trusted initial ledger. The live graph and every imported binding are
   checked against the entire current ledger. *)
fun extends_checkpoint saved current =
  if PolyML.pointerEq (saved,current) then true else
  case current of [] => false | _::rest => extends_checkpoint saved rest
fun bootstrap_lineage (BR {events,...}) =
  let val context = Context.snapshot ()
      val serial = Context.mutation_serial ()
      val current = !import_events
  in if !import_clean andalso extends_checkpoint events current andalso
        PolyML.pointerEq (!load_thydata_fn,load_thydata_from_dat) andalso
        imports_current context current andalso
        PolyML.pointerEq (context,Context.snapshot ()) andalso
        serial = Context.mutation_serial ()
     then SOME (sha (String.concat
       (map (frame o event_text) (rev current)))) else NONE end
  handle Interrupt => raise Interrupt | _ => NONE
fun bootstrap_current receipt = Option.isSome (bootstrap_lineage receipt)

end;  (* TheoryReader *)
