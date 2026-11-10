(* Trusted caller-serialized fixture. No unrestricted ML authority. *)
structure hhLocalWitness :>
sig
  type recorder
  type witness
  val start : TheoryReader.bootstrap_receipt -> recorder option
  val test_fail_start : bool option -> unit
  val test_interrupt_after_start : unit -> unit
  val capture : recorder -> witness option
  val fresh : witness -> bool
  val lineage : witness -> string option
  val named : witness -> string -> Thm.thm option
  val local_thm : witness -> string -> Thm.thm option
end =
struct
  open HolKernel
  exception Unavailable
  (* IDs certify DB authority; theorem/info still drive exact lineage bytes. *)
  type item = thm * DB.thminfo * DB.binding_id
  datatype recorder = R of {boot:TheoryReader.bootstrap_receipt,
    journal:DB.local_journal}
  datatype witness = W of {recorder:recorder, context:Context.t,
    serial:IntInf.int, restores:IntInf.int, revision:IntInf.int,
    command:string, digest:string,
    named:(string * item) list, locals:(string * item) list}
  val started : (recorder * Context.t * IntInf.int * string) option ref =
    ref NONE
  val fail_start : bool option ref = ref NONE
  val interrupt_after_start = ref false
  fun test_fail_start value = fail_start := value
  fun test_interrupt_after_start () = interrupt_after_start := true
  fun same_context (left:Context.t,right:Context.t) =
    Context.snapshot_key left=Context.snapshot_key right
  fun frame s = Int.toString (size s) ^ ":" ^ s
  fun seq xs = String.concat (map frame xs)
  fun sha text = case TheorySHA256.digest text of
      SOME digest => digest
    | NONE => raise Unavailable
  fun info ({private,loc,class}:DB.thminfo) = let
    val location = case loc of DB.Unknown => seq ["unknown"]
      | DB.Located {scriptpath,linenum,exact} =>
          seq ["located",scriptpath,Int.toString linenum,Bool.toString exact]
    val cls = case class of DB.Thm => "thm" | DB.Axm => "axiom"
                           | DB.Def => "def"
  in seq [Bool.toString private,location,cls] end
  fun start boot = let
    val root=TheoryReader.bootstrap_digest boot
    val current=Context.snapshot ()
    val serial=Context.mutation_serial ()
    val _ = if TheoryReader.bootstrap_current boot andalso
                  hhGlobalObserver.root_matches root andalso
                  same_context(current,Context.snapshot ()) andalso
                  serial=Context.mutation_serial () then ()
            else raise Unavailable
    fun same_start () = hhGlobalObserver.root_matches root andalso
      same_context(current,Context.snapshot ()) andalso
      serial=Context.mutation_serial ()
    val restores=Context.restore_serial ()
  in Thread_Attributes.uninterruptible (fn _ => fn () =>
    case !started of
      SOME (recorder,old,stamp,oldroot) =>
        if oldroot=root andalso same_context (old,current) andalso
           stamp=serial andalso same_start () then SOME recorder else NONE
    | NONE =>
        (case DB.start_local_journal () of
           NONE => NONE
         | SOME journal =>
             let
               fun acquire () =
                 let val _ = case !fail_start of
                       NONE => ()
                     | SOME interrupt => (fail_start := NONE;
                         if interrupt then raise Interrupt
                         else raise Fail "injected start failure")
                     val _ = if same_start () andalso
                       restores=Context.restore_serial () then ()
                       else raise Unavailable
                     val recorder = R {boot=boot,journal=journal}
                 in recorder end
               val result = Exn.capture acquire ()
             in case result of
                  Exn.Exn exn =>
                    (ignore (DB.cancel_empty_local_journal journal);
                     Exn.reraise exn)
                | Exn.Res recorder =>
                    (started := SOME (recorder,current,serial,root);
                     if !interrupt_after_start then
                       (interrupt_after_start := false; raise Interrupt)
                     else SOME recorder)
             end)) () end
  handle Interrupt => raise Interrupt | _ => NONE
  fun current (R {boot,journal}) context serial restores command revision =
    same_context(context,Context.snapshot ()) andalso
    serial=Context.mutation_serial () andalso
    restores=Context.restore_serial () andalso
    TheoryReader.bootstrap_current boot andalso
    hhGlobalObserver.root_matches (TheoryReader.bootstrap_digest boot) andalso
    hhGlobalObserver.context_lineage ()=SOME command andalso
    (case DB.local_journal_snapshot_with_ids journal of
       SOME (r,_) => r=revision | NONE => false) andalso
    same_context(context,Context.snapshot ()) andalso
    serial=Context.mutation_serial ()
  fun same_entries (left,right) =
    length left=length right andalso ListPair.all
      (fn ((n,(_,inf,id)),(m,(_,inf',id'))) => n=m andalso inf=inf' andalso
        DB.same_binding_id(id,id')) (left,right)
  fun capture (recorder as R {boot,journal}) = let
    val context=Context.snapshot ()
    val serial=Context.mutation_serial ()
    val restores=Context.restore_serial ()
    val command=case hhGlobalObserver.context_lineage () of
        SOME x => x | NONE => raise Unavailable
    val (revision,events)=case DB.local_journal_snapshot_with_ids journal of
        SOME x => x | NONE => raise Unavailable
    val _ = if current recorder context serial restores command revision then ()
            else raise Unavailable
    val thy=Theory.current_theory_in context
    val expected_named=ref (Redblackmap.mkDict String.compare)
    val expected_local=ref (Redblackmap.mkDict String.compare)
    val budget=ref (64*1024*1024)
    fun bounded xs = let
      val text=seq xs
      val _ = if size text <= !budget then budget:= !budget-size text
              else raise Unavailable
    in text end
    fun item name (th,inf,_) =
      bounded [name,hhGlobalObserver.theorem_identity th,info inf]
    fun remove dict name = case Redblackmap.peek (!dict,name) of
        NONE => () | SOME _ => dict:= #1 (Redblackmap.remove(!dict,name))
    fun event ((kind,binding_id),delta) = let
      val _ = if delta=1 then () else raise Unavailable
      fun id () = case binding_id of SOME id=>id | NONE=>raise Unavailable
    in case kind of
      DB.NamedPut (owner,name,th,inf) =>
        if owner<>thy then raise Unavailable else
        (expected_named:=Redblackmap.insert(!expected_named,name,(th,inf,id()));
         bounded ["named-put",owner,item name (th,inf,id()),
           IntInf.toString delta])
    | DB.NamedDelete (owner,name) =>
        if owner<>thy orelse Option.isSome binding_id then raise Unavailable
        else
        (remove expected_named name;
         bounded ["named-delete",owner,name,IntInf.toString delta])
    | DB.LocalPut (name,th,inf) =>
        (expected_local:=Redblackmap.insert(!expected_local,name,(th,inf,id()));
         bounded ["local-put",item name (th,inf,id()),IntInf.toString delta])
    | DB.Unsupported _ => raise Unavailable end
    val event_text=map event events
    fun named_add (((owner,name),(th,inf)),dict) =
      if owner<>thy orelse Option.isSome (Redblackmap.peek(dict,name)) then
        raise Unavailable else
      case DB.binding_id_in context {Thy=owner,Name=name} of
          SOME id => Redblackmap.insert(dict,name,(th,inf,id))
        | NONE => raise Unavailable
    val names=Redblackmap.listItems
      (foldl named_add (Redblackmap.mkDict String.compare)
             (DB.thy_in context "-"))
    fun local_add ((name,(th,inf)),dict) =
      if Option.isSome (Redblackmap.peek(dict,name)) then raise Unavailable
      else case DB.local_binding_id_in context name of
          SOME id => Redblackmap.insert(dict,name,(th,inf,id))
        | NONE => raise Unavailable
    val locals=Redblackmap.listItems
      (foldl local_add (Redblackmap.mkDict String.compare)
             (DB.local_bindings_in context))
    val _ = if same_entries (names,Redblackmap.listItems (!expected_named))
               andalso
               same_entries (locals,Redblackmap.listItems (!expected_local))
            then () else raise Unavailable
    fun render (name,(th,inf,id)) =
      if Theory.uptodate_thm_in context th then item name (th,inf,id)
      else raise Unavailable
    val imports = case TheoryReader.bootstrap_lineage boot of
        SOME digest => digest | NONE => raise Unavailable
    val payload=bounded ["local-db-lineage-v2",
      TheoryReader.bootstrap_digest boot,imports,
      command,thy,seq event_text,seq (map render names),seq (map render locals)]
    val digest=sha payload
    val _ = if current recorder context serial restores command revision then ()
            else raise Unavailable
  in SOME (W {recorder=recorder,context=context,serial=serial,restores=restores,
              revision=revision,
              command=command,digest=digest,named=names,locals=locals}) end
  handle Interrupt => raise Interrupt | _ => NONE
  fun fresh (W {recorder,context,serial,restores,revision,command,...}) =
    current recorder context serial restores command revision
    handle Interrupt => raise Interrupt | _ => false
  fun lineage (w as W {digest,...}) = if fresh w then SOME digest else NONE
  fun lookup entries name = Option.map (fn (_,(th,_,_))=>th)
    (List.find (fn (n,_) => n=name) entries)
  fun named (w as W {named,...}) name =
    if fresh w then lookup named name else NONE
  fun local_thm (w as W {locals,...}) name =
    if fresh w then lookup locals name else NONE
end
