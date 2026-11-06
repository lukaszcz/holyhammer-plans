(* Fixture-only adapter; all-binding authority remains inside publication. *)
open HolKernel
structure PublicConsumer :>
sig
  val install : {boot:TheoryReader.bootstrap_receipt,
                 root:AllBindingAuthority.root, snapshot:string,
                 receipt:string, oracle:string, goal:Abbrev.goal} -> unit
  val test_small : {boot:TheoryReader.bootstrap_receipt,
                    root:AllBindingAuthority.root, snapshot:string,
                    receipt:string, oracle:string, goal:Abbrev.goal} -> unit
  val first : {goal:Abbrev.goal, goal_id:string,
               expected_names:string list} -> unit
  val verify_after : unit -> unit
end =
struct
  val pending = ref (NONE : (unit -> unit) option)
  fun install_with verify {boot,root,snapshot,receipt,oracle,goal} = let
    val _ = if Option.isSome (!pending) then raise Fail "pending oracle" else ()
    val acquired = ref NONE
    val _ = holyHammer.mash_initialize (fn ctx => let
      val state = AllBindingAuthority.restore root ctx snapshot receipt
      val _ = acquired := SOME state
    in state end)
    val restored = case !acquired of SOME state => state
      | NONE => raise Fail "authority did not return state"
    fun check state = verify {boot=boot,state=state,goal=goal,oracle=oracle}
    fun obligation () = (check restored; check (holyHammer.hh_learning_state ()))
    val _ = pending := SOME obligation
  in () end
  val install = install_with SourceCheck.check
  val test_small = install_with SourceCheck.test_small
  fun first {goal,goal_id,expected_names} = let
    val selection = holyHammer.select_mash goal [("mash",128)]
    val names = case holyHammer.selection_rankings selection of
        [("mash",128,names)] => names | _ => raise Fail "ranking shape"
    val _ = holyHammer.selection_check selection
    val _ = holyHammer.selection_resolve selection names
    val _ = if names=expected_names then () else raise Fail "ranking differs"
  in print ("PUBLIC_FIRST_RESOLVED\t" ^ goal_id ^ "\n");
     TextIO.flushOut TextIO.stdOut end
  fun verify_after () = case !pending of NONE => raise Fail "no pending oracle"
    | SOME obligation => (obligation (); pending := NONE;
        print "PUBLIC_POST_ORACLE_OK\n"; TextIO.flushOut TextIO.stdOut)
end
