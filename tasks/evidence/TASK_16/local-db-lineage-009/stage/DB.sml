(* ------------------------------------------------------------------------- *)
(*                                                                           *)
(*   A database of lemmas. This is currently accessible in the               *)
(*   following ways:                                                         *)
(*                                                                           *)
(*     - strings used to denote (part of) the name of the binding,           *)
(*       or the full name of the theory of interest. Case is not             *)
(*       significant.                                                        *)
(*                                                                           *)
(*     - a general matcher on the term structure of theorems.                *)
(*                                                                           *)
(*     - matching (higher order) on the term structure of theorems.          *)
(*                                                                           *)
(*     - looking up a specific theorem in a specific segment.                *)
(*                                                                           *)
(* ------------------------------------------------------------------------- *)

structure DB :> DB =
struct

open HolKernel DB_dtype;

val ERR = mk_HOL_ERR "DB";

(* Process-local, bounded event journal.  The DB slot remains context-owned;
   this separate journal deliberately does not roll back on Context.restore. *)
datatype local_event = NamedPut of string * string * thm * thminfo
  | NamedDelete of string * string
  | LocalPut of string * thm * thminfo
  | Unsupported of string
type local_journal = unit ref
val journal_owner : local_journal option ref = ref NONE
datatype held_event = HeldNamedPut of string * string * thm ref option ref * thminfo
  | HeldNamedDelete of string * string
  | HeldLocalPut of string * thm ref option ref * thminfo
  | HeldUnsupported of string
val journal_events : (held_event * IntInf.int) list ref = ref []
val journal_count = ref 0
val journal_bytes = ref 0
val journal_revision = ref (0:IntInf.int)
val journal_clean = ref true
val journal_test_failure : bool option ref = ref NONE
fun test_journal_fail_next interrupt = journal_test_failure:=SOME interrupt
val max_journal_events = 65536
val max_journal_bytes = 16777216
fun info_bytes ({loc,...}:thminfo) = case loc of
    Unknown => 0 | Located {scriptpath,...} => size scriptpath
fun event_bytes event = case event of
    NamedPut (thy,name,_,inf) => size thy + size name + info_bytes inf
  | NamedDelete (thy,name) => size thy + size name
  | LocalPut (name,_,inf) => size name + info_bytes inf
  | Unsupported name => size name
fun event_anchor event = case event of
    NamedPut (_,_,th,_) => SOME (ref th)
  | LocalPut (_,th,_) => SOME (ref th)
  | _ => NONE
fun hold event anchor = case (event,anchor) of
    (NamedPut (thy,name,_,inf),SOME a) =>
      HeldNamedPut (thy,name,Weak.weak (SOME a),inf)
  | (NamedDelete (thy,name),NONE) => HeldNamedDelete (thy,name)
  | (LocalPut (name,_,inf),SOME a) =>
      HeldLocalPut (name,Weak.weak (SOME a),inf)
  | (Unsupported name,NONE) => HeldUnsupported name
  | _ => raise Fail "journal anchor mismatch"
fun expose held = case held of
    HeldNamedPut (thy,name,weak,inf) =>
      Option.map (fn anchor => NamedPut (thy,name,!anchor,inf)) (!weak)
  | HeldNamedDelete (thy,name) => SOME (NamedDelete (thy,name))
  | HeldLocalPut (name,weak,inf) =>
      Option.map (fn anchor => LocalPut (name,!anchor,inf)) (!weak)
  | HeldUnsupported name => SOME (Unsupported name)
fun can_record event =
  if not (!journal_clean) then false else
    ((let val bytes=event_bytes event
      in if !journal_count >= max_journal_events orelse
            bytes > max_journal_bytes - !journal_bytes then
           (journal_clean:=false; false)
         else true end)
     handle Interrupt => (journal_clean:=false; raise Interrupt)
          | _ => (journal_clean:=false; false))
fun record_event event anchor delta =
  ((journal_revision := !journal_revision+1;
    if delta<>1 then journal_clean:=false
    else let val bytes=event_bytes event
         in journal_events := (hold event anchor,delta):: !journal_events;
            journal_count:= !journal_count+1;
            journal_bytes:= !journal_bytes+bytes;
            Option.app Weak.touch anchor end)
   handle Interrupt => (journal_clean:=false; raise Interrupt)
        | _ => journal_clean:=false)

fun local_journal_snapshot token =
  let fun gather [] acc = SOME (rev acc)
        | gather ((held,delta)::xs) acc =
            (case expose held of NONE => NONE
             | SOME event => gather xs ((event,delta)::acc))
  in case !journal_owner of SOME owner =>
      if PolyML.pointerEq (owner,token) andalso !journal_clean then
        Option.map (fn events => (!journal_revision,events))
          (gather (rev (!journal_events)) [])
      else NONE
    | NONE => NONE end
fun test_journal_forget_first () = let
  fun forget [] = false
    | forget ((held,_)::rest) = case held of
        HeldNamedPut (_,_,weak,_) => (weak:=NONE; true)
      | HeldLocalPut (_,weak,_) => (weak:=NONE; true)
      | _ => forget rest
in forget (!journal_events) end

fun indef_class2string Thm = "a theorem"
  | indef_class2string Axm = "an axiom"
  | indef_class2string Def = "a definition"

fun pdv_thm (pdv : public_data_value) = #1 pdv
fun dv_thm (dv : data_value) : thm = #1 dv
fun dv_class (dv : data_value) : class = #class (#2 dv)
fun dv_isprivate (dv : data_value) = #private (#2 dv)

fun dataName (((_, nm), _) : 'a named) = nm
fun dataThy (((thy, _), _) : 'a named) = thy
fun data_isprivate (nms, dv) = dv_isprivate dv
fun dataNameEq s d = dataName d = s


(*---------------------------------------------------------------------------
   Map keys to canonical case
 ---------------------------------------------------------------------------*)

val toLower = CharVector.map Char.toLower

(*---------------------------------------------------------------------------
     Persistence: bindl is used to populate the database when a theory
     is loaded.
 ---------------------------------------------------------------------------*)

(* the keys are lower-cased, but the data also stores the keys, and there
   the key information is kept in its original case *)

fun updexisting key f m =
    case Symtab.lookup m key of
        NONE => m
      | SOME v => Symtab.update (key, f v) m

(* the submap is a map from lowercased item-name to those items with the
   same name.  There is a list of them because item-names are really
   case-sensitive *)
type submap = data list Symtab.table
val empty_sdata_map : submap = Symtab.empty
(* the dbmap contains:
    - a map from theory-name to a submap (as above)
*)
datatype dbmap = DB of { namemap : submap Symtab.table,
                         revmap : location list Termtab.table,
                         localmap : (thm * thminfo) Symtab.table,
                         anchors : thm ref Symtab.table
                       }

fun namemap (DB{namemap,...}) = namemap
fun revmap (DB{revmap,...}) = revmap
fun localmap (DB{localmap,...}) = localmap
fun updnamemap f (DB{namemap,revmap,localmap,anchors}) =
    DB {namemap = f namemap, revmap = revmap, localmap = localmap,
        anchors=anchors}
fun updrevmap f (DB{namemap,revmap,localmap,anchors}) =
    DB {namemap = namemap, revmap = f revmap, localmap=localmap,
        anchors=anchors}
fun updlocalmap f (DB{namemap,revmap,localmap,anchors}) =
    DB {namemap = namemap, revmap = revmap, localmap = f localmap,
        anchors=anchors}
fun updanchors f (DB{namemap,revmap,localmap,anchors}) =
    DB {namemap=namemap,revmap=revmap,localmap=localmap,anchors=f anchors}
fun anchor_frame s = Int.toString (size s) ^ ":" ^ s
fun event_anchor_key event = case event of
    NamedPut (thy,name,_,_) => SOME ("N" ^ anchor_frame thy ^ anchor_frame name)
  | NamedDelete (thy,name) => SOME ("N" ^ anchor_frame thy ^ anchor_frame name)
  | LocalPut (name,_,_) => SOME ("L" ^ anchor_frame name)
  | Unsupported _ => NONE
fun attach_anchor event anchor db = case (event,event_anchor_key event,anchor) of
    (NamedDelete _,SOME key,NONE) => updanchors (Symtab.delete_safe key) db
  | (_,SOME key,SOME a) => updanchors (Symtab.update (key,a)) db
  | _ => db

fun add_to_submap m (newdata as ((s1, s2), x)) =
    let val s2key = toLower s2
        val oldvalue = case Symtab.lookup m s2key of
                           NONE => []
                         | SOME items => items
    in
      Symtab.update
        (s2key, newdata :: List.filter (not o dataNameEq s2) oldvalue) m
    end

fun insert_localmap_into_namemap thyname ltab nmap =
    let
      val sm0 = case Symtab.lookup nmap thyname of
                    NONE => empty_sdata_map
                  | SOME sm0 => sm0
      fun foldthis (thname, th_thi) sm0 =
          add_to_submap sm0 ((thyname,thname), th_thi)
      val sm = Symtab.fold foldthis ltab sm0
    in
      Symtab.update (thyname, sm) nmap
    end

fun allnamemap cthy d =
    insert_localmap_into_namemap cthy (localmap d) (namemap d)

val empty_dbmap = DB {namemap = Symtab.empty,
                      localmap = Symtab.empty, revmap = Termtab.empty,
                      anchors = Symtab.empty}

local val db_slot : dbmap Context.Data.slot =
          Context.Data.new {name = "postkernel.DB",
                            empty = empty_dbmap,
                            pp = fn _ => "<DB>"}
      fun lemmas_in context = Context.Data.get db_slot context
      fun lemmas() = lemmas_in (Context.snapshot())
      val put_db = Context.Data.write db_slot
      fun upd_db event f = case !journal_owner of
          NONE => Context.Data.modify db_slot f
        | SOME _ => Thread_Attributes.uninterruptible
          (fn restore_attributes => fn () => let
            val allowed=can_record event
            val anchor=if allowed then event_anchor event else NONE
            val before_serial = Context.mutation_serial ()
            val result = Exn.capture (restore_attributes
              (fn () => Context.Data.modify db_slot
                (fn db => if allowed then attach_anchor event anchor (f db)
                          else f db))) ()
            val after_serial = Context.mutation_serial ()
            val _ = case result of
                Exn.Res () =>
                  (case !journal_test_failure of
                     NONE => if allowed then
                       record_event event anchor (after_serial-before_serial)
                       else ()
                   | SOME interrupt => (journal_test_failure:=NONE;
                       journal_clean:=false;
                       if interrupt then raise Interrupt else raise Fail "injected"))
              | Exn.Exn _ => journal_clean:=false
          in Exn.release result end) ()
      fun functional_bindl_names thy blist namemap =
          (* used when a theory is loaded from disk *)
          let val submap =
                  case Symtab.lookup namemap thy of
                    NONE => empty_sdata_map
                  | SOME m => m
              fun foldthis ((n,th,info), m) =
                  add_to_submap m ((thy,n), (th,info))
              val submap' = List.foldl foldthis submap blist
          in
            Symtab.update (thy, submap') namemap
          end
      fun functional_bindl_revmap thy blist revmap =
          List.foldl
            (fn ((n,th,i), A) =>
                Termtab.cons_list(concl th,Stored {Thy = thy,Name = n}) A)
            revmap
            blist
      fun functional_bindl db thy blist =
          db |> updnamemap (functional_bindl_names thy blist)
             |> updrevmap (functional_bindl_revmap thy blist)

      fun purge_stale_bindings thyname =
          let
            fun foldthis (n, datas : data list) m =
                let
                  val data' = List.filter(fn (_, (th, _)) => uptodate_thm th)
                                         datas
                in
                  Symtab.update (n, data') m
                end
            fun purge_stale ttab =
                Termtab.fold
                  (fn (t,d) => fn A =>
                      if uptodate_term t then Termtab.update (t,d) A else A)
                  ttab Termtab.empty
          in
            upd_db (Unsupported ("purge:" ^ thyname)) (fn db =>
              db |> updnamemap
                      (updexisting thyname
                         (fn sm => Symtab.fold foldthis sm empty_sdata_map))
                 |> updrevmap purge_stale)
          end

      fun delete_binding bnm =
          let
            val ct = current_theory()
            fun smdelbinding bnm sm =
                case Symtab.lookup sm (toLower bnm) of
                    NONE => sm
                  | SOME datas =>
                    Symtab.update
                      (toLower bnm,
                       List.filter(not o dataNameEq bnm) datas) sm
          in
            upd_db (NamedDelete (ct,bnm))
              (updnamemap (updexisting ct (smdelbinding bnm)))
          end

      fun hook thydelta =
          let
            open TheoryDelta
            fun flat (n,(th,i)) = (n,th,i)
          in
            case thydelta of
                NewBinding nb =>
                (
                  if Theory.is_temp_binding (#1 nb) then ()
                  else
                    let val (n,(th,info))=nb
                        val thy=current_theory ()
                    in upd_db (NamedPut (thy,n,th,info)) (fn db =>
                              functional_bindl db thy [flat nb]) end
                )
              | DelBinding s => delete_binding s
              | UpdBinding(s,{old,new,thm}) =>
                if Theory.is_temp_binding s then ()
                else let val thy=current_theory ()
                     in upd_db (NamedPut (thy,s,thm,new)) (fn db =>
                               functional_bindl db thy [(s,thm,new)]) end
              | ExportTheory s => purge_stale_bindings s
              | _ => ()
          end
      val _ = Theory.register_hook("DB", hook)
in
fun bindl thy blist = upd_db (Unsupported ("bindl:" ^ thy))
  (fn db => functional_bindl db thy blist)
fun revlookup th = Termtab.lookup_list (revmap (lemmas())) (concl th)
(*---------------------------------------------------------------------------
    To the database representing all ancestor theories, add the
    entries in the current theory segment.
 ---------------------------------------------------------------------------*)
fun CT() = lemmas()
fun CT_in context = lemmas_in context

fun store_local private s th =
    upd_db (LocalPut (s,th,private)) (fn db =>
              db |> updlocalmap (Symtab.update(s,(th,private)))
                 |> updrevmap (Termtab.cons_list(concl th, Local s)))
fun local_bindings_in context = Symtab.dest (localmap (lemmas_in context))
fun start_local_journal () =
  let val db=lemmas ()
      val current=current_theory ()
      val named = case Symtab.lookup (namemap db) current of NONE => []
        | SOME m => Symtab.fold (fn (_,xs) => fn acc => xs @ acc) m []
  in if Option.isSome (!journal_owner) orelse not (null named) orelse
        not (null (Symtab.dest (localmap db))) then NONE
     else let val token=ref () in journal_owner:=SOME token; SOME token end end
fun local_thm s = case Symtab.lookup (localmap (lemmas())) s of
                      NONE => NONE
                    | SOME (th,{private,...}:thminfo) =>
                      if private then NONE else SOME th

end (* local *)



(*---------------------------------------------------------------------------
     Misc. support
 ---------------------------------------------------------------------------*)

val occurs = String.isSubstring

fun norm_thyname "-" = current_theory()
  | norm_thyname s = s;
fun norm_thyname_in context "-" = Theory.current_theory_in context
  | norm_thyname_in _ s = s


(*---------------------------------------------------------------------------
     thy  : All entries in a specified theory
     find : Look up something by name fragment
 ---------------------------------------------------------------------------*)

fun thy_in context s =
    let
      val DB{namemap,...} = CT_in context
    in
      case Symtab.lookup namemap (norm_thyname_in context s) of
          NONE => []
        | SOME m => Symtab.fold (fn (_, datas) => fn A => datas @ A) m []
    end
fun thy s = thy_in (Context.snapshot()) s

fun findpred pat =
    let
        val pat = toLower pat
        open DBSearchParser
    in
        contains_regexp pat o toLower
    end

fun find0 incprivatep s =
    let
      val DB{namemap,...} = CT()
      val check = findpred s (* pre-compiles regexp *)
      fun subfold (k, vs) acc =
          if check k then
            (if incprivatep then vs
             else List.filter (fn (_, (_, {private=p,...})) => not p) vs) @
            acc
          else acc
      fun fold (_, m) acc = Symtab.fold_rev subfold m acc
    in
      Symtab.fold_rev fold namemap []
    end

fun find s = List.map drop_private (find0 false s)
val find_all = find0 true

(*---------------------------------------------------------------------------
      Look up something by matching. Parameterized by the matcher.
 ---------------------------------------------------------------------------*)

fun matchp0 incprivate P thylist =
    let fun data_P (_, (th, {private,...})) =
            (incprivate orelse not private) andalso P th
        fun subfold (k, v) acc = List.filter data_P v @ acc
        val curr = current_theory()
    in
      case thylist of
        [] => let fun fold (_, m) acc = Symtab.fold_rev subfold m acc
              in
                Symtab.fold_rev fold (allnamemap curr (CT())) []
              end
      | _ => let val db = allnamemap curr (CT())
                 fun fold (thyn, acc) =
                     case Symtab.lookup db (norm_thyname thyn) of
                       NONE => acc
                     | SOME m => Symtab.fold_rev subfold m acc
             in
               List.foldr fold [] thylist
             end
    end

val match_primitive = ho_match_term [] empty_tmset

fun matchp P thys = map drop_private $ matchp0 false P thys
fun matcher f thyl pat =
  matchp (fn th => can (find_term (can (f pat))) (concl th)) thyl;

fun match thys pat = matcher match_primitive thys pat
val apropos = match [];

(* matches : term -> thm -> bool
  tests whether theorem matches pattern *)
fun matches pat th =
  can (find_term (can (match_primitive pat))) (concl th) ;

(* dtc': auxiliary function used by dest_polarity *)
fun dtc' (t : term) =
    let val {Thy, Name, ...} = dest_thy_const t in
        SOME (Thy, Name)
    end handle HOL_ERR _ => NONE

(* -------------------------------------------------------------------------- *)
(* dest_polarity:                                                             *)
(*                                                                            *)
(* The general idea of this function is to split a term into its conclusion   *)
(* and its premises.                                                          *)
(*                                                                            *)
(* This function will be used to allow the user to search for theorems        *)
(* matching a certain pattern in either the premises or in the conclusion.    *)
(*                                                                            *)
(* More precisely, it splits a term into a set of "positive" terms and        *)
(* "negative" terms. (Thanks to Michael Norrish for this idea. I'm not sure   *)
(* whether or not he himself got the idea from someplace else). This is a     *)
(* general notion of premises and conclusions that is more robust than an     *)
(* intuitive understanding. For example, in the equation (a ==> b) ==> c,     *)
(* at first glance, b appears to be the conclusion of an implication operator.*)
(* However, in this case, it makes more sense to treat b as a premise, since  *)
(* the implication it is a conclusion of is itself the premise of another     *)
(* implication. In particular, if you knew b, then you would immediately also *)
(* know (a ==> b), thus, you would have a premise to the equation. Similarly, *)
(* whereas 'a' appears at first glance to be a premise, in fact, it makes     *)
(* more sense to treat it as a conclusion. Knowing 'a' doesn't directly help  *)
(* in proving c, but if you know ~c, then you can derive 'a', since           *)
(* (a ==> b) ==> F can only be true if (a ==> b) is false, and (a ==> b) is   *)
(* only false if 'a' is true and b is false.                                  *)
(*                                                                            *)
(* My understanding of the notion of positive terms and negative terms is     *)
(* incomplete and more rigour could probably be applied. However, this is     *)
(* sufficient for the application of searching for theorems.                  *)
(*                                                                            *)
(* In this notion, "positive" terms are essentially those which are           *)
(* un-negated in the conclusion to the expression, and "negative" terms are   *)
(* essentially those which are negated in the conclusion to the expression.   *)
(* That is, "p" is positive whereas "~p" is negative.                         *)
(*                                                                            *)
(* This derives from the fact that a ==> b can be transformed into b \/ ~a.   *)
(*                                                                            *)
(* Also, given the theorem a ==> b, which has 'a' as a premise, we can use    *)
(* the contrapositive to derive a theorem with ~a as a conclusion. Similarly, *)
(* if we have 'b' as a conclusion, we can use the contrapositive to derive a  *)
(* theorem with ~b as a premise. Thus, premises are in some sense essentially *)
(* negated conclusions.                                                       *)
(*                                                                            *)
(* -------------------------------------------------------------------------- *)
(*                                                                            *)
(* The function is defined recursively as follows:                            *)
(*                                                                            *)
(* Terms which cannot be broken down further (or unrecognised terms) are      *)
(* treated as positive.                                                       *)
(*                                                                            *)
(* Applying a not swaps the positive and negative terms.                      *)
(*                                                                            *)
(* An implication will retain the polarity of the terms in the conclusion to  *)
(* the implication, and swap the polarity of the terms in the premise to the  *)
(* implication.                                                               *)
(*                                                                            *)
(* An 'and' statement will retain the polarity of its operands. Note that an  *)
(* 'and' statement in the outermost layer can be treated as essentially being *)
(* two separate theorems, which helps to motivate this treatment.             *)
(*                                                                            *)
(* An 'or' statement will retain the polarity of its operands.                *)
(*                                                                            *)
(* A 'forall' statement or an 'exists' statement will retain the polarity of  *)
(* its operands.                                                              *)
(*                                                                            *)
(* Unrecognised terms are treated as positive.                                *)
(*                                                                            *)
(* Thanks to Michael Norrish for writing some of the code used by this        *)
(* function.                                                                  *)
(*                                                                            *)
(* Term -> Term List * Term List                                              *)
(*                                                                            *)
(* The first term list contains the positive terms, while the second term     *)
(* list contains the negative terms.                                          *)
fun dest_polarity (t : term) : term list * term list =
    let
        val (f, xs) = strip_comb t
    in
        case (dtc' f) of
        SOME ("bool", "~") =>
            (let
                val inner_term = hd xs
                val recursive_result = dest_polarity inner_term
                val (positive_terms, negative_terms) = recursive_result
            in
                (negative_terms, positive_terms)
            end)
        | SOME ("min", "==>") =>
            (let
                val antecedent = el 1 xs
                val consequent = el 2 xs
                val ant_recursive_result = dest_polarity antecedent
                val con_recursive_result = dest_polarity consequent
                val (ant_pos, ant_neg) = ant_recursive_result
                val (con_pos, con_neg) = con_recursive_result
            in
                (ant_neg @ con_pos, ant_pos @ con_neg)
            end)
        | SOME ("bool", "/\\") =>
            (let
                val term1 = el 1 xs
                val term2 = el 2 xs
                val recursive_result_1 = dest_polarity term1
                val recursive_result_2 = dest_polarity term2
                val (pos_1, neg_1) = recursive_result_1
                val (pos_2, neg_2) = recursive_result_2
            in
                (pos_1 @ pos_2, neg_1 @ neg_2)
            end)
        | SOME ("bool", "\\/") =>
            (let
                val term1 = el 1 xs
                val term2 = el 2 xs
                val recursive_result_1 = dest_polarity term1
                val recursive_result_2 = dest_polarity term2
                val (pos_1, neg_1) = recursive_result_1
                val (pos_2, neg_2) = recursive_result_2
            in
                (pos_1 @ pos_2, neg_1 @ neg_2)
            end)
        | SOME ("bool", "!") =>
            (let
                val quantified_term = hd xs
                val recurse_on_term = (case (total dest_abs quantified_term) of
                    NONE => quantified_term
                    | SOME (_, bound_term) => bound_term)
                val recursive_result = dest_polarity recurse_on_term
            in
                recursive_result
            end)
        | SOME ("bool", "?") =>
            (let
                val quantified_term = hd xs
                val recurse_on_term = (case (total dest_abs quantified_term) of
                    NONE => quantified_term
                    | SOME (_, bound_term) => bound_term)
                val recursive_result = dest_polarity recurse_on_term
            in
                recursive_result
            end)
        | _ => ([t], [])
    end;

fun polarity_match (polarity : bool) (match_term : term) (th : thm) =
    (let
      val theorem_term = concl th
      val polarity_terms = dest_polarity theorem_term
      val match_predicate = can ((ho_match_term [] empty_tmset) match_term)
      val match_results = map (can (find_term match_predicate)) (if polarity then fst polarity_terms else snd polarity_terms)
    in
         List.exists (fn x => x) match_results
    end)

fun polarity_search (polarity : bool) (match_term : term) =
    matchp (polarity_match polarity match_term) []

fun apropos_in pat dbdata =
  List.filter (fn (_, pdv) => matches pat $ pdv_thm pdv) dbdata

fun find_in s = let
    val check = findpred s
in List.filter (check o dataName)
end

fun listDB_in context =
    let fun subfold (_,v) acc = v @ acc
        fun fold (_, m) acc = Symtab.fold_rev subfold m acc
    in
      Symtab.fold_rev fold (namemap (CT_in context)) []
    end
fun listDB () = listDB_in (Context.snapshot())

fun listPublicDB() =
    let
      fun subfold (_,dvs) acc =
          let
            val dvs' =
                List.mapPartial (fn d => if data_isprivate d then NONE
                                         else SOME (drop_private d))
                                dvs
          in
            dvs' :: acc
          end
      fun fold (_, m) acc = Symtab.fold_rev subfold m acc
    in
      List.concat (Symtab.fold_rev fold (namemap (CT())) [])
    end

fun selectDB sels =
    let
      fun selfn (SelTM pat) = apropos_in pat
        | selfn (SelNM s) = find_in s
        | selfn (SelTHY s) = List.filter (equal (norm_thyname s) o dataThy)
      fun recurse sels d =
          case sels of
              [] => d
            | s::rest => recurse rest (selfn s d)
    in
      recurse sels (listPublicDB())
    end


(*---------------------------------------------------------------------------
      Some other lookup functions
 ---------------------------------------------------------------------------*)

fun thm_class_from origf normthy db thy name = let
  val thy = normthy thy
  val nosuchthm = ("theorem "^thy^"$"^name^" not found")
  val thymap = case Symtab.lookup db thy of
                   SOME m => m
                 | NONE => raise ERR origf ("no such theory: "^thy)
  val result = case Symtab.lookup thymap (toLower name) of
                   SOME r => r
                 | NONE => raise ERR origf nosuchthm
in
  case filter (equal (thy,name) o fst) result of
    [(_,p)] => p
  | [] => raise ERR origf nosuchthm
  | other => raise ERR origf
                       ("multiple things in theory "^thy^" with name "^name)
end

fun thm_class origf thy name =
  thm_class_from origf norm_thyname (namemap (CT())) thy name

fun fetch s1 s2 = #1 (thm_class "fetch" s1 s2);
fun fetch_in context s1 s2 =
  #1 (thm_class_from "fetch" (norm_thyname_in context)
        (namemap (CT_in context)) s1 s2)
fun fetch_knm{Thy,Name} = fetch Thy Name
fun lookup {Thy,Name} = Lib.total (thm_class "lookup" Thy) Name
fun lookup_in context {Thy,Name} =
  Lib.total
    (thm_class_from "lookup_in" (norm_thyname_in context)
      (namemap (CT_in context)) Thy) Name

(* Register bool constants in the kernel on theory load.
   During the initial build, boolScript.sml calls Thm.register_* directly.
   This hook ensures the constants are also registered when boolTheory is
   loaded from disk in a child session. register_* is idempotent, so it is
   safe for both paths to fire. *)
val _ = Theory.register_hook (
      "Thm.register_bool_constants",
      fn TheoryDelta.TheoryLoaded "bool" =>
         (Thm.register_T (fetch "bool" "T_DEF");
          Thm.register_forall (fetch "bool" "FORALL_DEF");
          Thm.register_exists (fetch "bool" "EXISTS_DEF");
          Thm.register_F (fetch "bool" "F_DEF");
          Thm.register_neg (fetch "bool" "NOT_DEF");
          Thm.register_conj (fetch "bool" "AND_DEF");
          Thm.register_disj (fetch "bool" "OR_DEF");
          Thm.register_type_definition (fetch "bool" "TYPE_DEFINITION"))
       | _ => ()
    )

fun thm_of ((_,n),dv) = (n,dv_thm dv);
fun is x (_,dv) = (dv_class dv=x)

val thms        = List.map thm_of o thy
val theorems    = List.map thm_of o Lib.filter (is Thm) o thy
val definitions = List.map thm_of o Lib.filter (is Def) o thy
val axioms      = List.map thm_of o Lib.filter (is Axm) o thy

fun theorem s = let
  val dv = thm_class "theorem" "-" s
  val c = dv_class dv
in
  if c = Thm then dv_thm dv
  else raise ERR "theorem" ("No theorem in current theory of name "^s^
                            " (but there is "^indef_class2string c^")")
end

fun definition s = let
  val dv = thm_class "definition" "-" s
  val c = dv_class dv
in
  if c = Def then dv_thm dv
  else raise ERR "theorem" ("No definition in current theory of name "^s^
                            " (but there is "^indef_class2string c^")")
end

fun axiom s = let
  val dv = thm_class "axiom" "-" s
  val c = dv_class dv
in
  if c = Axm then dv_thm dv
  else raise ERR "axiom" ("No axiom in current theory of name "^s^
                          " (but there is "^indef_class2string c^")")
end

fun dest_theory s =
 let val thyname = if s = "-" then Theory.current_theory () else s
 in
   THEORY (thyname,
    {types = rev (Theory.types thyname),
     consts = rev (map dest_const (Theory.constants thyname)),
     parents = Theory.parents thyname,
     axioms = axioms thyname,
     definitions = definitions thyname,
     theorems = theorems thyname})
 end
 handle e => raise ERR "dest_theory" (Lib.quote s^" is not a known theory");

(* Derived search functions *)
fun find_consts_thy thl t =
  let
    val theConsts = List.concat (List.map constants thl)
  in
    List.filter (can (match_type t) o type_of) theConsts
end

(* The call to find_consts_thy is hidden under a fun binding to make sure that
  the theory list is constructed properly and not captured in a closure *)
fun find_consts t = find_consts_thy ("-" :: ancestry "-") t;

end
