val _ = load "hhLearnDelta";
val _ = load "GlobalObserver";
val _ = load "ExpectedImports";
structure NamespaceFreshnessSelftest =
struct
open HolKernel boolLib testutils
structure D = hhLearnDelta
fun grouped_update owner witness old observation =
  D.prototype_grouped_update owner witness old NONE observation
fun check s b = (tprint s; if b then OK () else die s)
val boot = case TheoryReader.bootstrap_seal ExpectedImports.names of
    SOME b => b | NONE => raise Fail "bootstrap seal unavailable"
val _ = GlobalObserver.start boot
val name = "hh16_owner_global"
val _ = GlobalObserver.run "val hh16_owner_global = TRUTH;"
val token = case GlobalObserver.capture name of SOME t => t
  | NONE => raise Fail "observed namespace token unavailable"
val theorem = case GlobalObserver.resolve token of SOME t => t
  | NONE => raise Fail "observed theorem unavailable"
val initial = case #lookupVal PolyML.globalNameSpace name of SOME x => x
  | NONE => raise Fail "initial namespace binding missing"
fun namespace_fresh () = GlobalObserver.observed_fresh token andalso
  (case #lookupVal PolyML.globalNameSpace name of
     SOME x => PolyML.pointerEq (x,initial) | NONE => false)
val environment = Context.snapshot ()
val serial = Context.mutation_serial ()
val ctx = D.context {environment=environment,compatibility="fixed",schema="schema",
  facts=[("namespace_tagTheory.hh16_owner_global",theorem)]}
val obs = case D.human ctx {subject=D.Anonymous,theorem=theorem,features=["x"],
    dependencies=SOME ["namespace_tagTheory.hh16_owner_global"],
    original_count=1,definition=false,provenance="observed"} of
    D.Verified v => v | _ => raise Fail "verified observation unavailable"
val authority = [("witness","fixed")]
val empty = D.prototype_grouped_empty ctx authority namespace_fresh
val (owner,outcome) = grouped_update empty "witness" "fixed" obs
val _ = check "certified initial namespace binding is active"
  (outcome=D.Accepted andalso #active (D.usage (D.prototype_grouped_projection owner))=1)
val path = valOf (OS.Process.getEnv "HH16_PATH") ^ ".namespace"
val _ = D.prototype_grouped_save path owner
val saved = D.prototype_grouped_load authority ctx namespace_fresh path
val _ = check "false caller witness fails closed"
  ((D.prototype_grouped_empty ctx authority (fn () => false); false)
   handle D.PrototypeFailure (D.Unauthorized _) => true | _ => false)
val _ = check "failing caller witness fails closed"
  ((D.prototype_grouped_empty ctx authority (fn () => raise Fail "bad"); false)
   handle D.PrototypeFailure (D.Unauthorized _) => true | _ => false)
val _ = check "witness interrupt propagates"
  ((D.prototype_grouped_empty ctx authority (fn () => raise Interrupt); false)
   handle Interrupt => true | _ => false)
val _ = GlobalObserver.run "val hh16_owner_global = TRUTH;"
val _ = check "real theorem rebind leaves HOL Context unchanged"
  (PolyML.pointerEq (environment,Context.snapshot ()) andalso
   serial=Context.mutation_serial ())
val _ = check "observed theorem token rejects rebinding"
  (not (GlobalObserver.observed_fresh token) andalso not (namespace_fresh ()))
val _ = check "namespace rebind invalidates grouped projection"
  ((D.prototype_grouped_projection saved; false)
   handle D.PrototypeFailure (D.Unauthorized _) => true | _ => false)
val _ = check "namespace rebind invalidates grouped update"
  ((grouped_update saved "witness" "fixed" obs; false)
   handle D.PrototypeFailure (D.Unauthorized _) => true | _ => false)
val _ = check "namespace rebind invalidates grouped reset"
  ((D.prototype_grouped_reset saved; false)
   handle D.PrototypeFailure (D.Unauthorized _) => true | _ => false)
val _ = check "namespace rebind invalidates grouped save"
  ((D.prototype_grouped_save path saved; false)
   handle D.PrototypeFailure (D.Unauthorized _) => true | _ => false)
val _ = check "namespace rebind invalidates grouped load"
  ((D.prototype_grouped_load authority ctx namespace_fresh path; false)
   handle D.PrototypeFailure (D.Unauthorized _) => true | _ => false)
val _ = OS.FileSys.remove path
end
