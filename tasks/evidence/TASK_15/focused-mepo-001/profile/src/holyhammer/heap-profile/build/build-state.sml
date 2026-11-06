structure Task12HeapFixture :> sig
  type payload = {context : hhLearnDelta.context, facts : (string * Thm.thm) list,
                  state : hhLearnDelta.state}
  val payload : payload option ref
  val handoff : (payload -> unit) -> unit
end =
struct
  type payload = {context : hhLearnDelta.context, facts : (string * Thm.thm) list,
                  state : hhLearnDelta.state}
  open HolKernel boolLib aiLib
  val count = valOf (Int.fromString (env "HHNB_STATE"))
  val compatibility = "holyHammer.nb/session-v1:session:1"
  val schema = "mlFeature.sfea_of_goal/true"
  val snapshot = Context.snapshot ()
  val theories = ancestry (current_theory ()) @ [current_theory ()]
  fun qualify thy (name, th) = (thy ^ "Theory." ^ name, th)
  val facts = List.filter (uptodate_thm o #2)
    (List.concat (map (fn thy => map (qualify thy) (DB.thms thy)) theories) @
     map (qualify mlThmData.namespace_tag) (mlThmData.unsafe_namespace_thms ()))
  val context = hhLearnDelta.context
    {environment = snapshot, compatibility = compatibility,
     schema = schema, facts = facts}
  fun build () =
    let
      val input = TextIO.openIn (env "HHNB_INPUT")
      val state = ref (hhLearnDelta.empty context)
      fun fetch name = #2 (valOf (mlThmData.thm_of_name name))
      fun loop 0 = ()
        | loop left =
          let
            val row = valOf (TextIO.inputLine input)
            val fields = String.fields (fn c => c = #"\t")
              (String.substring (row, 0, size row - 1))
            val (names, expected) = case fields of
                [names, ints] => (String.tokens (fn c => c = #",") names,
                  map (valOf o Int.fromString)
                    (String.tokens (fn c => c = #",") ints))
              | _ => raise Fail "invalid fixed observation"
            val proof = LIST_CONJ (map fetch names)
            val features = mlFeature.sfea_of_goal true (dest_thm proof)
            val _ = if mk_fast_set Int.compare (map hash_string features) =
                       expected then () else raise Fail "feature mismatch"
            val observation = case hhLearnDelta.human context
              {subject = hhLearnDelta.Anonymous, theorem = proof,
               features = features, dependencies = SOME names,
               original_count = length names, definition = false,
               provenance = "fixed LIST_CONJ"} of
                 hhLearnDelta.Verified x => x
               | hhLearnDelta.Unverified _ => raise Fail "proof rejected"
            val change = hhLearnDelta.add
              {epoch = hhLearnDelta.epoch (!state), observation = observation}
              (!state)
            val _ = if #outcome change = hhLearnDelta.Accepted then ()
              else raise Fail "observation not accepted"
            val _ = state := #state change
          in loop (left - 1) end
      val _ = loop count
      val _ = TextIO.closeIn input
    in !state end
  val state = build ()
  val usage = hhLearnDelta.usage state
  val _ = if #observations usage = count andalso #documents usage = count andalso
    #active usage = count then () else raise Fail "state dimensions differ"
  val payload : payload option ref =
    ref (SOME {context = context, facts = facts, state = state})
  fun handoff publish = Thread_Attributes.uninterruptible (fn _ => fn () =>
    case !payload of
        NONE => raise Fail "fixture state already handed off"
      | SOME value => (publish value; payload := NONE)) ()
  val failed = ((handoff (fn _ => raise Fail "fixture failure"); false)
    handle Fail "fixture failure" => true)
  val _ = if failed andalso Option.isSome (!payload) then ()
    else raise Fail "failed fixture handoff lost state"
end
