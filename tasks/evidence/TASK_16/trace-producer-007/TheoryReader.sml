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
    Theory.LoadableThyData.temp_encoded_update {
      thy = thyname,
      thydataty = ty,
      shared_readmaps = {strings = read_string sdata, terms = read_term sdata},
      data = data
    }


(* Experimental early one-read provenance. Only a trusted heap builder may
   seal the ledger; this is not an authorization API for arbitrary ML code. *)
type import_event = {name:string, hash:string, parents:(string * string) list,
                     digest:string}
val import_events : import_event list ref = ref []
val measure_files = ref 0
val measure_bytes = ref (0:IntInf.int)
val measure_read = ref (0:IntInf.int)
val measure_hash = ref (0:IntInf.int)
val measure_decode = ref (0:IntInf.int)
val measure_seal = ref (0:IntInf.int)
val measure_seal_hash = ref (0:IntInf.int)
val measure_current_calls = ref 0
val measure_current = ref (0:IntInf.int)
fun measured total work = let
  val timer=Timer.startRealTimer ()
  val result=Exn.capture work ()
  val elapsed=Time.toMicroseconds (Timer.checkRealTimer timer)
  val _ = total:= !total+elapsed
in Exn.release result end
fun witness_stats () =
  {files= !measure_files,bytes= !measure_bytes,read_us= !measure_read,
   hash_us= !measure_hash,decode_us= !measure_decode,seal_us= !measure_seal,
   seal_hash_us= !measure_seal_hash,current_calls= !measure_current_calls,
   current_us= !measure_current}
val import_clean = ref true
val import_sealed = ref false
val max_import_bytes = 4 * 1024 * 1024
val max_imports = 4096
val max_control_bytes = 16 * 1024 * 1024
val import_control_bytes = ref 0
fun frame s = Int.toString (size s) ^ ":" ^ s
fun sha text =
  let
    val lib = Foreign.loadLibrary "libcrypto.so.3"
    val call = Foreign.buildCall3
      (Foreign.getSymbol lib "SHA256",
       (Foreign.cString, Foreign.cLong, Foreign.cPointer), Foreign.cPointer)
    val out = Foreign.Memory.malloc 0w32
    fun calc () =
      let
        val result = call (text, size text, out)
        val _ = if result = Foreign.Memory.null then raise Fail "SHA256" else ()
        fun hex i =
          let val n = Word8.toInt (Foreign.Memory.get8 (out, Word.fromInt i))
              val digits = "0123456789abcdef"
          in String.implode [String.sub (digits,n div 16),
                             String.sub (digits,n mod 16)] end
      in String.concat (List.tabulate (32, hex)) end
    val result = Exn.capture calc ()
    val _ = Foreign.Memory.free out
  in Exn.release result end
fun prepare thyname path =
  let
    val text = QUse.trace_event "reader" (thyname ^ ":read") (fn () =>
      measured measure_read (fn () => let
      val f = HFS_NameMunge.toFSfn false BinIO.openIn path
      val result = Exn.capture (fn () => BinIO.inputN (f,max_import_bytes+1)) ()
      val _ = BinIO.closeIn f
      val bytes = Exn.release result
      val _ = if Word8Vector.length bytes <= max_import_bytes then ()
              else raise Fail "bootstrap import byte limit"
    in Byte.bytesToString bytes end))
    val _ = measure_files:= !measure_files+1
    val _ = measure_bytes:= !measure_bytes+IntInf.fromInt(size text)
    val digest = QUse.trace_event "reader" (thyname ^ ":hash") (fn () =>
      measured measure_hash (fn () => sha text))
    val raw = measured measure_decode (fn () => let
      val stream = TextIO.openString text
      val parsed = Exn.capture (fn () => HOLsexp.fromStream stream) ()
      val _ = TextIO.closeIn stream
    in case RawTheoryReader.decode (Exn.release parsed) of
         SOME r => r | NONE => raise Fail "invalid raw theory" end)
  in (raw,digest) end

fun event_text ({name,hash,parents,digest}:import_event) =
  String.concat (map frame ([name,hash,digest] @
    map (fn (n,h) => frame n ^ frame h) parents))
datatype bootstrap_receipt = BR of
  {digest:string, context:Context.t, serial:IntInf.int,
   events:import_event list}
fun bootstrap_names () = map #name (rev (!import_events))
fun bootstrap_digest (BR {digest,...}) = digest

fun load_thydata_from_dat (r as {thyname,path,hash}) =
  QUse.trace_event "reader" (thyname ^ ":load") (fn () =>
  Thread_Attributes.uninterruptible (fn restore_attributes => fn () =>
    let
      fun work () =
       let
      val paused = QUse.trace_pause ()
      val outcome = Exn.capture (fn () => let
      open HOLsexp
      val (rawthy as {parents,tables,exports,name=stored_name,...}, digest) =
            prepare thyname path
      fun mungename {thy,hash} = (thy,hash)
      val (event,event_size) = QUse.trace_event "reader" (thyname ^ ":event") (fn () => let
      val event = {name=thyname,hash=hash,digest=digest,
                   parents=map mungename parents}
      val event_size = size (event_text event)
      val _ = if length (!import_events) >= max_imports orelse
                 event_size > max_control_bytes - !import_control_bytes orelse
                 List.exists (fn ({name,...}:import_event) => name=thyname)
                             (!import_events)
              then raise Fail "bootstrap ledger limit or duplicate" else ()
      val _ = thyname = stored_name orelse
              raise TheoryReader
                    ("reading at " ^ path ^ " for theory " ^ thyname ^
                     " and got theory called " ^ stored_name ^ " instead")
      in (event,event_size) end)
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

    val thmdict =
        List.foldl (fn ((n,th,i), D) => Symtab.update (n, (th,i)) D)
                   Symtab.empty
                   named_thms
    val _ = DB.bindl thyname named_thms
    val _ =
        app (temp_encoded_update share_data thyname) (
          force "thydata" (
            Option.map (map (fn (ty,d) => {data=d,ty=ty})) o
            list_decode(pair_decode(string_decode, SOME))
          )
          (#thydata rawthy)
        )
  in
    QUse.trace_event "reader" (thyname ^ ":append") (fn () =>
      Thread_Attributes.uninterruptible (fn _ => fn () =>
      (import_events := event :: !import_events;
       import_control_bytes := !import_control_bytes + event_size; thmdict)) ())
       end) ()
      val _ = QUse.trace_resume paused
      in Exn.release outcome end
      val result = Exn.capture (restore_attributes work) ()
    in
      case result of
          Exn.Res value => value
        | Exn.Exn Interrupt => (import_clean := false; raise Interrupt)
        | Exn.Exn e => (import_clean := false;
                        raise TheoryReader ("Exception raised: " ^
                                            General.exnMessage e))
    end) ())

(* Hook for alternative theorem sources. Default is to read from .dat files. *)
val load_thydata_fn :
    ({thyname:string,path:string,hash:string} ->
     (Thm.thm * DB_dtype.thminfo) Symtab.table) ref
    = ref load_thydata_from_dat

fun load_thydata (args as {thyname,...}) =
  if QUse.trace_event "reader" (thyname ^ ":check") (fn () =>
       PolyML.pointerEq (!load_thydata_fn, load_thydata_from_dat)) then
    load_thydata_from_dat args
  else QUse.trace_window "reader" (fn () =>
         (import_clean := false; (!load_thydata_fn) args))

(* TEST SEAM: invoke exactly once at the end of a trusted heap build, before
   arbitrary code or unobserved mutation. Expected names must be fixed by the
   trusted builder, not copied from bootstrap_names at authorization time. *)
fun bootstrap_seal expected = measured measure_seal (fn () =>
  let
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
    val ok = !import_clean andalso not (!import_sealed) andalso
      PolyML.pointerEq (!load_thydata_fn,load_thydata_from_dat) andalso
      map #name ordered = expected andalso List.all valid ordered andalso
      PolyML.pointerEq (context, Context.snapshot ()) andalso
      serial = Context.mutation_serial ()
  in if ok then
       let val digest = measured measure_seal_hash (fn () =>
             sha (String.concat (map (frame o event_text) ordered)))
           val _ = import_sealed := true
       in SOME (BR {digest=digest,context=context,serial=serial,
                    events=events}) end
     else NONE end handle Interrupt => raise Interrupt | _ => NONE)
fun bootstrap_fresh (BR {context,serial,events,...}) =
  !import_clean andalso PolyML.pointerEq (!import_events,events) andalso
  PolyML.pointerEq (!load_thydata_fn,load_thydata_from_dat) andalso
  serial=Context.mutation_serial () andalso
  PolyML.pointerEq (context, Context.snapshot ())

(* Check the recorded imported closure in the current context after supported
   replay; mutation history remains a trusted observer obligation. *)
fun bootstrap_current (BR {events,...}) =
  (measure_current_calls:= !measure_current_calls+1;
   measured measure_current (fn () => let
    val context = Context.snapshot ()
    val serial = Context.mutation_serial ()
    fun valid ({name,hash,parents,...}:import_event) =
      Theory.hash_in context name = hash andalso
      Theory.parents_in context name = map #1 parents andalso
      List.all (fn (p,h) => Theory.hash_in context p = h andalso
        (p="min" orelse List.exists
          (fn ({name,hash,...}:import_event) => name=p andalso hash=h)
          events)) parents
  in !import_clean andalso PolyML.pointerEq (!import_events,events) andalso
     PolyML.pointerEq (!load_thydata_fn,load_thydata_from_dat) andalso
     List.all valid events andalso
     PolyML.pointerEq (context,Context.snapshot ()) andalso
     serial=Context.mutation_serial () end
  handle Interrupt => raise Interrupt | _ => false))

end;  (* TheoryReader *)
