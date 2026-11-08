(* The witness authorizes only trusted observed replay. Its digest is a
   collision-resistant provenance fingerprint, never an observation key. *)
structure hhAuthority :> hhAuthority =
struct
  type recorder = hhLocalWitness.recorder
  datatype witness = W of {local_witness : hhLocalWitness.witness,
                           schema : string, portable : string,
                           descriptor : string,
                           namespace : (string * Thm.thm) list}
  val observe = hhGlobalObserver.start
  val run = hhGlobalObserver.run
  val after_command = hhGlobalObserver.after_command
  val after_control = hhGlobalObserver.after_control
  val namespace_generation = hhGlobalObserver.namespace_generation
  type namespace_fence = hhGlobalObserver.namespace_fence
  val capture_namespace_fence = hhGlobalObserver.capture_namespace_fence
  val namespace_fence_current = hhGlobalObserver.namespace_fence_current
  val namespace_fence_extendable = hhGlobalObserver.namespace_fence_extendable
  val start = hhLocalWitness.start
  fun same_namespace ([],[]) = true
    | same_namespace ((n,t)::xs,(m,u)::ys) =
        n=m andalso PolyML.pointerEq (t,u) andalso same_namespace (xs,ys)
    | same_namespace _ = false
  fun frame s = Int.toString (size s) ^ ":" ^ s
  fun commitment portable schema compatibility =
    Option.map (fn digest => "HH-AUTH-2:" ^ digest)
      (TheorySHA256.digest (String.concat (map frame
        ["hh-authority-binding-v2",portable,schema,compatibility])))
  fun namespace_digest context entries =
    let
      exception Limit
      val count = ref 0
      val bytes = ref 0
      fun item (name,th) =
        let val _ = if Theory.uptodate_thm_in context th then ()
                    else raise Limit
            val value = hhGlobalObserver.theorem_identity th
            val used = size name + size value + 64
            val _ = if !count >= 65536 orelse used > 16777216 - !bytes
                    then raise Limit else
                      (count := !count+1; bytes := !bytes+used)
        in frame name ^ frame value end
      val text = String.concat (map item entries)
    in TheorySHA256.digest text handle Limit => NONE | Overflow => NONE end
  fun capture recorder {compatibility,schema} =
    if size schema > 4096 orelse size compatibility > 1048576 then NONE else
      case hhLocalWitness.capture recorder of
        NONE => NONE
      | SOME w =>
          let val context = Context.snapshot ()
              val namespace = mlThmData.unsafe_namespace_thms ()
          in case (hhLocalWitness.lineage w,
                   namespace_digest context namespace) of
               (SOME lineage,SOME ns_digest) =>
                 let val portable = lineage ^ ":" ^ ns_digest
                 in case commitment portable schema compatibility of
                      SOME descriptor =>
                        if hhLocalWitness.fresh w andalso
                           same_namespace
                             (namespace,mlThmData.unsafe_namespace_thms ())
                        then SOME (W {local_witness=w, schema=schema,
                          portable=portable, descriptor=descriptor,
                          namespace=namespace})
                        else NONE
                    | NONE => NONE end
             | _ => NONE end
    handle Interrupt => raise Interrupt | _ => NONE
  fun descriptor (W {local_witness,descriptor,namespace,...}) =
    if hhLocalWitness.fresh local_witness andalso
       same_namespace (namespace,mlThmData.unsafe_namespace_thms ()) andalso
       hhLocalWitness.fresh local_witness then SOME descriptor else NONE
    handle Interrupt => raise Interrupt | _ => NONE
  fun certify (w as W {schema,portable,...})
      {compatibility, schema=saved_schema, witness=saved} =
    size compatibility <= 1048576 andalso schema = saved_schema andalso
    Option.isSome (descriptor w) andalso
    (case commitment portable schema compatibility of
       SOME expected => expected = saved andalso Option.isSome (descriptor w)
     | NONE => false)
    handle Interrupt => raise Interrupt | _ => false
end
