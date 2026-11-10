structure CRCProviderRestart = struct
(* Optional standard-zlib provider. No library is opened at module load.
   All identities/handles are process-local hints; absence selects pure SML. *)
val crc_test_disabled = ref false
val crc_test_paths = ref (NONE : string list option)
val crc_test_probe = ref (fn (_ : string * int) => ())
val crc_test_session = ref
  (NONE : Foreign.Memory.volatileRef option)
val crc_test_allocs = ref 0 and crc_test_frees = ref 0
val crc_test_live = ref 0 and crc_test_peak = ref 0
val crc_test_calls = ref 0 and crc_test_sml = ref 0
val crc_test_denied = ref 0 and crc_test_gets = ref 0
fun crc_test_alloca (amount,action) = let
  val entered = ref false
  val outcome = Exn.capture (fn () =>
    Foreign.Memory.alloca(amount,fn buffer =>
      (entered := true;
       crc_test_allocs := !crc_test_allocs+1;
       crc_test_live := !crc_test_live+1;
       crc_test_peak := Int.max(!crc_test_peak,!crc_test_live);
       (!crc_test_probe)("allocated",Word.toInt amount);
       action buffer))) ()
  (* Underlying alloca has completed its real free before this observation. *)
  val _ = if !entered then
    (crc_test_frees := !crc_test_frees+1;
     crc_test_live := !crc_test_live-1) else ()
in Exn.release outcome end

type native_crc32_backend =
  {identity:{path:string,version:string},
   update:LargeInt.int * Foreign.Memory.voidStar * int -> LargeInt.int}
val native_crc32_chunk = 65536
val native_crc32_frontier = 4096
fun native_crc32_fee n = Int.min(native_crc32_chunk,n)+native_crc32_frontier

fun native_crc32_missing_path (OS.SysErr (_,SOME code)) =
      code=Posix.Error.noent orelse code=Posix.Error.notdir
  | native_crc32_missing_path _ = false
fun native_crc32_missing_library path message = let
  val prefix = "Loading <" ^ path ^ "> failed: "
in if not (String.isPrefix prefix message) then false else let
    val reason = String.extract(message,size prefix,NONE)
  in List.exists (fn fragment => String.isSubstring fragment reason)
      ["No such file or directory","(no such file)","image not found",
       "wrong ELF class:","invalid ELF header","incompatible architecture"]
  end end
fun native_crc32_missing_symbol name message =
  String.isPrefix ("load_sym <" ^ name ^ "> : ") message andalso
  (String.isSuffix ("undefined symbol: " ^ name) message orelse
   String.isSuffix ": symbol not found" message)

fun native_crc32_paths_actual () = let
  val info = Posix.ProcEnv.uname ()
  fun field name = case List.find (fn (key,_) => key=name) info of
      SOME (_,value) => value | NONE => ""
  val triplet = case field "machine" of
      "aarch64" => SOME "aarch64-linux-gnu"
    | "x86_64" => SOME "x86_64-linux-gnu"
    | "i386" => SOME "i386-linux-gnu"
    | "i686" => SOME "i386-linux-gnu"
    | "armv7l" => SOME "arm-linux-gnueabihf"
    | "ppc64le" => SOME "powerpc64le-linux-gnu"
    | "riscv64" => SOME "riscv64-linux-gnu"
    | "s390x" => SOME "s390x-linux-gnu" | _ => NONE
in case field "sysname" of
    "Linux" => (case triplet of NONE => [] | SOME target =>
      ["/lib/" ^ target ^ "/libz.so.1",
       "/usr/lib/" ^ target ^ "/libz.so.1"]) @
      ["/lib64/libz.so.1","/usr/lib64/libz.so.1",
       "/lib/libz.so.1","/usr/lib/libz.so.1"]
  | "Darwin" => ["/usr/lib/libz.1.dylib"] | _ => []
end handle error as OS.SysErr _ =>
  if native_crc32_missing_path error then [] else Exn.reraise error

fun native_crc32_paths () = case !crc_test_paths of
    NONE => native_crc32_paths_actual () | SOME paths => paths
fun native_crc32_resolve () = let
  fun canonical path = SOME(OS.FileSys.realPath path)
    handle error as OS.SysErr _ =>
      if native_crc32_missing_path error then NONE else Exn.reraise error
  fun load path = case canonical path of NONE => NONE | SOME path => let
    val _ = if OS.Path.isAbsolute path then ()
      else raise Foreign.Foreign "nonabsolute zlib path"
    val library = Foreign.loadLibrary path
    (* These operations only resolve symbols, including the lazy library
       open. Classify known missing/unsupported messages at this boundary;
       every ambiguous Foreign error retains its original first cause. *)
    fun symbol name = let
      val result = Foreign.getSymbol library name
      val _ = Foreign.symbolAsAddress result
    in SOME result end
      handle error as Foreign.Foreign message =>
        if native_crc32_missing_library path message orelse
           native_crc32_missing_symbol name message then NONE
        else Exn.reraise error
  in case symbol "crc32" of NONE => NONE | SOME crc =>
    (case symbol "zlibVersion" of NONE => NONE | SOME version_symbol =>
    (case symbol "get_crc_table" of NONE => NONE | SOME table_symbol => let
      (* No availability handler encloses building, invoking or converting
         any function call. Memory/Interrupt/Resource and faults propagate. *)
      val update = Foreign.buildCall3 (crc,
        (Foreign.cUlongLarge,Foreign.cPointer,Foreign.cUint),
        Foreign.cUlongLarge)
      val version = Foreign.buildCall0
        (version_symbol,(),Foreign.cString) ()
      (* Initialize the optional dynamic table before sharing the backend. *)
      val _ = Foreign.buildCall0 (table_symbol,(),Foreign.cPointer) ()
    in SOME {identity={path=path,version=version},update=update}
        : native_crc32_backend option end)) end
  fun first [] = NONE
    | first (path::rest) = case load path of NONE => first rest
      | found => found
in first (native_crc32_paths ()) end

(* One immutable result per process. The resolver parameter is private and
   also permits fixtures to simulate absence/reload without moving system
   libraries. Its result cannot supply authority or alter wire semantics. *)
fun new_native_crc32_provider resolve = let
  val lock = Lock.new "hhLearnDelta.optional-crc32"
  val session = Foreign.Memory.volatileRef 0w0
  val _ = crc_test_session := SOME session
  val cached = ref (NONE : native_crc32_backend option option)
  fun get () = Thread_Attributes.with_attributes
    Thread_Attributes.no_interrupts (fn _ => Lock.synchronized lock (fn () =>
      let
        val _ = if Foreign.Memory.getVolatileRef session=0w0 then
          cached := NONE else ()
      in case !cached of SOME answer => answer | NONE => let
          val answer = resolve ()
          val _ = cached := SOME answer
          val _ = Foreign.Memory.setVolatileRef(session,0w1)
        in answer end end))
  fun reset () = Thread_Attributes.with_attributes
    Thread_Attributes.no_interrupts (fn _ => Lock.synchronized lock (fn () =>
      (cached := NONE; Foreign.Memory.setVolatileRef(session,0w0))))
in {get=get,reset=reset} end
val native_crc32_provider = new_native_crc32_provider native_crc32_resolve
val crc_test_default_session = valOf (!crc_test_session)
fun crc_test_choose () =
  (crc_test_gets := !crc_test_gets+1;
   if !crc_test_disabled then NONE else #get native_crc32_provider ())


(* Called only after the checksum's original4096 guard and optional fee.
   Foreign.allocation and argument conversion use no input-sized ML copy.
   Entire byte-copy/C-call/C-stack-free scope is masked; restoration occurs
   after alloca returns, permitting pending IRQ delivery between chunks. *)
fun native_crc32_checksum (backend:native_crc32_backend)
    {owner,start,len} = let
  val _ = if start>=0 andalso start<=size owner andalso len>=0 andalso
    len<=size owner-start then () else raise Subscript
  fun loop offset crc = if offset=len then crc else let
    val amount = Int.min(native_crc32_chunk,len-offset)
    val value = Thread_Attributes.with_attributes
      Thread_Attributes.no_interrupts (fn _ =>
        crc_test_alloca (Word.fromInt amount,fn buffer => let
          fun copy i = if i=amount then () else
            ((!crc_test_probe)("copy",i);
             Foreign.Memory.set8(buffer,Word.fromInt i,
               Word8.fromInt(Char.ord(String.sub(owner,start+offset+i))));
             copy (i+1))
          val _ = copy 0
          val _ = (!crc_test_probe)("call",amount)
          val result = #update backend (Word32.toLargeInt crc,buffer,amount)
          val _ = crc_test_calls := !crc_test_calls+1
          val _ = (!crc_test_probe)("called",amount)
        in Word32.fromLargeInt result end))
  in loop (offset+amount) value end
in loop 0 (0w0:Word32.word) end

val saved_identity = ref (NONE : {path:string,version:string} option)
fun identity (backend:native_crc32_backend) = #identity backend
fun prepare () = let
  val selected = Option.map identity (#get native_crc32_provider ())
  val _ = saved_identity := selected
  val _ = crc_test_paths := SOME ["/__hol_crc_missing_fixture__/libz.so.1"]
  val cached = Option.map identity (#get native_crc32_provider ())
  val token = Foreign.Memory.getVolatileRef crc_test_default_session
  val _ = print ("CRC_RESTART_SAVED native=" ^
    Bool.toString(Option.isSome selected) ^ "\n")
in cached=selected andalso token=0w1 end
fun resumed () = let
  val cleared = Foreign.Memory.getVolatileRef crc_test_default_session=0w0
  val missing = not (Option.isSome (#get native_crc32_provider ()))
  val _ = crc_test_paths := NONE
  val _ = Foreign.Memory.setVolatileRef(crc_test_default_session,0w0)
  val backend = #get native_crc32_provider ()
  val selected = Option.map identity backend
  val exact = case backend of NONE => not (Option.isSome (!saved_identity))
    | SOME backend => native_crc32_checksum backend
        {owner="123456789",start=0,len=9}=0wxcbf43926
  val _ = print ("CRC_RESTART_RESUMED cleared=" ^ Bool.toString cleared ^
    " missing=" ^ Bool.toString missing ^ " native=" ^
    Bool.toString(Option.isSome backend) ^ "\n")
in cleared andalso missing andalso selected= !saved_identity andalso exact
end

structure Compact = struct
structure D = hhLearnDelta
fun context () = D.context {environment=Context.snapshot(),
  compatibility="compact-restart",schema="compact-restart-features",
  facts=map(fn name=>(name,arithmeticTheory.ADD1)) ["p","alias","other"]}
val source=context()
val observation=case D.human source {subject=D.Saved "p",
  theorem=arithmeticTheory.ADD1,features=["restart","\000"],
  dependencies=SOME["p","alias","other"],original_count=3,definition=false,
  provenance="compact-restart"} of D.Verified value=>value
  | _=>raise Fail "compact restart observation"
val initial=D.empty source
val state= #state(D.add {epoch=D.epoch initial,observation=observation} initial)
val wire=D.encode_snapshot (SOME(hhAuthority.fixture "first")) state
val target=context()
val packed=ref false
val _=D.test_checked_identity_probe(fn event=>
  if event="packed-enabled" then packed:=true else ())
val (stored,stats)=D.test_checked_identity_mode true NONE (fn()=>
  D.decode_snapshot {context=target,
    authority=SOME(hhAuthority.fixture "second")} wire)
val _=D.test_checked_identity_probe(fn _=>())
val active=D.snapshot_projection stored
val view=valOf(D.projection_view target active)
val key= #identity(hd(D.view_documents view))
val text=D.identity_text key
val retained=D.encode_retained stored
fun prepare () = !packed andalso #chosen stats=1 andalso
  D.identity_literal key=NONE andalso
  D.test_match_state target "p"="available" andalso #active(D.usage active)=1
fun resumed () = let
  fun same () = D.identity_text key=text andalso
    D.identity_size key=size text andalso
    D.identity_compare(key,D.test_checked_identity_key text)=EQUAL andalso
    D.encode_retained stored=retained
  val initial=same()
  val _=Context.restore(Context.snapshot())
  val stale=not(Option.isSome(D.projection_view target active))
in initial andalso stale andalso same() end
end

end
