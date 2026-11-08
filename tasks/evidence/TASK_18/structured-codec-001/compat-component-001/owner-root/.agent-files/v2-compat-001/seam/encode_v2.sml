  (* Build the structured arena from retained canonical identities. This path
     reads symbolic recipes only; it never reconstructs or inspects HOL terms.
     Source caches use views of the immutable state strings. All table keys
     use exact equality, independent of feature or platform hash collisions. *)
  fun build_v2 meter witness
      (State {observations,bytes=state_bytes,incidences=state_incidences,...})
      : V2Syntax.arena = let
    fun step () = V2Syntax.step meter ()
    fun reserve n = V2Syntax.reserve meter n
    fun fail why = raise Fail ("v2 encode " ^ why)
    fun resource why = raise CodecFailure (Resource ("v2 encode " ^ why))
    val _ = if state_bytes>=0 andalso state_bytes<= #payload_bytes limits
      andalso state_incidences>=0 andalso
      state_incidences<= #total_incidences limits then ()
      else resource "state quotas"
    fun compare_int (a,b) = (step (); Int.compare(a,b))
    fun compare_text pair = (step (); codec_string_compare pair)
    fun compare_span pair = (step (); span_compare pair)
    fun view s = {owner=s,start=0,len=size s}:frame_span
    (* Charge each frame before the scanner allocates its result list cell.
       The fixed source limits also apply when an identity is already stored. *)
    fun with_fields tag maximum wire use = let
      val count = ref 0
      val charged = ref 32
      val _ = reserve 32
      fun one (owner,start,len) = let
        val _ = step ()
        val _ = if !count <= maximum then () else resource "frame count"
        val _ = count := !count+1
        val _ = reserve 128
        val _ = charged := !charged+128
      in {owner=owner,start=start,len=len}:frame_span end
      val values = scan_frames one wire
      val result = case values of t::rest =>
          if span_compare(t,view tag)=EQUAL then use rest else fail "frame tag"
        | [] => fail "empty frame"
      val _ = V2Syntax.release meter (!charged)
    in result end
    fun span_nat wire = let
      val amount = #len wire+64
      val _ = reserve amount
      val value = span_text wire
      val number = nat value
      val _ = V2Syntax.release meter amount
    in number end
    fun vector values = let
      val _ = V2Syntax.cells meter (length values) 8
    in Vector.fromList values end
    (* Reserve map nodes, exact key cells, value/list metadata and the final
       arena vector conservatively before any new table entry is allocated. *)
    fun table maximum guard = let
      val index = ref (dempty (list_compare compare_int))
      val count = ref 0
      val entries = ref []
      fun intern key make = let
        val _ = step ()
      in case Redblackmap.peek (!index,key) of SOME id => id | NONE => let
        val id = !count
        val _ = if id < maximum then () else resource "table count"
        val _ = guard ()
        val _ = V2Syntax.cells meter (length key) 64
        val _ = reserve 256
        val value = make ()
        val _ = count := id+1
        val _ = index := dadd key id (!index)
        val _ = entries := value:: !entries
      in id end end
      fun finish () = (V2Syntax.cells meter (!count) 56;
        Vector.fromList (rev (!entries)))
    in {intern=intern,finish=finish,count=count} end
    val atoms = ref (dempty compare_text)
    val atom_count = ref 0
    fun atom value = (step ();
      case Redblackmap.peek (!atoms,value) of SOME id => id | NONE => let
        val id = !atom_count
        val _ = if id < 4194304 then () else resource "atom count"
        val _ = if size value <= V2Syntax.scratch_limit-256 then
            reserve (size value+256) else resource "atom bytes"
        val _ = atom_count := id+1
        val _ = atoms := dadd value id (!atoms)
      in id end)
    fun atom_span wire = let
      (* The retained slice becomes the interned atom, or is discarded after
         this call. Charge its temporary copy before taking the slice. *)
      val amount = #len wire+64
      val _ = reserve amount
      val value = span_text wire
      val id = atom value
      val _ = V2Syntax.release meter amount
    in id end
    val nodes = ref 0
    fun node_room () = if !nodes<4194304 then nodes := !nodes+1
      else resource "combined recipe count"
    val descriptors = table 8192 (fn () => ())
    val types = table 4194304 node_room
    val terms = table 4194304 node_room
    val goals = table (#observations limits*21) (fn () => ())
    val bindings = table (#observations limits*21) (fn () => ())
    val documents = table (#documents limits) (fn () => ())
    fun descriptor_compare ((c,s),(d,t)) = case compare_text(c,d) of
        EQUAL => compare_text(s,t) | order => order
    val descriptor_sources = ref (dempty descriptor_compare)
    val goal_sources = ref (dempty compare_span)
    fun binding_compare ((d,a),(e,b)) = case compare_int(d,e) of
        EQUAL => compare_span(a,b) | order => order
    val binding_sources = ref (dempty binding_compare)
    val document_sources = ref (dempty compare_text)
    val check_control = control_checker ()
    fun descriptor compatibility schema =
      case Redblackmap.peek (!descriptor_sources,(compatibility,schema)) of
          SOME id => id
        | NONE => let
            val _ = reserve (size compatibility+size schema+256)
            val _ = check_control (compatibility,schema)
            val c = atom compatibility
            val s = atom schema
            val w = witness {compatibility=compatibility,schema=schema}
            val w = Option.map (fn value => let
              val _ = reserve (size value+256)
              val _ = check_control(value,"")
            in atom value end) w
            val id = #intern descriptors [c,s] (fn () =>
              {compatibility=c,schema=s,witness=w}:V2Syntax.descriptor)
            val _ = descriptor_sources :=
              dadd (compatibility,schema) id (!descriptor_sources)
          in id end
    datatype local_ref = TypeRef of int | TermRef of int
    (* A canonical local goal-dag already lists its nodes in first-use
       postorder. Processing that list in order preserves the global order,
       including when an entire earlier subtree is shared with another goal. *)
    fun goal wire = case Redblackmap.peek (!goal_sources,wire) of
        SOME id => id
      | NONE => with_fields "goal-dag" 3 wire (fn parts =>
        case parts of [definitions,hypotheses,conclusion] =>
          with_fields "nodes" 4194304 definitions (fn definitions => let
            val count = length definitions
            val _ = V2Syntax.cells meter count 16
            val refs = Array.array(count,NONE:local_ref option)
            val next = ref 0
            fun previous wire = let val n=span_nat wire
              in if n < !next then valOf (Array.sub(refs,n))
                 else fail "forward local reference" end
            fun typ wire = case previous wire of TypeRef id => id
              | TermRef _ => fail "local type reference"
            fun term wire = case previous wire of TermRef id => id
              | TypeRef _ => fail "local term reference"
            fun type_node key make = TypeRef (#intern types key make)
            fun term_node key make = TermRef (#intern terms key make)
            fun define wire = let
              val value = let
                  (* Nodes have varying tags; scan once, with the same bounded
                     frame discipline as tagged containers. *)
                  val n = ref 0
                  val _ = reserve 32
                  fun field (owner,start,len) = let
                    val _ = step ()
                    val _ = if !n <= 4194307 then ()
                      else resource "node fields"
                    val _ = n := !n+1
                    val _ = reserve 128
                  in {owner=owner,start=start,len=len}:frame_span end
                  val fields = scan_frames field wire
                  fun tag t = span_text t
                  val value = case fields of
                      [t,name] => if tag t="v" then let
                        val name=atom_span name
                      in type_node [0,name] (fn () => V2Syntax.Var name) end
                      else fail "node shape"
                    | t::thy::name::args => if tag t="t" then let
                        val thy=atom_span thy
                        val name=atom_span name
                        val args=map typ args
                      in type_node (1::thy::name::args)
                        (fn () => V2Syntax.Oper(thy,name,vector args)) end
                      else (case fields of
                          [t,name,ty] => if tag t="F" then let
                            val name=atom_span name val ty=typ ty
                          in term_node [0,name,ty]
                            (fn () => V2Syntax.Free(name,ty)) end
                          else if tag t="B" then let
                            val index=span_nat name val ty=typ ty
                          in term_node [1,index,ty]
                            (fn () => V2Syntax.Bound(index,ty)) end
                          else if tag t="A" then let
                            val f=term name val x=term ty
                          in term_node [3,f,x]
                            (fn () => V2Syntax.Apply(f,x)) end
                          else if tag t="L" then let
                            val t=typ name val body=term ty
                          in term_node [4,t,body]
                            (fn () => V2Syntax.Abs(t,body)) end
                          else fail "node shape"
                        | [t,thy,name,ty] => if tag t="C" then let
                            val thy=atom_span thy val name=atom_span name
                            val ty=typ ty
                          in term_node [2,thy,name,ty]
                            (fn () => V2Syntax.Const(thy,name,ty)) end
                          else fail "node shape"
                        | _ => fail "node shape")
                    | _ => fail "node shape"
                  val _ = V2Syntax.release meter (32+128* !n)
                in value end
              val _ = Array.update(refs,!next,SOME value)
            in next := !next+1 end
            val _ = app define definitions
            fun root wire = let val n=span_nat wire
              in if n<count then case Array.sub(refs,n) of
                  SOME (TermRef id) => id | _ => fail "goal term"
                 else fail "goal reference" end
            val hs = with_fields "hyp" 4194304 hypotheses (map root)
            val c = root conclusion
            val id = #intern goals (c::hs) (fn () =>
              {hypotheses=vector hs,conclusion=c}:V2Syntax.goal)
            val _ = reserve 192
            val _ = goal_sources := dadd wire id (!goal_sources)
            val _ = V2Syntax.release meter (32+16*count)
          in id end)
        | _ => fail "goal shape")
    fun binding did compatibility wire = let
      val cid = atom compatibility
    in case Redblackmap.peek (!binding_sources,(cid,wire)) of SOME id => id
      | NONE => with_fields "saved-premise" 3 wire (fn parts =>
          case parts of [c,name,statement] => let
            val _ = if span_compare(c,view compatibility)=EQUAL andalso
              #len name>0 then ()
              else fail "saved compatibility/name"
            val name=atom_span name
            val g=goal statement
            val id= #intern bindings [cid,name,g] (fn () =>
              {descriptor=did,name=name,goal=g}:V2Syntax.binding)
            val _ = reserve 192
            val _ = binding_sources :=
              dadd (cid,wire) id (!binding_sources)
          in id end | _ => fail "saved shape") end
    fun document ({key,compatibility,schema,subject_fact,features}:document) =
      case Redblackmap.peek (!document_sources,key) of
          SOME (id,old_features) => if old_features=features then id
            else fail "document feature disagreement"
        | NONE => let
          val did = descriptor compatibility schema
          val id = with_fields "document" 4 (view key) (fn parts =>
            case parts of [c,s,subject,raw] => let
              val _ = if span_compare(c,view compatibility)=EQUAL andalso
                span_compare(s,view schema)=EQUAL then ()
                else fail "document descriptor"
              val subject = let
                val tag = case subject_fact of NONE => "anonymous"
                  | SOME _ => "saved"
              in with_fields tag 1 subject (fn parts => case parts of
                  [statement] => (case subject_fact of
                      NONE => V2Syntax.Anonymous(goal statement)
                    | SOME expected =>
                        if span_compare(statement,view expected)=EQUAL then
                          V2Syntax.Saved(binding did compatibility statement)
                        else fail "saved subject")
                | _ => fail "subject shape") end
              val raw = with_fields "features" (#features limits) raw
                (fn values => if ordered span_compare values then
                    map atom_span values else fail "raw feature order")
              val _ = if ordered Int.compare features andalso
                length features<= #features limits then ()
                else fail "numeric features"
              val subject_key = case subject of V2Syntax.Anonymous g => [0,g]
                | V2Syntax.Saved b => [1,b]
            in #intern documents (did::subject_key @ raw) (fn () =>
              {descriptor=did,subject=subject,raw=vector raw,
                features=vector features}:V2Syntax.document) end
            | _ => fail "document shape")
          val _ = reserve (192+32*length features)
          val _ = document_sources :=
            dadd key (id,features) (!document_sources)
        in id end
    val total_incidences = ref 0
    val total_bytes = ref 0
    fun row (_,e:entry) = let
      val _ = step ()
      val Observation {document=doc,premises,provenance,
                       incidences,...} = #observation e
      val bytes = 8*(1+length premises)
      val _ = if length premises<=20 andalso incidences>=0 andalso
        incidences<= #incidences limits andalso
        incidences<= #total_incidences limits- !total_incidences then ()
        else resource "row bounds"
      val _ = total_incidences := !total_incidences+incidences
      val _ = if bytes<= #payload_bytes limits- !total_bytes then
        total_bytes := !total_bytes+bytes else resource "payload bytes"
      val d = document doc
      val did = descriptor (#compatibility doc) (#schema doc)
      val ps = map (binding did (#compatibility doc) o view) premises
      val origin_count = Redblackmap.numItems (#provenance e)
      val _ = if origin_count<=4194304 then ()
        else resource "provenance count"
      val _ = V2Syntax.cells meter origin_count 96
      val origins = dlist (#provenance e)
      val _ = if dmem provenance (#provenance e) then ()
        else raise CodecFailure (Internal "representative provenance")
      val os = map (atom o #1) origins
      val representative=atom provenance
      val _ = reserve 128
    in {document=d,premises=vector ps,origins=vector os,
        representative=representative,bytes=bytes,
        incidences=incidences}:V2Syntax.row end
    val count = Redblackmap.numItems observations
    val _ = if count<= #observations limits then ()
      else resource "observation count"
    val _ = V2Syntax.cells meter count 128
    val rows = map row (dlist observations)
    (* Atom IDs alone are remapped. Every other table keeps first-use order. *)
    val _ = V2Syntax.cells meter (!atom_count) 72
    val sorted_atoms = dlist (!atoms)
    val mapping = Array.array (!atom_count,0)
    val _ = foldl (fn ((_,old),i) =>
      (Array.update(mapping,old,i); i+1)) 0 sorted_atoms
    fun a old = Array.sub(mapping,old)
    fun av values = Vector.map a values
    fun remap_descriptor {compatibility,schema,witness}:V2Syntax.descriptor =
      {compatibility=a compatibility,schema=a schema,
       witness=Option.map a witness}
    fun remap_type (V2Syntax.Var n) = V2Syntax.Var(a n)
      | remap_type (V2Syntax.Oper(thy,name,args)) =
          V2Syntax.Oper(a thy,a name,args)
    fun remap_term (V2Syntax.Free(n,t)) = V2Syntax.Free(a n,t)
      | remap_term (V2Syntax.Const(thy,name,t)) =
          V2Syntax.Const(a thy,a name,t)
      | remap_term value = value
    fun remap_binding {descriptor,name,goal}:V2Syntax.binding =
      {descriptor=descriptor,name=a name,goal=goal}
    fun remap_document {descriptor,subject,raw,features}:V2Syntax.document =
      {descriptor=descriptor,subject=subject,raw=av raw,features=features}
    fun remap_row {document,premises,origins,representative,bytes,incidences}
        : V2Syntax.row =
      {document=document,premises=premises,origins=av origins,
       representative=a representative,bytes=bytes,incidences=incidences}
  in {atoms=Vector.fromList (map #1 sorted_atoms),
      descriptors=Vector.map remap_descriptor (#finish descriptors ()),
      types=Vector.map remap_type (#finish types ()),
      terms=Vector.map remap_term (#finish terms ()),
      goals= #finish goals (),
      bindings=Vector.map remap_binding (#finish bindings ()),
      documents=Vector.map remap_document (#finish documents ()),
      rows=Vector.fromList (map remap_row rows)} end

  fun serialize_v2
      ({atoms,descriptors,types,terms,goals,bindings,documents,rows}
        :V2Syntax.arena) = let
    fun values write xs = seq write (V2Syntax.vector_list xs)
    fun refs xs = values word xs
    fun option NONE = word 0 | option (SOME id) = word 1 ^ word id
    fun descriptor {compatibility,schema,witness}:string =
      word compatibility ^ word schema ^ option witness
    fun typ (V2Syntax.Var n) = word 0 ^ word n
      | typ (V2Syntax.Oper(thy,name,args)) =
          word 1 ^ word thy ^ word name ^ refs args
    fun term (V2Syntax.Free(n,t)) = word 0 ^ word n ^ word t
      | term (V2Syntax.Bound(n,t)) = word 1 ^ word n ^ word t
      | term (V2Syntax.Const(thy,name,t)) =
          word 2 ^ word thy ^ word name ^ word t
      | term (V2Syntax.Apply(f,x)) = word 3 ^ word f ^ word x
      | term (V2Syntax.Abs(t,b)) = word 4 ^ word t ^ word b
    fun goal {hypotheses,conclusion}:string = refs hypotheses ^ word conclusion
    fun binding {descriptor,name,goal}:string =
      word descriptor ^ word name ^ word goal
    fun document {descriptor,subject,raw,features}:string =
      word descriptor ^
      (case subject of V2Syntax.Anonymous g => word 0 ^ word g
        | V2Syntax.Saved b => word 1 ^ word b) ^ refs raw ^
      values (text o Int.toString) features
    fun row {document,premises,origins,representative,bytes,incidences}:string =
      word document ^ refs premises ^ refs origins ^ word representative ^
      word bytes ^ word incidences
    val body = bounded_concat [values text atoms,values descriptor descriptors,
      values typ types,values term terms,values goal goals,
      values binding bindings,values document documents,values row rows]
    val prefix=bounded_concat ["HHDLTA02",text body]
  in envelope prefix (checksum prefix) end

  fun encode_v2 witness state = phase "v2" (fn () =>
    serialize_v2 (build_v2 (V2Syntax.new_meter ()) witness state))
