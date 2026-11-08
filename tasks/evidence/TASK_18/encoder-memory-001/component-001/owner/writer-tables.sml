    val nodes = ref 0
    fun node_room () = if !nodes<4194304 then nodes := !nodes+1
      else resource "combined recipe count"
    val descriptor_keys = V2Syntax.arena_keys meter (fn _ =>
      raise CodecFailure (Internal "descriptor key access"))
    val (dh,de) = #descriptors descriptor_keys
    val descriptors = table 8192 dh de
      (fn {witness,...}:V2Syntax.descriptor =>
        if Option.isSome witness then 16 else 12)
      (ref 0) 0 (fn () => ())
    val keys = V2Syntax.arena_keys meter (#sub descriptors)
    val (th,te) = #types keys
    val types = table 4194304 th te
      (fn V2Syntax.Var _ => 8 | V2Syntax.Oper(_,_,args) =>
        16+4*Vector.length args) node_source state_bytes node_room
    val (mh,me) = #terms keys
    val terms = table 4194304 mh me
      (fn V2Syntax.Const _ => 16 | _ => 12)
      node_source state_bytes node_room
    val (gh,ge) = #goals keys
    val goals = table (#observations limits*21) gh ge
      (fn {hypotheses,...}:V2Syntax.goal =>
        8+4*Vector.length hypotheses) goal_source state_bytes (fn () => ())
    val (bh,be) = #bindings keys
    val bindings = table (#observations limits*21) bh be
      (fn _ => 12) binding_source state_bytes (fn () => ())
    fun feature_bytes fs = Vector.foldl
      (fn (f,n) => n+4+size(Int.toString f)) 0 fs
    val (kh,ke) = #documents keys
    val documents = table (#documents limits) kh ke
      (fn {raw,features,...}:V2Syntax.document =>
        20+4*Vector.length raw+feature_bytes features)
      document_source state_bytes (fn () => ())
    val rows = V2Syntax.new_store meter (#observations limits)
    fun descriptor_compare ((c,s),(d,t)) = case compare_text(c,d) of
        EQUAL => compare_text(s,t) | order => order
    fun binding_compare ((d,a),(e,b)) = case compare_int(d,e) of
        EQUAL => compare_span(a,b) | order => order
    val descriptor_sources = V2Syntax.new_source_cache meter descriptor_compare
    val goal_sources = V2Syntax.new_source_cache meter compare_span
    val binding_sources = V2Syntax.new_source_cache meter binding_compare
    val document_sources = V2Syntax.new_source_cache meter compare_text
    (* Control quotas need only exact atom IDs and framing lengths, not a
       second copy of every long compatibility/witness sequence. *)
    fun control_compare ((a,b),(c,d)) = case compare_int(a,c) of
        EQUAL => compare_int(b,d) | order => order
    val controls = ref (dempty control_compare)
    val control_bytes = ref (0:IntInf.int)
    val control_count = ref 0
    fun check_control (c,s) = let
      fun normalized i = if i= ~1 orelse atom_text i="" then ~1 else i
      fun text i = if i= ~1 then "" else atom_text i
      val key = (normalized c,normalized s)
    in if dmem key (!controls) then () else let
      fun framed value = IntInf.fromInt(size value+
        size(Int.toString(size value))+1)
      val amount = framed "control"+framed(text (#1 key))+
        framed(text (#2 key))
      val _ = if !control_count<8192 andalso
        amount<=16777216- !control_bytes then () else
        raise CodecFailure (Resource "control")
      val temporary = 128*(2*ceil_log2(!control_count+1)+2)
      val _ = reserve (192+temporary)
      val _ = controls := dadd key () (!controls)
      val _ = V2Syntax.release meter temporary
      val _ = control_bytes := !control_bytes+amount
      val _ = control_count := !control_count+1
    in () end end
    fun descriptor compatibility schema =
      case #find descriptor_sources (compatibility,schema) of
          SOME id => id
        | NONE => let
            val c = atom compatibility
            val s = atom schema
            val candidate = {compatibility=c,schema=s,witness=NONE}
              :V2Syntax.descriptor
            val id = case #find descriptors candidate of SOME id => id
              | NONE => let
                  val _ = check_control(c,s)
                  val w = witness {compatibility=compatibility,schema=schema}
                  val w = Option.map (fn value => let val id=atom value
                    in check_control(id,~1); id end) w
                in #intern descriptors 0 128 (fn () =>
                  {compatibility=c,schema=s,witness=w}) end
            val _ = #remember descriptor_sources ((compatibility,schema),id)
          in id end
