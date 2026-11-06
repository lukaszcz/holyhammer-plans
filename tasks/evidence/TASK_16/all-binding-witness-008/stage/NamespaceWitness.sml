(* Narrow private compiler namespace; trusted, serialized executor only. *)
open HolKernel boolLib testutils
structure NamespaceWitnessBridge =
struct
  val result : thm option ref = ref NONE
end
structure NamespaceWitness :>
sig
  type token
  type checkpoint
  val initialize : string -> unit
  val bind : string -> string -> unit
  val checkpoint : unit -> checkpoint
  val restore : checkpoint -> unit
  val capture : string -> token option
  val fresh : token -> bool
  val lineage : token -> string option
  val resolve : string -> thm option
  val global_eligible : string -> bool
  val root_matches : string -> bool
  (* Regression-only fault injection; not part of a production API. *)
  val test_fail_next_resolve : exn -> unit
  val test_fail_resolve_after : int -> exn -> unit
  val test_fail_restore_after : int -> exn -> unit
  val test_restore_bumps : unit -> int
  val test_version : string -> int
end =
struct
  exception Untrusted of string
  fun sha text =
    let
      val lib = Foreign.loadLibrary "libcrypto.so.3"
      val call = Foreign.buildCall3
        (Foreign.getSymbol lib "SHA256",
         (Foreign.cString, Foreign.cLong, Foreign.cPointer), Foreign.cPointer)
      val out = Foreign.Memory.malloc 0w32
      fun calculate () =
        let
          val result = call (text, size text, out)
          val _ = if result = Foreign.Memory.null then
            raise Untrusted "SHA256 failure" else ()
          fun h i =
            let val n = Word8.toInt (Foreign.Memory.get8 (out, Word.fromInt i))
                val digits = "0123456789abcdef"
            in String.implode [String.sub (digits, n div 16),
                               String.sub (digits, n mod 16)] end
        in String.concat (List.tabulate (32, h)) end
      val r = Exn.capture calculate ()
      val _ = Foreign.Memory.free out
    in Exn.release r end
  fun frame s = Int.toString (size s) ^ ":" ^ s
  fun digest fields = sha (String.concat (map frame fields))
  type value = PolyML.NameSpace.Values.value
  datatype entry = E of {name:string, value:value, id:string, version:int}
  datatype token = T of {name:string, value:value, id:string, version:int,
                         theorem:thm}
  datatype checkpoint = CP of entry list
  val global = PolyML.globalNameSpace
  val entries : entry list ref = ref []
  val versions : (string * int) list ref = ref []
  val initialized = ref false
  val protected_values : (string * value) list ref = ref []
  val protected_fixities :
    (string * PolyML.NameSpace.Infixes.fixity) list ref = ref []
  val expected : (string * string * int) option ref = ref NONE
  val protected_structures :
    (string * PolyML.NameSpace.Structures.structureVal) list ref = ref []
  fun name (E x) = #name x
  fun find n = List.find (fn e => name e=n) (!entries)
  fun version n = case List.find (fn (k,_) => k=n) (!versions) of
      NONE => 0 | SOME (_,v) => v
  fun test_version n = version n
  val restore_failure : (int * exn) option ref = ref NONE
  val restore_bumps = ref 0
  fun test_restore_bumps () = !restore_bumps
  fun test_fail_restore_after n e =
    (restore_bumps := 0; restore_failure := SOME (n,e))
  fun test_restore_checkpoint () =
    (restore_bumps := !restore_bumps + 1;
     case !restore_failure of
         SOME (0,e) => (restore_failure := NONE; raise e)
       | SOME (n,e) => restore_failure := SOME (n-1,e)
       | NONE => ())
  fun bump n = let val v = version n + 1
               in versions := (n,v) :: List.filter (fn (k,_) => k<>n)
                                                (!versions); v end
  fun install e = entries := e :: List.filter (fn x => name x <> name e)
                                             (!entries)
  fun permitted n = size n > 0 andalso size n <= 64 andalso
    Char.isAlpha (String.sub (n,0)) andalso
    List.all (fn c => Char.isAlphaNum c orelse c = #"_" orelse c = #"'")
             (String.explode n)
  fun lookup n = case find n of SOME (E {value,...}) => SOME value
    | NONE => (case List.find (fn (k,_) => k=n) (!protected_values) of
                 SOME (_,v) => SOME v | NONE => #lookupVal global n)
  fun lookupFix n =
    case List.find (fn (k,_) => k=n) (!protected_fixities) of
        SOME (_,v) => SOME v | NONE => #lookupFix global n
  fun enter (n,value) = case !expected of
      SOME (wanted,id,v) =>
        if n=wanted then (expected := NONE;
          install (E {name=n,value=value,id=id,version=v}))
        else raise Untrusted "unexpected compiler output"
    | NONE => raise Untrusted "uncontrolled namespace entry"
  fun allValues () =
    let val own = map (fn E {name,value,...} => (name,value)) (!entries)
    in own @ List.filter (fn (n,_) => not (Option.isSome (find n)))
                         (#allVal global ()) end
  fun lookupStruct n = case List.find (fn (k,_) => k=n) (!protected_structures) of
      SOME (_,v) => SOME v | NONE => #lookupStruct global n
  fun reject _ = raise Untrusted "unsupported namespace mutation"
  val ns : PolyML.NameSpace.nameSpace = {
    lookupVal=lookup, enterVal=enter, allVal=allValues,
    lookupType= #lookupType global, enterType=reject, allType= #allType global,
    lookupFix=lookupFix, enterFix=reject, allFix= #allFix global,
    lookupStruct=lookupStruct, enterStruct=reject, allStruct= #allStruct global,
    lookupSig= #lookupSig global, enterSig=reject, allSig= #allSig global,
    lookupFunct= #lookupFunct global, enterFunct=reject,
    allFunct= #allFunct global }
  fun compile text =
    let val index = ref 0
        fun read () = if !index = size text then NONE
          else let val c = String.sub (text,!index)
               in index := !index + 1; SOME c end
    in PolyML.compiler (read, [PolyML.Compiler.CPNameSpace ns]) () end
  val test_failure : (int * exn) option ref = ref NONE
  fun test_fail_resolve_after n e = test_failure := SOME (n,e)
  fun test_fail_next_resolve e = test_fail_resolve_after 0 e
  fun resolve_compile text =
    case !test_failure of
        SOME (0,e) => (test_failure := NONE; raise e)
      | SOME (n,e) => (test_failure := SOME (n-1,e); compile text)
      | NONE => compile text
  fun resolve_raw n =
    if not (permitted n) orelse not (Option.isSome (find n)) then NONE
    else let
      val _ = NamespaceWitnessBridge.result := NONE
      val result = Exn.capture resolve_compile
        ("val _ = NamespaceWitnessBridge.result := SOME (" ^ n ^ " : Thm.thm);")
    in case result of Exn.Exn Interrupt => raise Interrupt
       | Exn.Exn _ => NONE
       | Exn.Res () => !(NamespaceWitnessBridge.result) end
  fun resolve n = if !initialized then resolve_raw n else NONE
  (* All mutations are serialized by the trusted caller. Roll back partial
     private state while interrupts are masked, then propagate the result. *)
  fun transaction work =
    Thread_Attributes.uninterruptible (fn restore_attributes => fn () =>
      let
        val old_entries = !entries
        val old_versions = !versions
        val old_structures = !protected_structures
        val old_values = !protected_values
        val old_fixities = !protected_fixities
        val old_initialized = !initialized
        val old_expected = !expected
        val old_bridge = !(NamespaceWitnessBridge.result)
        val result = Exn.capture (restore_attributes work) ()
      in
        case result of
            Exn.Res x => x
          | Exn.Exn e =>
              (entries := old_entries; versions := old_versions;
               protected_structures := old_structures;
               protected_values := old_values;
               protected_fixities := old_fixities;
               initialized := old_initialized; expected := old_expected;
               NamespaceWitnessBridge.result := old_bridge;
               Exn.reraise e)
      end) ()
  fun initialize root = transaction (fn () =>
    if !initialized orelse size root <> 64 then
      raise Untrusted "invalid bootstrap"
    else let
      fun structure_value n = case #lookupStruct global n of
          NONE => raise Untrusted ("missing structure " ^ n)
        | SOME v => (n,v)
      val _ = protected_structures := map structure_value
        ["NamespaceWitnessBridge", "Thm"]
      fun value n = case #lookupVal global n of
          NONE => raise Untrusted ("missing evaluator value " ^ n)
        | SOME v => (n,v)
      fun fixity n = case #lookupFix global n of
          NONE => raise Untrusted ("missing evaluator fixity " ^ n)
        | SOME v => (n,v)
      val _ = protected_values := map value ["SOME", ":="]
      val _ = protected_fixities := map fixity [":="]
      val anchor = case #lookupVal global "TRUTH" of
          SOME x => x | NONE => raise Untrusted "missing TRUTH anchor"
      val id = digest ["anchor-v1",root,"TRUTH"]
      val _ = install (E {name="TRUTH",value=anchor,id=id,version=0})
      val _ = case resolve_raw "TRUTH" of
          SOME th => if PolyML.pointerEq (th, TRUTH) then ()
                     else raise Untrusted "anchor mismatch"
        | NONE => raise Untrusted "anchor is not theorem"
    in initialized := true end)
  fun bind target source = transaction (fn () =>
    if not (!initialized) orelse not (permitted target) orelse
       not (permitted source) orelse target="TRUTH" orelse
       List.exists (fn (n,_) => n=target) (!protected_values) then
      raise Untrusted "unsupported binding"
    else let
      val E {id=source_id,...} = case find source of
          SOME x => x | NONE => raise Untrusted "untracked source"
      val original = case resolve source of
          SOME x => x | NONE => raise Untrusted "source not theorem"
      val v = bump target
      val id = digest ["binding-v1",target,Int.toString v,source_id]
      val _ = expected := SOME (target,id,v)
      val result = Exn.capture compile
        ("val " ^ target ^ " = (" ^ source ^ " : Thm.thm);")
      val _ = expected := NONE
      val _ = case result of Exn.Exn e => Exn.reraise e | Exn.Res () => ()
      val _ = case resolve target of
          SOME x => if PolyML.pointerEq (x,original) then ()
                    else raise Untrusted "binding result mismatch"
        | NONE => raise Untrusted "binding missing"
    in () end)
  fun checkpoint () = if !initialized then CP (!entries)
                      else raise Untrusted "uninitialized"
  fun restore (CP saved) = transaction (fn () =>
    if not (!initialized) then raise Untrusted "uninitialized" else
    let
      val current = !entries
      fun old n = List.find (fn e => name e=n) current
      fun restored (e as E {name=n,value,id,version=v}) =
        case old n of
          SOME (E {value=w,id=j,version=k,...}) =>
            if PolyML.pointerEq (value,w) andalso id=j andalso v=k then e
            else let val v' = bump n
                     val new_id = digest ["restore-v1",n,Int.toString v',id]
                     val _ = test_restore_checkpoint ()
                 in E {name=n,value=value,version=v',id=new_id} end
        | NONE => let val v' = bump n
                      val new_id = digest ["restore-v1",n,Int.toString v',id]
                      val _ = test_restore_checkpoint ()
                  in E {name=n,value=value,version=v',id=new_id} end
      val _ = app (fn e => if List.exists (fn s => name s=name e) saved
                            then () else ignore (bump (name e))) current
    in entries := map restored saved end)
  fun capture n = case (find n, resolve n) of
      (SOME (E {name,value,id,version}), SOME th) =>
        SOME (T {name=name,value=value,id=id,version=version,theorem=th})
    | _ => NONE
  fun fresh (T {name,value,id,version,theorem}) =
    case (find name,resolve name) of
      (SOME (E {value=w,id=j,version=k,...}), SOME th) =>
        version=k andalso id=j andalso PolyML.pointerEq (value,w) andalso
        PolyML.pointerEq (theorem,th)
    | _ => false
  fun lineage (t as T {id,...}) = if fresh t then SOME id else NONE
  fun root_matches root = case capture "TRUTH" of
      SOME t => lineage t = SOME (digest ["anchor-v1",root,"TRUTH"])
    | NONE => false
  fun global_eligible _ = false
end
