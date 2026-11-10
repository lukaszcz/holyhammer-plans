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
      (* Preserve the length walk's exact callback order. A render plan
         retains already-read immutable scalar fields, never another wire
         getter. Wire constructors are rebuilt only after their node fee,
         so they cannot extend an uncharged lifetime through child walks.
         At most128 bytes cover the largest scalar constructor,
         wrapper, ID pair and both list spines, below the fixed192-byte fee.
         Argument vectors stay owned by the arena. Header decimal strings
         retain their original hypothesis fee and callback positions. *)
      fun goal_walk collect i = let
        val _ = epoch := !epoch+1
        val generation = !epoch
        val next = ref 0
        val nodes = ref (length_frame (size "nodes"))
        val metadata = ref 0
        val pending = if collect then
          SOME(ref([] : (int * planned_node) list)) else NONE
        val hyp_texts = if collect then SOME(ref([] : string list))
          else NONE
        fun remember at make = case pending of NONE=>()
          | SOME values=>values := (at,make()) :: !values
        fun number n = (step meter (); unsigned_digits n)
        fun atom_frame n = length_frame (size (atom n))
        fun number_frame n = length_frame (number n)
        fun hypothesis_frame n = let
          val width = number n
          val _ = case hyp_texts of NONE=>() | SOME values=>
            values := decimal_text n :: !values
        in length_frame width end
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
        fun typ d j = (depth d; marked 0 type_count j (fn () => let
          val node = Vector.sub(types,j)
          val id = case node of Var n =>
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
            in emit_reserved "t" fields end
          val _ = remember j (fn()=>PlannedType node)
        in id end))
        fun term d j = (depth d; marked type_count term_count j (fn () =>
          case table_sub(terms,j) of
              Free (name,t) => let
                val local_t = typ 0 t
                val id = emit 2 "F" (fn () => let
                  val name_size = atom_frame name
                  val type_size = number_frame local_t
                in name_size+type_size end)
                val _ = remember (type_count+j)
                  (fn()=>PlannedTerm(Free(name,t)))
              in id end
            | Bound (n,t) => let
                val local_t = typ 0 t
                val id = emit 2 "B" (fn () => let
                  val index_size = number_frame n
                  val type_size = number_frame local_t
                in index_size+type_size end)
                val _ = remember (type_count+j)
                  (fn()=>PlannedTerm(Bound(n,t)))
              in id end
            | Const (thy,name,t) => let
                val local_t = typ 0 t
                val id = emit 3 "C" (fn () => let
                  val thy_size = atom_frame thy
                  val name_size = atom_frame name
                  val type_size = number_frame local_t
                in thy_size+name_size+type_size end)
                val _ = remember (type_count+j)
                  (fn()=>PlannedTerm(Const(thy,name,t)))
              in id end
            | Apply (f,x) => let
                val local_f = term (d+1) f
                val local_x = term (d+1) x
                val id = emit 2 "A" (fn () => let
                  val fun_size = number_frame local_f
                  val arg_size = number_frame local_x
                in fun_size+arg_size end)
                val _ = remember (type_count+j)
                  (fn()=>PlannedTerm(Apply(f,x)))
              in id end
            | Abs (t,b) => let
                val local_t = typ 0 t
                val local_b = term (d+1) b
                val id = emit 2 "L" (fn () => let
                  val type_size = number_frame local_t
                  val body_size = number_frame local_b
                in type_size+body_size end)
                val _ = remember (type_count+j)
                  (fn()=>PlannedTerm(Abs(t,b)))
              in id end))
        val {hypotheses,conclusion} = Vector.sub(goals,i)
        val hyp_count = Vector.length hypotheses
        val _ = cells meter hyp_count 96
        val _ = Vector.app (fn goal => ignore (term 0 goal)) hypotheses
        val conclusion = term 0 conclusion
        val ordered = case pending of NONE=>[] | SOME values=>rev(!values)
        val nodes_size = output_size (!nodes)
        val hyp_total = Vector.foldl (fn (goal,total) =>
          total+hypothesis_frame (assigned type_count term_count goal))
          (length_frame (size "hyp")) hypotheses
        val hypothesis_texts = case hyp_texts of NONE=>[]
          | SOME values=>rev(!values)
        val hyp_size = output_size hyp_total
        val conclusion_size = number conclusion
        val conclusion_text = if collect then decimal_text conclusion else ""
        val goal_length = output_size (length_frame (size "goal-dag")+
          length_frame nodes_size+length_frame hyp_size+
          length_frame conclusion_size)
      in {length=goal_length,ordered=ordered,nodes_size=nodes_size,
          hyp_size=hyp_size,hypothesis_texts=hypothesis_texts,
          conclusion_text=conclusion_text,generation=generation,
          metadata= !metadata+32+96*hyp_count,node_count= !next} end
      fun finish_goal metadata count =
        (planning_peak := Int.max(!planning_peak,metadata);
         node_peak := Int.max(!node_peak,count);
         release meter metadata)
      fun goal_length i = let
        val {length,metadata,node_count,...} = goal_walk false i
        val _ = finish_goal metadata node_count
      in length end
      fun goal_plan render i = let
        val {length=goal_length,ordered,nodes_size,hyp_size,
             hypothesis_texts,conclusion_text=conclusion,generation,
             metadata,node_count} = goal_walk true i
        fun assigned offset bound j =
          Array.sub(local_ids(),offset+reference bound j)
        fun type_id j = assigned 0 type_count j
        fun term_id j = assigned type_count term_count j
        fun number_size n = frame_size (decimal_width n)
        fun atom_size n = frame_size (size(atom n))
        fun planned tag fields = IntInf.toInt(frame_size(size tag)+fields)
        val node_bytes = ref(frame_size(size "nodes"))
        val emitted = ref 0
        (* Scalar payloads are private to this one walk. The local-ID map
           remains live and no later traversal starts before emission ends. *)
        fun with_node use (at,payload) = let
          val _ = if Array.sub(marks(),at)=generation andalso
            Array.sub(local_ids(),at)= !emitted then () else
              raise CodecFailure (Internal "v2 goal plan epoch")
          val _ = emitted := !emitted+1
        in case payload of
            PlannedType (Var n) =>
              use "v" (planned "v" (atom_size n)) [atom n]
          | PlannedType (Oper(thy,name,args)) => let
              val expected = Vector.foldl (fn(child,total)=>
                total+number_size(type_id child))
                (atom_size thy+atom_size name) args
              val thy_text = atom thy
              val name_text = atom name
              val values = vector_map (decimal o type_id) args
            in use "t" (planned "t" expected)
              (thy_text::name_text::values) end
          | PlannedTerm (Free(name,t)) => let
              val t = type_id t
              val expected = planned "F" (atom_size name+number_size t)
              val name_text = atom name
              val type_text = decimal t
            in use "F" expected [name_text,type_text] end
          | PlannedTerm (Bound(n,t)) => let
              val t = type_id t
              val expected = planned "B" (number_size n+number_size t)
              val index_text = decimal n
              val type_text = decimal t
            in use "B" expected [index_text,type_text] end
          | PlannedTerm (Const(thy,name,t)) => let
              val t = type_id t
              val expected = planned "C"
                (atom_size thy+atom_size name+number_size t)
              val thy_text = atom thy
              val name_text = atom name
              val type_text = decimal t
            in use "C" expected [thy_text,name_text,type_text] end
          | PlannedTerm (Apply(f,x)) => let
              val f = term_id f
              val x = term_id x
              val expected = planned "A" (number_size f+number_size x)
              val fun_text = decimal f
              val arg_text = decimal x
            in use "A" expected [fun_text,arg_text] end
          | PlannedTerm (Abs(t,b)) => let
              val t = type_id t
              val b = term_id b
              val expected = planned "L" (number_size t+number_size b)
              val type_text = decimal t
              val body_text = decimal b
            in use "L" expected [type_text,body_text] end
        end
        fun checked_node tag values expected = let
          val actual = sequence_size tag (map size values)
          val _ = output meter actual
          val _ = if actual=expected then () else
            raise CodecFailure (Internal "v2 goal node size")
          val _ = node_bytes := !node_bytes+frame_size actual
        in actual end
        fun validate () = let
          fun node tag expected values =
            ignore(checked_node tag values expected)
          val _ = List.app (with_node node) ordered
          val actual_nodes = output_size (!node_bytes)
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
          val buffer = CharArray.array(goal_length,#"\000")
          val position = ref 0
          fun literal text = let
            val count = size text
            val _ = if count <= goal_length- !position then () else
              raise CodecFailure (Internal "v2 goal write bounds")
            val _ = CharArray.copyVec
              {src=text,dst=buffer,di= !position}
          in position := !position+count end
          fun prefix count = if count>=0 andalso count<256 then
              literal(Vector.sub(decimal_frame_table,count))
            else (literal (decimal_text count); literal ":")
          fun framed text = (prefix (size text); literal text)
          fun at expected = if !position=expected then () else
            raise CodecFailure (Internal "v2 goal write size")
          val _ = framed "goal-dag"
          val _ = prefix nodes_size
          val nodes_end = !position+nodes_size
          val _ = framed "nodes"
          fun node tag expected values = let
            val actual = checked_node tag values expected
            val _ = prefix actual
            val finish = !position+actual
            val _ = framed tag
            val _ = List.app framed values
          in at finish end
          val _ = List.app (with_node node) ordered
          val actual_nodes = output_size (!node_bytes)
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
        val _ = finish_goal metadata node_count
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
    fun vector_list values = Vector.foldr op:: [] values
