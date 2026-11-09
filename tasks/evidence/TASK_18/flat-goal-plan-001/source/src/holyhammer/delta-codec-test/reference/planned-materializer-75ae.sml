    fun materializer meter
        ({atoms,types,terms,goals,bindings,documents,descriptors,...}:arena) =
    let
      val output_limit = #output captured_identity_limits
      val type_count = Vector.length types
      val term_count = table_length terms
      val node_count = type_count+term_count
      (* Scalar arrays share disjoint type/term slots. Publish a local ID
         before its epoch; interrupted writes cannot expose a fresh mark. *)
      val goal_count = Vector.length goals
      val binding_offset = goal_count
      val document_offset = binding_offset+Vector.length bindings
      val cache_count = document_offset+Vector.length documents
      (* The only retained pointer to these mutable work arrays is storage.
         Closing after row validation drops them before returning the fee. *)
      val storage = let
        val _ = cells meter node_count 8
        val marks = Array.array(node_count,0)
        val _ = cells meter node_count 8
        val ids = Array.array(node_count,0)
        val _ = cells meter cache_count 8
        val texts = Array.array(cache_count,"")
        val _ = cells meter cache_count 8
        val lengths = Array.array(cache_count,~1)
      in ref(SOME(marks,ids,texts,lengths)) end
      fun arrays () = case !storage of SOME values=>values | NONE=>
        raise CodecFailure (Internal "closed v2 materializer")
      fun marks () = #1(arrays())
      fun local_ids () = #2(arrays())
      fun texts () = #3(arrays())
      fun lengths () = #4(arrays())
      fun close () = Thread_Attributes.with_attributes
        Thread_Attributes.no_interrupts (fn _=>
          case !storage of NONE=>() | SOME _=>
            (storage:=NONE;release meter (128+16*node_count+16*cache_count)))
      val epoch = ref 0
      val planning_peak=ref 0
      val node_peak=ref 0
      fun atom i = Vector.sub (atoms,reference (Vector.length atoms) i)
      fun output_size amount =
        if amount >= 0 andalso amount <= IntInf.fromInt output_limit then
          IntInf.toInt amount
        else raise CodecFailure (Resource "v2 canonical output")
      fun decimal n = (step meter (); decimal_text n)
      fun frame_size n = IntInf.fromInt (decimal_width n+1) +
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
        val prior = Array.sub(lengths(),j)
      in if prior >= 0 then prior else let
        val value = make ()
        val _ = Array.update(lengths(),j,value)
      in value end end
      val virtual_marker = "\001"
      fun memo_text offset bound i make = let
        val j = offset+reference bound i
        val prior = Array.sub(texts(),j)
      in if size prior > 0 andalso prior<>virtual_marker then prior else let
        val value = make ()
        val _ = Array.update(texts(),j,value)
      in value end end
      (* Length-only traversal shares the renderer's local IDs and epochs.
         Keep its virtual metadata charges and decimal step positions, even
         though no definition, field, reversal or decimal string is built. *)
      fun unsigned_digits n = if n<10 then 1 else
        1+unsigned_digits (n div 10)
      fun length_frame n = IntInf.fromInt n+
        IntInf.fromInt(unsigned_digits n+1)
      fun goal_length i = let
        val _ = epoch := !epoch+1
        val generation = !epoch
        val next = ref 0
        val nodes = ref (length_frame (size "nodes"))
        val metadata = ref 0
        fun number n = (step meter (); unsigned_digits n)
        fun atom_frame n = length_frame (size (atom n))
        fun number_frame n = length_frame (number n)
        fun reserve_fields count = let
          val amount = 192+96*count
          val _ = reserve meter amount
        in metadata := !metadata+amount end
        fun emit_reserved tag fields = let
          val size = output_size (length_frame (size tag)+fields)
          val id = !next
          val _ = if id < 4194304 then ()
            else raise CodecFailure (Resource "v2 local recipes")
          val _ = next := id+1
          val _ = nodes := !nodes+length_frame size
        in id end
        fun emit count tag fields =
          (reserve_fields count; emit_reserved tag (fields ()))
        fun marked offset bound j make = let
          val _ = step meter ()
          val at = offset+reference bound j
          val old = Array.sub(marks(),at)
        in if old=generation then Array.sub(local_ids(),at) else let
          val id = make ()
          val _ = Array.update(local_ids(),at,id)
          val _ = Array.update(marks(),at,generation)
        in id end end
        fun assigned offset bound j =
          Array.sub(local_ids(),offset+reference bound j)
        fun depth d = if d <= 4096 then () else
          raise CodecFailure (Resource "v2 recipe depth")
        fun typ d j = (depth d; marked 0 type_count j (fn () =>
          case Vector.sub(types,j) of Var n =>
              emit 1 "v" (fn () => atom_frame n)
          | Oper (thy,name,args) => let
              val _ = reserve_fields (Vector.length args+2)
              val _ = Vector.app (fn child => ignore (typ (d+1) child)) args
              val thy_size = atom_frame thy
              val name_size = atom_frame name
              (* Every child has completed before any parent decimal step.
                 Borrow args again; do not revisit typ or build an ID list. *)
              val fields = Vector.foldl (fn (child,total) =>
                total+number_frame (assigned 0 type_count child))
                (thy_size+name_size) args
            in emit_reserved "t" fields end))
        fun term d j = (depth d; marked type_count term_count j (fn () =>
          case table_sub(terms,j) of
              Free (name,t) => let val t = typ 0 t
                in emit 2 "F" (fn () => let
                  val name_size = atom_frame name
                  val type_size = number_frame t
                in name_size+type_size end) end
            | Bound (n,t) => let val t = typ 0 t
                in emit 2 "B" (fn () => let
                  val index_size = number_frame n
                  val type_size = number_frame t
                in index_size+type_size end) end
            | Const (thy,name,t) => let val t = typ 0 t
                in emit 3 "C" (fn () => let
                  val thy_size = atom_frame thy
                  val name_size = atom_frame name
                  val type_size = number_frame t
                in thy_size+name_size+type_size end) end
            | Apply (f,x) => let
                val f = term (d+1) f
                val x = term (d+1) x
              in emit 2 "A" (fn () => let
                val fun_size = number_frame f
                val arg_size = number_frame x
              in fun_size+arg_size end) end
            | Abs (t,b) => let
                val t = typ 0 t
                val b = term (d+1) b
              in emit 2 "L" (fn () => let
                val type_size = number_frame t
                val body_size = number_frame b
              in type_size+body_size end) end))
        val {hypotheses,conclusion} = Vector.sub(goals,i)
        val hyp_count = Vector.length hypotheses
        val _ = cells meter hyp_count 96
        val _ = Vector.app (fn goal => ignore (term 0 goal)) hypotheses
        val conclusion = term 0 conclusion
        val nodes_size = output_size (!nodes)
        val hyp_total = Vector.foldl (fn (goal,total) =>
          total+number_frame (assigned type_count term_count goal))
          (length_frame (size "hyp")) hypotheses
        val hyp_size = output_size hyp_total
        val conclusion_size = number conclusion
        val goal_length = output_size (length_frame (size "goal-dag")+
          length_frame nodes_size+length_frame hyp_size+
          length_frame conclusion_size)
        val _ = planning_peak := Int.max(!planning_peak,
          !metadata+32+96*hyp_count)
        val _ = node_peak := Int.max(!node_peak,!next)
        val _ = release meter (!metadata+32+96*hyp_count)
      in goal_length end
      fun goal_plan render i = let
        val _ = epoch := !epoch+1
        val generation = !epoch
        val next = ref 0
        val definitions = ref ([] : (string * field list * int) list)
        val metadata = ref 0
        fun field_size (Atom a) = size (atom a)
          | field_size (Number n) = (step meter (); decimal_width n)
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
          val old = Array.sub(marks(),at)
        in if old=generation then Array.sub(local_ids(),at) else let
          val id = make ()
          val _ = Array.update(local_ids(),at,id)
          val _ = Array.update(marks(),at,generation)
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
        fun virtual_node (tag,fields,planned) = let
          val values = map field fields
          val actual = sequence_size tag (map size values)
          val _ = output meter actual
        in if actual=planned then () else
          raise CodecFailure (Internal "v2 goal node size") end
        fun validate () = let
          val _ = List.app virtual_node ordered
          val actual_nodes = sequence_size "nodes" (map #3 ordered)
          val _ = output meter actual_nodes
          val _ = if actual_nodes=nodes_size then () else
            raise CodecFailure (Internal "v2 goal nodes size")
          val actual_hyp = sequence_size "hyp" (map size hypothesis_texts)
          val _ = output meter actual_hyp
          val _ = if actual_hyp=hyp_size then () else
            raise CodecFailure (Internal "v2 goal hyp size")
          val actual_goal = sequence_size "goal-dag"
            [actual_nodes,actual_hyp,size conclusion]
          val _ = output meter actual_goal
        in if actual_goal=goal_length then () else
          raise CodecFailure (Internal "v2 goal total size") end
        val value = if not render then (validate();NONE) else SOME (let
          (* The complete length was checked above. Keep every original
             decimal, size check and output debit in its original order;
             only the unpublished construction buffer is shared. *)
          val buffer = CharArray.array(goal_length,#"\000")
          val position = ref 0
          fun literal text = let
            val count = size text
            val _ = if count <= goal_length- !position then () else
              raise CodecFailure (Internal "v2 goal write bounds")
            val _ = CharArray.copyVec
              {src=text,dst=buffer,di= !position}
          in position := !position+count end
          fun prefix count = (literal (decimal_text count); literal ":")
          fun framed text = (prefix (size text); literal text)
          fun at expected = if !position=expected then () else
            raise CodecFailure (Internal "v2 goal write size")
          val _ = framed "goal-dag"
          val _ = prefix nodes_size
          val nodes_end = !position+nodes_size
          val _ = framed "nodes"
          fun node (tag,fields,planned) = let
            val values = map field fields
            val actual = sequence_size tag (map size values)
            val _ = output meter actual
            val _ = if actual=planned then () else
              raise CodecFailure (Internal "v2 goal node size")
            val _ = prefix actual
            val finish = !position+actual
            val _ = framed tag
            val _ = List.app framed values
          in at finish end
          val _ = List.app node ordered
          val actual_nodes = sequence_size "nodes" (map #3 ordered)
          val _ = output meter actual_nodes
          val _ = if actual_nodes=nodes_size then at nodes_end else
            raise CodecFailure (Internal "v2 goal nodes size")
          val actual_hyp = sequence_size "hyp" (map size hypothesis_texts)
          val _ = output meter actual_hyp
          val _ = if actual_hyp=hyp_size then () else
            raise CodecFailure (Internal "v2 goal hyp size")
          val _ = prefix actual_hyp
          val hyp_end = !position+actual_hyp
          val _ = framed "hyp"
          val _ = List.app framed hypothesis_texts
          val _ = at hyp_end
          val actual_goal = sequence_size "goal-dag"
            [actual_nodes,actual_hyp,size conclusion]
          val _ = output meter actual_goal
          val _ = if actual_goal=goal_length then () else
            raise CodecFailure (Internal "v2 goal total size")
          val _ = framed conclusion
          val _ = at goal_length
        in CharArray.vector buffer end)
        val _ = planning_peak := Int.max(!planning_peak,
          !metadata+32+96*hyp_count)
        val _ = node_peak := Int.max(!node_peak,!next)
        val _ = release meter (!metadata+32+96*hyp_count)
      in {length=goal_length,text=value} end
      fun goal_size i = memo_length 0 goal_count i
        (fn () => goal_length i)
      fun goal_text i = memo_text 0 goal_count i (fn () => let
        val expected = goal_size i
        val {length,text} = goal_plan true i
        val _ = if expected=length then () else
          raise CodecFailure (Internal "v2 goal size")
      in valOf text end)
      fun memo_validation offset bound i make = let
        val j=offset+reference bound i
      in if size(Array.sub(texts(),j))>0 then () else
        (make();Array.update(texts(),j,virtual_marker)) end
      fun validate_goal i = memo_validation 0 goal_count i (fn()=>let
        val expected=goal_size i
        val {length,...}=goal_plan false i
      in if expected=length then () else
        raise CodecFailure (Internal "v2 goal size") end)
      (* Borrow the materializer's epoch marks instead of retaining another
         global visited array or a list of nodes for every goal. *)
      fun graph_nodes all_nodes i = let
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
          val old = Array.sub(marks(),at)
        in if old=generation then () else
          (children ();
           if all_nodes orelse at<type_count then
             (reserve meter 64; charged := !charged+64;
              pending := (offset+j):: !pending) else ();
           Array.update(local_ids(),at,0);
           Array.update(marks(),at,generation)) end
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
      fun validate_binding i = memo_validation binding_offset
        (Vector.length bindings) i (fn()=>let
          val {descriptor=d,name,goal}=Vector.sub(bindings,i)
          val {compatibility,...}=descriptor d
          val _=validate_goal goal
          val n=sequence_size "saved-premise"
            [size(atom compatibility),size(atom name),goal_size goal]
        in output meter n end)
      fun validate_document i = memo_validation document_offset
        (Vector.length documents) i (fn()=>let
          val {descriptor=d,subject,raw,...}=Vector.sub(documents,i)
          val {compatibility,schema,...}=descriptor d
          val subject_size=case subject of Anonymous g=>
              (validate_goal g;sequence_size "anonymous" [goal_size g])
            | Saved b=>
              (validate_binding b;sequence_size "saved" [binding_size b])
          val _=output meter subject_size
          val feature_size=sequence_size "features" (refs_map (size o atom) raw)
          val _=output meter feature_size
          val n=sequence_size "document" [size(atom compatibility),
            size(atom schema),subject_size,feature_size]
        in output meter n end)
    in {goal=goal_text,binding=binding_text,document=document_text,
        goal_size=goal_size,binding_size=binding_size,
        document_size=document_size,nodes=graph_nodes,
        release_nodes=release_nodes,validate_goal=validate_goal,
        validate_binding=validate_binding,validate_document=validate_document,
        close=close,storage_fee=128+16*node_count+16*cache_count,
        planning_peak=fn()=> !planning_peak,
        node_peak=fn()=> !node_peak}:materialized end
