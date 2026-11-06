(* Restricted, trusted-installation fixture; not a public authority. *)
open HolKernel boolLib
structure FixtureAuthority :>
sig
  type permit
  exception Untrusted of string
  val prepare : string -> permit
  val descriptor : permit -> string
  val fresh : permit -> bool
  val save : permit -> string -> unit
  val load : permit -> string -> hhLearnDelta.prototype_loaded
end =
struct
  structure D = hhLearnDelta
  exception Untrusted of string
  val root = "9b81844bef7d4dc0a4b040a78a186a56d47892547522e07229a80f05bd7df509"
  val alias_lineage =
    "0167278cdde9116d528d651135e7dec21b1b8f973f5c3deb2ce0ed656735f48e"
  val alias = "@hh16.private.v1/foo"
  val imported = "boolTheory.TRUTH"
  val schema = "HH16.private-alias.v1/fixture-features.v1"
  val feature = "fixture-feature"
  val attempted = ref false
  datatype permit = Permit of
    {snapshot : Context.t, fence : IntInf.int, token : NamespaceWitness.token,
     context : D.context, theorem : thm, descriptor : string}
  fun fresh (Permit {snapshot,fence,token,theorem,...}) =
    Context.mutation_serial () = fence andalso
    PolyML.pointerEq (snapshot,Context.snapshot ()) andalso
    NamespaceWitness.fresh token andalso
    NamespaceWitness.lineage token = SOME alias_lineage andalso
    (case NamespaceWitness.resolve "foo" of SOME t =>
       PolyML.pointerEq (t,theorem) | NONE => false) andalso
    Context.mutation_serial () = fence andalso
    PolyML.pointerEq (snapshot,Context.snapshot ())
  fun require p = if fresh p then () else raise Untrusted "stale fixture permit"
  fun descriptor (p as Permit {descriptor,...}) = (require p; descriptor)
  fun prepare path =
    if !attempted then raise Untrusted "fixture already initialized"
    else let
      val _ = attempted := true
      val {digest,...} = Prototype.prepare path
      val _ = if digest=root then () else raise Untrusted "wrong import root"
      val _ = NamespaceWitness.initialize root
      val _ = NamespaceWitness.bind "foo" "TRUTH"
      val token = case NamespaceWitness.capture "foo" of SOME t => t
        | NONE => raise Untrusted "missing private alias"
      val _ = if NamespaceWitness.lineage token = SOME alias_lineage then ()
              else raise Untrusted "wrong private lineage"
      val th = case NamespaceWitness.resolve "foo" of SOME t => t
        | NONE => raise Untrusted "private alias missing"
      val db = DB.fetch "bool" "TRUTH"
      val _ = if PolyML.pointerEq (th,db) andalso PolyML.pointerEq (th,TRUTH)
              then () else raise Untrusted "import binding mismatch"
      val snapshot = Context.snapshot ()
      val fence = Context.mutation_serial ()
      val id = "HH16.fixture.bool.private.v1/" ^ alias_lineage
      val context = D.context {environment=snapshot, compatibility=id,
        schema=schema, facts=[(alias,th),(imported,th)]}
      val p = Permit {snapshot=snapshot,fence=fence,token=token,context=context,
                      theorem=th,descriptor=id}
      val _ = require p
    in p end
  fun save (p as Permit {context,theorem,...}) path = let
    val _ = require p
    val obs = case D.human context {subject=D.Saved alias, theorem=theorem,
        features=[feature], dependencies=SOME [imported], original_count=1,
        definition=false, provenance="restricted trusted fixture"} of
          D.Verified x => x | _ => raise Untrusted "observation rejected"
    val empty = D.empty context
    val tr = D.add {epoch=D.epoch empty,observation=obs} empty
    val _ = case #outcome tr of D.Accepted => ()
      | _ => raise Untrusted "observation not accepted"
    val _ = D.prototype_save path (#state tr)
    val _ = require p
  in () end
  fun load (p as Permit {context,theorem,descriptor,...}) path = let
    val _ = require p
    val loaded = D.prototype_load_groups (SOME descriptor) context path
    val expected_doc = D.document_identity context
      {subject=D.Saved alias,goal=dest_thm theorem,features=[feature]}
    val expected_premise = case D.fact_identity context imported of SOME id => id
      | NONE => raise Untrusted "import binding unavailable"
    fun admitted (row : {document:string, premises:string list,
                        effective:string list, active:bool}) =
      #document row = expected_doc andalso
      #premises row = [expected_premise] andalso #active row
    val _ = if List.all admitted (D.observation_entries
                  (D.prototype_projection loaded)) then ()
            else raise Untrusted "record outside restricted fixture scope"
    val _ = require p
  in loaded end
end
