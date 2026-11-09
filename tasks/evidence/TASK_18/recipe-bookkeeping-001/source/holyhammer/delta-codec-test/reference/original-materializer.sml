    fun materializer meter
        ({atoms,types,terms,goals,bindings,documents,descriptors,...}:arena) =
    let
      val output_limit = #output captured_identity_limits
      val type_count = Vector.length types
      val term_count = table_length terms
      val node_count = type_count+term_count
      (* Scalar arrays share disjoint type/term slots. Publish a local ID
         before its epoch; interrupted writes cannot expose a fresh mark. *)
      val _ = cells meter node_count 8
      val marks = Array.array (node_count,0)
      val _ = cells meter node_count 8
      val local_ids = Array.array (node_count,0)
      val goal_count = Vector.length goals
      val binding_offset = goal_count
      val document_offset = binding_offset+Vector.length bindings
      val cache_count = document_offset+Vector.length documents
      (* These whole canonical frames are always nonempty; lengths are
         nonnegative. Empty raw atoms never enter either sentinel cache. *)
      val _ = cells meter cache_count 8
      val texts = Array.array (cache_count,"")
      val _ = cells meter cache_count 8
      val lengths = Array.array (cache_count,~1)
      val epoch = ref 0
      fun atom i = Vector.sub (atoms,reference (Vector.length atoms) i)
      fun output_size amount =
        if amount >= 0 andalso amount <= IntInf.fromInt output_limit then
          IntInf.toInt amount
        else raise CodecFailure (Resource "v2 canonical output")
      fun decimal n = (step meter (); Int.toString n)
      fun frame_size n = IntInf.fromInt (size (Int.toString n)+1) +
        IntInf.fromInt n
      fun sequence_size tag lengths = output_size
        (foldl (fn (n,total) => total+frame_size n)
          (frame_size (size tag)) lengths)
      fun sequence_checked tag fields = let
        val n = sequence_size tag (map size fields)
        val _ = output meter n
      in sequence tag fields end
      fun vector_map f values = let
        fun loop i acc = if i=Vector.length values then rev acc else
          let val value = f (Vector.sub(values,i))
          in loop (i+1) (value::acc) end
      in loop 0 [] end
      fun memo_length offset bound i make = let
        val j = offset+reference bound i
        val prior = Array.sub(lengths,j)
      in if prior >= 0 then prior else let
        val value = make ()
        val _ = Array.update(lengths,j,value)
      in value end end
      fun memo_text offset bound i make = let
        val j = offset+reference bound i
        val prior = Array.sub(texts,j)
      in if size prior > 0 then prior else let
        val value = make ()
        val _ = Array.update(texts,j,value)
      in value end end
      fun goal_plan materialize i = let
        val _ = epoch := !epoch+1
        val generation = !epoch
        val next = ref 0
        val definitions = ref ([] : (string * field list * int) list)
        val metadata = ref 0
        fun field_size (Atom a) = size (atom a)
          | field_size (Number n) = size (decimal n)
        fun reserve_fields count = let
          val amount = 192+96*count
          val _ = reserve meter amount
        in metadata := !metadata+amount end
        fun emit_reserved tag fields = let
          val size = sequence_size tag (map field_size fields)
          val id = !next
          val _ = if id < 4194304 then ()
            else raise CodecFailure (Resource "v2 local recipes")
          val _ = next := id+1
          val _ = definitions := (tag,fields,size):: !definitions
        in id end
        fun emit tag fields =
          (reserve_fields (length fields); emit_reserved tag fields)
        fun marked offset bound j make = let
          val _ = step meter ()
          val at = offset+reference bound j
          val old = Array.sub(marks,at)
        in if old=generation then Array.sub(local_ids,at) else let
          val id = make ()
          val _ = Array.update(local_ids,at,id)
          val _ = Array.update(marks,at,generation)
        in id end end
        fun depth d = if d <= 4096 then () else
          raise CodecFailure (Resource "v2 recipe depth")
        fun typ d j = (depth d; marked 0 type_count j (fn () =>
          case Vector.sub(types,j) of Var n => emit "v" [Atom n]
          | Oper (thy,name,args) => let
              (* Parent fields and vector_map's lists exist while children
                 render. Reserve them before traversal, not after the list. *)
              val _ = reserve_fields (Vector.length args+2)
              val ids = vector_map (fn child => Number (typ (d+1) child)) args
            in emit_reserved "t" (Atom thy::Atom name::ids) end))
        fun term d j = (depth d; marked type_count term_count j (fn () =>
          case table_sub(terms,j) of
              Free (name,t) => let val t = typ 0 t
                in emit "F" [Atom name,Number t] end
            | Bound (n,t) => let val t = typ 0 t
                in emit "B" [Number n,Number t] end
            | Const (thy,name,t) => let val t = typ 0 t
                in emit "C" [Atom thy,Atom name,Number t] end
            | Apply (f,x) => let
                val f = term (d+1) f
                val x = term (d+1) x
              in emit "A" [Number f,Number x] end
            | Abs (t,b) => let
                val t = typ 0 t
                val b = term (d+1) b
              in emit "L" [Number t,Number b] end))
        val {hypotheses,conclusion} = Vector.sub(goals,i)
        val hyp_count = Vector.length hypotheses
        val _ = cells meter hyp_count 96
        val hypotheses = vector_map (term 0) hypotheses
        val conclusion = term 0 conclusion
        val ordered = rev (!definitions)
        val nodes_size = sequence_size "nodes" (map #3 ordered)
        val hypothesis_texts = map decimal hypotheses
        val hyp_size = sequence_size "hyp" (map size hypothesis_texts)
        val conclusion = decimal conclusion
        val goal_length = sequence_size "goal-dag"
          [nodes_size,hyp_size,size conclusion]
        fun field (Atom n) = atom n | field (Number n) = decimal n
        val value = if materialize then SOME (let
          val nodes = map (fn (tag,fields,_) =>
            sequence_checked tag (map field fields)) ordered
        in sequence_checked "goal-dag"
          [sequence_checked "nodes" nodes,
           sequence_checked "hyp" hypothesis_texts,conclusion] end) else NONE
        val _ = release meter (!metadata+32+96*hyp_count)
      in {length=goal_length,text=value} end
      fun goal_size i = memo_length 0 goal_count i
        (fn () => #length (goal_plan false i))
      fun goal_text i = memo_text 0 goal_count i (fn () => let
        val expected = goal_size i
        val {length,text} = goal_plan true i
        val _ = if expected=length then () else
          raise CodecFailure (Internal "v2 goal size")
      in valOf text end)
      (* Borrow the materializer's epoch marks instead of retaining another
         global visited array or a list of nodes for every goal. *)
      fun graph_nodes i = let
        val _ = reference (Vector.length goals) i
        val _ = epoch := !epoch+1
        val generation = !epoch
        val pending = ref ([]:int list)
        val charged = ref 0
        fun visit offset bound d j children = let
          val _ = step meter ()
          val _ = if d <= 4096 then () else
            raise CodecFailure (Resource "recipe depth")
          val at = offset+reference bound j
          val old = Array.sub(marks,at)
        in if old=generation then () else
          (children ();
           reserve meter 64; charged := !charged+64;
           pending := (offset+j):: !pending;
           Array.update(local_ids,at,0);
           Array.update(marks,at,generation)) end
        fun typ d j = visit 0 type_count d j (fn () =>
          case Vector.sub(types,j) of Var _ => ()
          | Oper (_,_,args) => Vector.app (typ (d+1)) args)
        fun term d j = visit type_count term_count d j (fn () =>
          case table_sub(terms,j) of Free (_,t) => typ (d+1) t
          | Bound (_,t) => typ (d+1) t | Const (_,_,t) => typ (d+1) t
          | Apply (f,x) => (term (d+1) f; term (d+1) x)
          | Abs (t,b) => (typ (d+1) t; term (d+1) b))
        val result = Exn.capture (fn () => let
          val {hypotheses,conclusion} = Vector.sub(goals,i)
          val _ = Vector.app (term 0) hypotheses
          val _ = term 0 conclusion
        in rev (!pending) end) ()
      in case result of Exn.Res value => value | Exn.Exn error =>
        (release meter (!charged); Exn.reraise error) end
      fun release_nodes nodes = release meter (64*length nodes)
      fun descriptor i = Vector.sub
        (descriptors,reference (Vector.length descriptors) i)
      fun binding_size i =
        memo_length binding_offset (Vector.length bindings) i (fn () => let
        val {descriptor=d,name,goal} = Vector.sub(bindings,i)
        val {compatibility,...} = descriptor d
      in sequence_size "saved-premise"
        [size (atom compatibility),size (atom name),goal_size goal] end)
      fun refs_map f values = rev
        (refs_foldl meter (fn (value,acc) => f value::acc) [] values)
      fun document_size i =
        memo_length document_offset (Vector.length documents) i (fn () => let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
        val {compatibility,schema,...} = descriptor d
        val subject_size = case subject of
            Anonymous g => sequence_size "anonymous" [goal_size g]
          | Saved b => sequence_size "saved" [binding_size b]
        val features_size = sequence_size "features"
          (refs_map (size o atom) raw)
      in sequence_size "document" [size (atom compatibility),
        size (atom schema),subject_size,features_size] end)
      fun binding_text i =
        memo_text binding_offset (Vector.length bindings) i (fn () => let
        val {descriptor=d,name,goal} = Vector.sub(bindings,i)
        val {compatibility,...} = descriptor d
        val statement = goal_text goal
      in sequence_checked "saved-premise"
        [atom compatibility,atom name,statement] end)
      fun document_text i =
        memo_text document_offset (Vector.length documents) i (fn () => let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
        val {compatibility,schema,...} = descriptor d
        val subject = case subject of
            Anonymous g => sequence_checked "anonymous" [goal_text g]
          | Saved b => sequence_checked "saved" [binding_text b]
        val features = sequence_checked "features" (refs_map atom raw)
      in sequence_checked "document"
        [atom compatibility,atom schema,subject,features] end)
    in {goal=goal_text,binding=binding_text,document=document_text,
        goal_size=goal_size,binding_size=binding_size,
        document_size=document_size,nodes=graph_nodes,
        release_nodes=release_nodes}:materialized end
