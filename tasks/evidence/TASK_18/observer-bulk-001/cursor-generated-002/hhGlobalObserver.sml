(* Trusted-interpreter experiment. Unreported raw namespace writes are not
   observable; unrestricted sessions are NEVER granted portable authority. *)
structure hhGlobalObserverBridge =
struct
  val result : Thm.thm option ref = ref NONE
end
structure hhGlobalObserver :>
sig
  type token
  exception Unavailable of string
  val start : TheoryReader.bootstrap_receipt -> unit
  val benchmark_hooks : unit -> {elapsed : Time.time, calls : int, valid : bool}
  val namespace : PolyML.NameSpace.nameSpace
  val begin_command : unit -> unit
  val read_char : char -> unit
  val read_chunk : string -> unit
  val boundary : string -> unit
  val end_command : exn option -> unit
  val after_command : (unit -> unit) -> bool
  val after_control : (unit -> unit) -> bool
  val run : string -> unit
  val capture : string -> token option
  val observed_fresh : token -> bool
  val lineage : token -> string option
  val exact_identity : token -> string option
  val theorem_identity : Thm.thm -> string
  val current : unit -> bool
  val root_matches : string -> bool
  val context_lineage : unit -> string option
  val command_open : unit -> bool
  val namespace_generation : unit -> IntInf.int option
  type namespace_fence
  val capture_namespace_fence : unit -> namespace_fence option
  val namespace_fence_current : namespace_fence -> bool
  val namespace_fence_extendable : namespace_fence -> bool
  val resolve : token -> Thm.thm option
  val note_unobserved : unit -> unit
  val unrestricted_eligible : token -> bool
end =
struct
  open HolKernel boolLib
  (* Full callback times may overlap other counters; overcharging is safe. *)
  val benchmark_hook_elapsed = ref Time.zeroTime
  val benchmark_hook_calls = ref 0
  val benchmark_hook_active = ref 0
  val benchmark_hook_valid = ref true
  val benchmark_hook_lock = PolyThread.Mutex.mutex ()
  fun benchmark_locked f =
    Thread_Attributes.uninterruptible (fn _ => fn () =>
      let val _ = PolyThread.Mutex.lock benchmark_hook_lock
          val result = Exn.capture f ()
          val _ = PolyThread.Mutex.unlock benchmark_hook_lock
      in Exn.release result end) ()
  fun benchmark_hooks () = benchmark_locked (fn () =>
    {elapsed = !benchmark_hook_elapsed, calls = !benchmark_hook_calls,
     valid = !benchmark_hook_valid andalso !benchmark_hook_active = 0})
  fun benchmark_track_impl f x =
    Thread_Attributes.uninterruptible (fn restore => fn () => let
      val _ = benchmark_locked (fn () =>
        (if !benchmark_hook_active <> 0 then benchmark_hook_valid := false else ();
         benchmark_hook_active := !benchmark_hook_active + 1))
      val clock = hhPostColdTimer.startRealTimer ()
      val result = Exn.capture (restore f) x
      val elapsed = hhPostColdTimer.checkRealTimer clock
      val _ = benchmark_locked (fn () =>
        (benchmark_hook_elapsed := Time.+ (!benchmark_hook_elapsed, elapsed);
         benchmark_hook_calls := !benchmark_hook_calls + 1;
         benchmark_hook_active := !benchmark_hook_active - 1;
         case result of Exn.Exn _ => benchmark_hook_valid := false | _ => ()))
      in Exn.release result end) ()
  exception Unavailable of string
  fun benchmark_track f x = QUse.benchmark_charge
    (fn () => benchmark_track_impl f x)
  fun sha text = case TheorySHA256.digest text of
      SOME digest => digest
    | NONE => raise Unavailable "provenance digest byte limit"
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
    (n, valOf (#lookupStruct global n))) ["hhGlobalObserverBridge", "Thm"]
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
      val text = "val _ = hhGlobalObserverBridge.result := SOME (" ^
                 n ^ " : Thm.thm);"
      val i = ref 0
      fun read () = if !i = size text then NONE else
        let val c = String.sub (text,!i) in i := !i+1; SOME c end
      val _ = hhGlobalObserverBridge.result := NONE
      val result = Exn.capture (fn () => PolyML.compiler
        (read,[PolyML.Compiler.CPNameSpace resolver_namespace]) ()) ()
    in case result of Exn.Exn Interrupt => raise Interrupt
         | Exn.Exn _ => NONE
         | Exn.Res () => !(hhGlobalObserverBridge.result) end
  val entries : entry Symtab.table ref = ref Symtab.empty
  val versions : int Symtab.table ref = ref Symtab.empty
  val active = ref false
  val dirty = ref false
  val writes : IntInf.int ref = ref 0
  val in_command = ref false
  datatype command_state = Pending | Committed | Aborted
  type command_marker = command_state ref
  val active_command : command_marker option ref = ref NONE
  datatype namespace_fence = Fence of
    {writes : IntInf.int, command : command_marker option}
  val handoff : (bool * (unit -> unit)) option ref = ref NONE
  val command_writes : IntInf.int ref = ref 0
  val command_restores : IntInf.int ref = ref 0
  type history = {key : unit ref option ref, chain : string,
                  writes : IntInf.int}
  val history : history list ref = ref []
  val max_history = 8192
  fun find_history context = let
    val key = Context.snapshot_key context
    fun find [] = NONE
      | find ({key=weak,chain,writes=count}::rest) =
          (case !weak of SOME saved =>
             if count = !writes andalso PolyML.pointerEq (saved,key)
             then SOME chain else find rest
           | NONE => find rest)
    val result = find (!history)
    val _ = Weak.touch key
  in result end
  fun remember_history context value = let
    val key = Context.snapshot_key context
    fun keep ({key=weak,writes=count,...}:history) =
      case !weak of NONE => false | SOME old =>
        not (count = !writes andalso PolyML.pointerEq (old,key))
    val live = List.filter keep (!history)
    val _ = if length live < max_history then ()
            else raise Unavailable "context history limit"
    val entry = {key=Weak.weak (SOME key),chain=value,writes= !writes}
    val _ = history := entry :: live
    val _ = Weak.touch key
  in () end
  val delivering = ref false
  val source : char list ref = ref []
  val source_chunks : string list ref = ref []
  val segments : (string * string) list ref = ref []
  val source_size = ref 0
  val pending : (string * string * value option) list ref = ref []
  val pending_count = ref 0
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
  fun command_open_impl () = !active andalso not (!dirty) andalso !in_command
  val command_open = benchmark_track command_open_impl
  fun namespace_generation () =
    if current () then
      let val value = !writes
      in if current () then SOME value else NONE end
    else NONE
  fun capture_namespace_fence () =
    if not (!active) orelse !dirty then NONE
    else let
      val context = Context.snapshot ()
      val generation = Context.mutation_serial ()
      val count = !writes
      val command = if !in_command then !active_command else NONE
      val valid_command =
        if !in_command then
          (case command of SOME marker => !marker = Pending | NONE => false)
        else current ()
    in if valid_command andalso not (!dirty) andalso
          count = !writes andalso
          generation = Context.mutation_serial () andalso
          PolyML.pointerEq (context,Context.snapshot ()) then
         SOME (Fence {writes=count,command=command})
       else NONE end
    handle Interrupt => raise Interrupt | _ => NONE
  fun namespace_fence_current (Fence {writes=count,command}) =
    current () andalso count = !writes andalso
    (case command of NONE => true | SOME marker => !marker = Committed) andalso
    current () andalso count = !writes
    handle Interrupt => raise Interrupt | _ => false
  fun namespace_fence_extendable (fence as Fence {writes=count,command}) =
    namespace_fence_current fence orelse
    (!active andalso not (!dirty) andalso !in_command andalso
     not (!delivering) andalso count = !writes andalso
     (case (command,!active_command) of
        (SOME marker,SOME active) =>
          !active = Pending andalso
          ((!marker = Pending andalso PolyML.pointerEq (marker,active)) orelse
           !marker = Committed)
      | (NONE,SOME active) => !active = Pending
      | _ => false))
    handle Interrupt => raise Interrupt | _ => false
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
       serial:=generation; active:=true; remember_history c (!chain) end
  fun version n = case Symtab.lookup (!versions) n of
      NONE => 0 | SOME v => v
  fun bump n = let val v = version n + 1
    in versions := Symtab.update (n,v) (!versions); v end
  fun record kind name value =
    (writes := !writes + 1;
     if not (!active) then ()
     else if not (!in_command) orelse !pending_count >= 8192 then dirty:=true
     else (pending := (kind,name,value):: !pending;
           pending_count := !pending_count + 1))
    handle Interrupt => (dirty:=true; raise Interrupt)
         | exn => (dirty:=true; Exn.reraise exn)
  fun wrap_impl kind enter (name,value) =
    Thread_Attributes.uninterruptible (fn restore => fn () =>
      let val result = Exn.capture (restore enter) (name,value)
      in case result of
          Exn.Exn e => (dirty:=true; Exn.reraise e)
        | Exn.Res () => record kind name NONE
      end) ()
  fun wrap kind enter pair = benchmark_track (wrap_impl kind enter) pair
  fun enterVal_impl (name,value) =
    Thread_Attributes.uninterruptible (fn restore => fn () =>
      let val result = Exn.capture (restore (#enterVal global)) (name,value)
      in case result of
          Exn.Exn e => (dirty:=true; Exn.reraise e)
        | Exn.Res () => record "val" name (SOME value)
      end) ()
  val enterVal = benchmark_track enterVal_impl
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
  fun note_unobserved_impl () = dirty:=true
  val note_unobserved = benchmark_track note_unobserved_impl
  fun schedule control callback =
    Thread_Attributes.uninterruptible (fn _ => fn () =>
      if not (!active) orelse !dirty orelse not (!in_command) orelse
         !delivering orelse Option.isSome (!handoff) then false
      else (handoff := SOME (control,callback); true)) ()
  fun after_command callback = schedule false callback
  (* Only explicit lifecycle control may omit source from the replay chain.
     The command must make no Context or namespace mutation. *)
  fun after_control callback = schedule true callback
  fun abort_command () =
    (Option.app (fn marker => marker:=Aborted) (!active_command);
     active_command:=NONE)
  fun begin_command_impl () =
    if not (!active) orelse !dirty orelse !in_command orelse !delivering orelse
       not (same_context ()) then
      (dirty:=true; in_command:=false; handoff:=NONE; abort_command ())
    else (source:=[]; source_chunks:=[]; segments:=[];
          source_size:=0; pending:=[];
          pending_count:=0;
          command_writes:= !writes;
          command_restores:= Context.restore_serial ();
          active_command:=SOME (ref Pending); in_command:=true)
  val begin_command = benchmark_track begin_command_impl
  fun read_char_impl c =
    if not (!in_command) then ()
    else if !source_size >= 4*1024*1024 then dirty:=true
    else (source:=c :: !source; source_size:= !source_size + 1)
  fun save_source_chars () =
    if null (!source) then ()
    else (source_chunks := String.implode (rev (!source)) :: !source_chunks;
          source := [])
  fun read_chunk_impl text =
    if not (!in_command) orelse size text = 0 then ()
    else if size text > 4*1024*1024 - !source_size then dirty:=true
    else (save_source_chars (); source_chunks := text :: !source_chunks;
          source_size := !source_size + size text)
  val read_char = benchmark_track read_char_impl
  val read_chunk = benchmark_track read_chunk_impl
  fun flush_source () =
    (save_source_chars ();
     segments := ("source",String.concat (rev (!source_chunks))) :: !segments;
     source_chunks := [])
  fun boundary_impl label =
    if not (!active) then ()
    else if not (!in_command) then dirty:=true
    else if size label > 4096 orelse !source_size > 4*1024*1024-size label
         then dirty:=true
    else (flush_source (); segments := ("boundary",label) :: !segments;
          source_size := !source_size + size label)
  val boundary = benchmark_track boundary_impl
  fun end_command_impl error =
    Thread_Attributes.uninterruptible (fn restore => fn () =>
    if not (!active) then (handoff:=NONE; abort_command ())
    else if not (!in_command) orelse Option.isSome error orelse !dirty then
      (dirty:=true; in_command:=false; handoff:=NONE; abort_command ())
    else let
      val action =
      let val _ = flush_source ()
          val src = String.concat (map (fn (tag,text) =>
            frame tag ^ frame text) (rev (!segments)))
          val ev = rev (!pending)
          val control = case !handoff of SOME (true,_) => true | _ => false
          val _ = if not control orelse
            (null ev andalso !writes = !command_writes andalso same_context ())
            then () else raise Unavailable "control command mutated state"
          val event_text = String.concat (map (fn (kind,name,_) =>
            frame kind ^ frame name) ev)
          val restored = if Context.restore_serial () <> !command_restores
                            andalso !writes = !command_writes
                         then find_history (Context.snapshot ()) else NONE
          val next = if control then !chain else case restored of
              SOME original => original
            | NONE => hash ["command-v1",!chain,src,event_text]
          fun update ("val",name,SOME value) = let
                val v = bump name
                val id = hash ["global-binding-v1",next,name,Int.toString v]
              in entries := Symtab.update
                (name,{name=name,value=value,version=v,id=id}) (!entries) end
            | update _ = ()
          val _ = app update ev
          val c = Context.snapshot ()
          val generation = Context.mutation_serial ()
          val _ = if PolyML.pointerEq (c,Context.snapshot ()) andalso
             generation=Context.mutation_serial () then ()
             else raise Unavailable "context changed during command"
          val _ = remember_history c next
          val action = !handoff
          val marker = case !active_command of
              SOME marker => marker
            | NONE => raise Unavailable "missing command marker"
      in chain:=next; env:=SOME c; serial:=generation; in_command:=false;
         marker:=Committed; active_command:=NONE;
         handoff:=NONE; delivering:=Option.isSome action; action end
      handle Interrupt =>
        (dirty:=true; in_command:=false; handoff:=NONE; abort_command ();
         raise Interrupt)
           | exn => (dirty:=true; in_command:=false; handoff:=NONE;
                     abort_command (); Exn.reraise exn)
    in case action of NONE => () | SOME (_,callback) =>
      let val result = Exn.capture (restore callback) ()
          val _ = delivering:=false
          val fresh = same_context () andalso not (!dirty)
          val _ = if fresh then () else dirty:=true
      in case result of Exn.Exn exn => (dirty:=true; Exn.reraise exn)
         | Exn.Res () => if fresh then ()
                         else raise Unavailable "handoff changed context"
      end
    end) ()
  val end_command = benchmark_track end_command_impl
  fun run text =
    let val index = ref 0
        val _ = begin_command ()
        val _ = if !in_command andalso not (!dirty) then ()
                else raise Unavailable "cannot enter observed command"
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
    else (case (Symtab.lookup (!entries) n,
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
     (case (Symtab.lookup (!entries) name,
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
