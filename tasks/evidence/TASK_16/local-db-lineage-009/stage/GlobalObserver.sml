(* Trusted-interpreter experiment. Unreported raw namespace writes are not
   observable; unrestricted sessions are NEVER granted portable authority. *)
open HolKernel boolLib
structure GlobalObserverBridge =
struct
  val result : thm option ref = ref NONE
end
structure GlobalObserver :>
sig
  type token
  exception Unavailable of string
  val start : TheoryReader.bootstrap_receipt -> unit
  val namespace : PolyML.NameSpace.nameSpace
  val begin_command : unit -> unit
  val read_char : char -> unit
  val boundary : string -> unit
  val end_command : exn option -> unit
  val run : string -> unit
  val capture : string -> token option
  val observed_fresh : token -> bool
  val lineage : token -> string option
  val exact_identity : token -> string option
  val theorem_identity : thm -> string
  val current : unit -> bool
  val root_matches : string -> bool
  val context_lineage : unit -> string option
  val resolve : token -> thm option
  val note_unobserved : unit -> unit
  val unrestricted_eligible : token -> bool
end =
struct
  exception Unavailable of string
  fun sha text =
    let val lib = Foreign.loadLibrary "libcrypto.so.3"
        val call = Foreign.buildCall3 (Foreign.getSymbol lib "SHA256",
          (Foreign.cString,Foreign.cLong,Foreign.cPointer),Foreign.cPointer)
        val out = Foreign.Memory.malloc 0w32
        fun calculate () = let
          val p = call (text,size text,out)
          val _ = if p=Foreign.Memory.null then raise Fail "sha" else ()
          fun hex i = let
            val n = Word8.toInt (Foreign.Memory.get8 (out,Word.fromInt i))
            val chars = "0123456789abcdef"
          in String.implode [String.sub(chars,n div 16),
                             String.sub(chars,n mod 16)] end
        in String.concat (List.tabulate (32,hex)) end
        val result = Exn.capture calculate ()
        val _ = Foreign.Memory.free out
    in Exn.release result end
  fun frame s = Int.toString (size s) ^ ":" ^ s
  fun hash fields = sha (String.concat (map frame fields))
  (* Exact, framed goal and visible tag/dependency data, not a digest-only
     observation identity. Local kernel revisions still need trusted lineage. *)
  fun theorem_text theorem =
    let
      val max_bytes = 16 * 1024 * 1024
      val max_nodes = 100000
      val used = ref 0
      fun spend n = if n < 0 orelse n > max_bytes - !used then
          raise Unavailable "theorem identity limit" else used := !used+n
      fun seq tag fields =
        let val xs = tag::fields
            val _ = app (fn x => (spend 32; spend (size x))) xs
        in String.concat (map frame xs) end
      val nodes = ref (Redblackmap.mkDict String.compare)
      val definitions = ref []
      val next = ref 0
      fun node tag fields =
        let val text = seq tag fields in
          case Redblackmap.peek (!nodes,text) of SOME id => id
            | NONE =>
              if !next >= max_nodes then raise Unavailable "theorem nodes"
              else let val id=Int.toString (!next)
                   in next:= !next+1;
                      nodes:=Redblackmap.insert (!nodes,text,id);
                      definitions:=text :: !definitions; id end
        end
      fun ty t = if Type.is_vartype t then node "v" [Type.dest_vartype t]
        else let val {Thy,Tyop,Args}=Type.dest_thy_type t
             in node "t" (Thy::Tyop::map ty Args) end
      fun index _ [] = NONE
        | index v (b::bs) = if Term.term_eq v b then SOME 0
                            else Option.map (fn n => n+1) (index v bs)
      fun walk bound t =
        if is_var t then let val (n,typ)=dest_var t in
          case index t bound of NONE => node "F" [n,ty typ]
            | SOME i => node "B" [Int.toString i,ty typ] end
        else if is_const t then
          let val {Thy,Name,Ty}=dest_thy_const t
          in node "C" [Thy,Name,ty Ty] end
        else if is_comb t then
          node "A" [walk bound (rator t),walk bound (rand t)]
        else let val (v,b)=dest_abs t
             in node "L" [ty (type_of v),walk (v::bound) b] end
      val (hs,conclusion)=dest_thm theorem
      val hypotheses = map (walk []) (Listsort.sort Term.compare hs)
      val conclusion_id = walk [] conclusion
      val goal = seq "goal-dag" [seq "nodes" (rev (!definitions)),
                                  seq "hyp" hypotheses,conclusion_id]
      val tag = Thm.tag theorem
      val (oracles, axioms) = Tag.dest_tag tag
      fun ids xs = seq "ids" (map Int.toString xs)
      fun groups xs = seq "groups" (map (fn (thy,ns) =>
        seq "group" [thy,ids ns]) xs)
      val dep = case Tag.dep_of tag of
          Dep.DEP_SAVED ((thy,n),ds) =>
            seq "saved" [thy,Int.toString n,groups ds]
        | Dep.DEP_UNSAVED ds => seq "unsaved" [groups ds]
    in seq "global-theorem-v1" [goal,seq "oracles" oracles,
                                  seq "axioms" axioms,dep] end
  val theorem_identity = theorem_text
  type value = PolyML.NameSpace.Values.value
  type entry = {name:string, value:value, version:int, id:string}
  datatype token = Token of {name:string, value:value, version:int,
    event_id:string, result_id:string, semantic:string, theorem:thm,
    context:Context.t, serial:IntInf.int}
  val global = PolyML.globalNameSpace
  val protected_values = map (fn n =>
    (n, valOf (#lookupVal global n))) ["SOME", ":="]
  val protected_structures = map (fn n =>
    (n, valOf (#lookupStruct global n))) ["GlobalObserverBridge", "Thm"]
  val protected_fixities = map (fn n =>
    (n, valOf (#lookupFix global n))) [":="]
  fun protected_lookup original table n =
    case List.find (fn (name,_) => name=n) table of
        SOME (_,v) => SOME v | NONE => original n
  fun reject _ = raise Unavailable "unexpected resolver namespace write"
  val resolver_namespace : PolyML.NameSpace.nameSpace = {
    lookupVal=protected_lookup (#lookupVal global) protected_values,
    enterVal=reject, allVal= #allVal global,
    lookupType= #lookupType global, enterType=reject, allType= #allType global,
    lookupFix=protected_lookup (#lookupFix global) protected_fixities,
    enterFix=reject, allFix= #allFix global,
    lookupStruct=protected_lookup (#lookupStruct global) protected_structures,
    enterStruct=reject, allStruct= #allStruct global,
    lookupSig= #lookupSig global, enterSig=reject, allSig= #allSig global,
    lookupFunct= #lookupFunct global, enterFunct=reject,
    allFunct= #allFunct global }
  fun identifier n = size n > 0 andalso size n <= 128 andalso
    Char.isAlpha (String.sub (n,0)) andalso
    List.all (fn c => Char.isAlphaNum c orelse c = #"_" orelse c = #"'")
             (String.explode n)
  fun resolve_global n =
    if not (identifier n) then NONE else let
      val text = "val _ = GlobalObserverBridge.result := SOME (" ^
                 n ^ " : Thm.thm);"
      val i = ref 0
      fun read () = if !i = size text then NONE else
        let val c = String.sub (text,!i) in i := !i+1; SOME c end
      val _ = GlobalObserverBridge.result := NONE
      val result = Exn.capture (fn () => PolyML.compiler
        (read,[PolyML.Compiler.CPNameSpace resolver_namespace]) ()) ()
    in case result of Exn.Exn Interrupt => raise Interrupt
         | Exn.Exn _ => NONE | Exn.Res () => !(GlobalObserverBridge.result) end
  val entries : entry list ref = ref []
  val versions : (string * int) list ref = ref []
  val active = ref false
  val dirty = ref false
  val in_command = ref false
  val source : char list ref = ref []
  val segments : (string * string) list ref = ref []
  val source_size = ref 0
  val pending : (string * string * value option) list ref = ref []
  val root = ref ""
  val chain = ref ""
  val env : Context.t option ref = ref NONE
  val serial : IntInf.int ref = ref 0
  fun same_context () = case !env of NONE => false | SOME c =>
    PolyML.pointerEq (c,Context.snapshot ()) andalso
    !serial=Context.mutation_serial () andalso
    PolyML.pointerEq (c,Context.snapshot ())
  fun current () = !active andalso not (!dirty) andalso
                   not (!in_command) andalso same_context ()
  fun root_matches digest = current () andalso !root=digest
  fun context_lineage () = if current () then SOME (!chain) else NONE
  fun start boot =
    if !active orelse not (TheoryReader.bootstrap_fresh boot) then
      raise Unavailable "missing fresh bootstrap"
    else let
      val c = Context.snapshot ()
      val generation = Context.mutation_serial ()
      val r = TheoryReader.bootstrap_digest boot
      val _ = if TheoryReader.bootstrap_fresh boot andalso
        PolyML.pointerEq (c,Context.snapshot ()) andalso
        generation=Context.mutation_serial () then ()
        else raise Unavailable "stale bootstrap"
    in root:=r; chain:=hash ["observed-global-v1",r]; env:=SOME c;
       serial:=generation; active:=true end
  fun version n = case List.find (fn (x,_) => x=n) (!versions) of
      NONE => 0 | SOME (_,v) => v
  fun bump n = let val v = version n + 1
    in versions := (n,v)::List.filter (fn (x,_) => x<>n) (!versions); v end
  fun record kind name value =
    if not (!active) then ()
    else if not (!in_command) orelse length (!pending) >= 8192 then dirty:=true
    else pending := (kind,name,value):: !pending
  fun wrap kind enter (name,value) =
    Thread_Attributes.uninterruptible (fn restore => fn () =>
      let val result = Exn.capture (restore enter) (name,value)
      in case result of
          Exn.Exn e => (dirty:=true; Exn.reraise e)
        | Exn.Res () => record kind name NONE
      end) ()
  fun enterVal (name,value) =
    Thread_Attributes.uninterruptible (fn restore => fn () =>
      let val result = Exn.capture (restore (#enterVal global)) (name,value)
      in case result of
          Exn.Exn e => (dirty:=true; Exn.reraise e)
        | Exn.Res () => record "val" name (SOME value)
      end) ()
  val namespace : PolyML.NameSpace.nameSpace = {
    lookupVal= #lookupVal global, enterVal=enterVal, allVal= #allVal global,
    lookupType= #lookupType global, enterType=wrap "type" (#enterType global),
    allType= #allType global,
    lookupFix= #lookupFix global, enterFix=wrap "fix" (#enterFix global),
    allFix= #allFix global,
    lookupStruct= #lookupStruct global,
    enterStruct=wrap "structure" (#enterStruct global),
    allStruct= #allStruct global,
    lookupSig= #lookupSig global, enterSig=wrap "signature" (#enterSig global),
    allSig= #allSig global,
    lookupFunct= #lookupFunct global,
    enterFunct=wrap "functor" (#enterFunct global), allFunct= #allFunct global }
  fun note_unobserved () = dirty:=true
  fun begin_command () =
    if not (!active) orelse !dirty orelse !in_command orelse
       not (same_context ()) then (dirty:=true; in_command:=false)
    else (source:=[]; segments:=[]; source_size:=0; pending:=[];
          in_command:=true)
  fun read_char c =
    if not (!in_command) then ()
    else if !source_size >= 4*1024*1024 then dirty:=true
    else (source:=c :: !source; source_size:= !source_size + 1)
  fun flush_source () =
    (segments := ("source",String.implode (rev (!source))) :: !segments;
     source := [])
  fun boundary label =
    if not (!active) then ()
    else if not (!in_command) then dirty:=true
    else if size label > 4096 orelse !source_size > 4*1024*1024-size label
         then dirty:=true
    else (flush_source (); segments := ("boundary",label) :: !segments;
          source_size := !source_size + size label)
  fun end_command error =
    if not (!active) then ()
    else if not (!in_command) orelse Option.isSome error orelse !dirty then
      (dirty:=true; in_command:=false)
    else Thread_Attributes.uninterruptible (fn _ => fn () =>
      let val _ = flush_source ()
          val src = String.concat (map (fn (tag,text) =>
            frame tag ^ frame text) (rev (!segments)))
          val ev = rev (!pending)
          val event_text = String.concat (map (fn (kind,name,_) =>
            frame kind ^ frame name) ev)
          val next = hash ["command-v1",!chain,src,event_text]
          fun update ("val",name,SOME value) = let
                val v = bump name
                val id = hash ["global-binding-v1",next,name,Int.toString v]
              in entries := {name=name,value=value,version=v,id=id} ::
                List.filter (fn (e:entry) => #name e<>name) (!entries) end
            | update _ = ()
          val _ = app update ev
          val c = Context.snapshot ()
          val generation = Context.mutation_serial ()
          val _ = if PolyML.pointerEq (c,Context.snapshot ()) andalso
             generation=Context.mutation_serial () then ()
             else raise Unavailable "context changed during command"
      in chain:=next; env:=SOME c; serial:=generation; in_command:=false end
      handle Interrupt => (dirty:=true; in_command:=false; raise Interrupt)
           | _ => (dirty:=true; in_command:=false)) ()
  fun run text =
    let val index = ref 0
        val _ = begin_command ()
        fun input () = if !index = size text then NONE else
          let val c=String.sub(text,!index)
          in index:= !index+1; read_char c; SOME c end
        val result = Exn.capture (fn () =>
          PolyML.compiler (input,[PolyML.Compiler.CPNameSpace namespace]) ()) ()
        val status = case result of Exn.Res () => NONE | Exn.Exn e => SOME e
        val _ = end_command status
    in Exn.release result end
  fun capture n =
    if not (!active) orelse !dirty orelse !in_command orelse
       not (same_context ()) then NONE
    else (case (List.find (fn (e:entry) => #name e=n) (!entries),
                #lookupVal global n) of
       (SOME {name,value,version,id},SOME now) =>
         if PolyML.pointerEq (value,now) then
           (case (!env, resolve_global name, #lookupVal global name) of
               (SOME c,SOME th,SOME after) =>
                 if same_context () andalso
                    PolyML.pointerEq (value,after) andalso
                    Theory.uptodate_thm_in c th then
                   let val semantic = theorem_text th
                       val result_id = hash ["global-result-v1",id,semantic]
                   in SOME (Token {name=name,value=value,version=version,
                        event_id=id,result_id=result_id,semantic=semantic,
                        theorem=th,context=c,serial= !serial}) end
                 else NONE
             | _ => NONE)
         else NONE
     | _ => NONE)
    handle Interrupt => raise Interrupt | _ => NONE
  fun observed_fresh
      (Token {name,value,version,event_id,result_id,semantic,
              theorem,context,serial=stamp}) =
    (!active andalso not (!dirty) andalso not (!in_command) andalso
     same_context () andalso
     PolyML.pointerEq (context,Context.snapshot ()) andalso
     stamp=Context.mutation_serial () andalso
     (case (List.find (fn (e:entry) => #name e=name) (!entries),
            #lookupVal global name, resolve_global name) of
        (SOME e,SOME now,SOME th) =>
          #version e=version andalso #id e=event_id andalso
          PolyML.pointerEq (#value e,value) andalso
          PolyML.pointerEq (now,value) andalso PolyML.pointerEq (th,theorem)
          andalso Theory.uptodate_thm_in context th andalso
          theorem_text th=semantic andalso
          hash ["global-result-v1",event_id,semantic]=result_id
      | _ => false) andalso same_context ())
    handle Interrupt => raise Interrupt | _ => false
  fun lineage (t as Token {result_id,...}) =
    if observed_fresh t then SOME result_id else NONE
  fun exact_identity (t as Token {semantic,...}) =
    if observed_fresh t then SOME semantic else NONE
  fun resolve (t as Token {theorem,...}) =
    if observed_fresh t then SOME theorem else NONE
  (* This checker cannot see a raw global change followed by restoration. *)
  fun unrestricted_eligible _ = false
end
