    (* Output strings use the existing cumulative expanded-byte/output limits.
       The 32MiB scratch ceiling instead covers graph/index metadata and
       transient lists, so final compatibility values are not charged twice. *)
    datatype field = Atom of int | Number of int
    fun materializer meter
        ({atoms,types,terms,goals,bindings,documents,descriptors,...}:arena) =
    let
      val output_limit = #output captured_identity_limits
      val _ = cells meter (Vector.length types+Vector.length terms) 32
      val type_marks = Array.array (Vector.length types,(0,0))
      val term_marks = Array.array (Vector.length terms,(0,0))
      val _ = cells meter (Vector.length goals+Vector.length bindings+
        Vector.length documents) 32
      val goal_texts = Array.array (Vector.length goals,NONE : string option)
      val binding_texts = Array.array
        (Vector.length bindings,NONE : string option)
      val document_texts = Array.array
        (Vector.length documents,NONE : string option)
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
        val _ = spend_bytes n
      in sequence tag fields end
      fun vector_map f values = let
        fun loop i acc = if i=Vector.length values then rev acc else
          let val value = f (Vector.sub(values,i))
          in loop (i+1) (value::acc) end
      in loop 0 [] end
      fun memo cache i make = let
        val _ = reference (Array.length cache) i
      in case Array.sub(cache,i) of SOME value => value | NONE => let
        val value = make ()
        val _ = Array.update(cache,i,SOME value)
      in value end end
      fun goal_text i = memo goal_texts i (fn () => let
        val _ = epoch := !epoch+1
        val generation = !epoch
        val next = ref 0
        val definitions = ref ([] : (string * field list * int) list)
        val metadata = ref 0
        fun field_size (Atom a) = size (atom a)
          | field_size (Number n) = size (decimal n)
        fun emit tag fields = let
          val amount = 96+96*length fields
          val _ = reserve meter amount
          val _ = metadata := !metadata+amount
          val size = sequence_size tag (map field_size fields)
          val id = !next
          val _ = if id < 4194304 then ()
            else raise CodecFailure (Resource "v2 local recipes")
          val _ = next := id+1
          val _ = definitions := (tag,fields,size):: !definitions
        in id end
        fun marked marks j make = let
          val _ = step meter ()
          val _ = reference (Array.length marks) j
          val (old,id) = Array.sub(marks,j)
        in if old=generation then id else let
          val id = make ()
          val _ = Array.update(marks,j,(generation,id))
        in id end end
        fun depth d = if d <= 4096 then () else
          raise CodecFailure (Resource "v2 recipe depth")
        fun typ d j = (depth d; marked type_marks j (fn () =>
          case Vector.sub(types,j) of Var n => emit "v" [Atom n]
          | Oper (thy,name,args) => let
              val ids = vector_map (fn child => Number (typ (d+1) child)) args
            in emit "t" (Atom thy::Atom name::ids) end))
        fun term d j = (depth d; marked term_marks j (fn () =>
          case Vector.sub(terms,j) of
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
        val hypotheses = vector_map (term 0) hypotheses
        val conclusion = term 0 conclusion
        val ordered = rev (!definitions)
        val nodes_size = sequence_size "nodes" (map #3 ordered)
        val hypothesis_texts = map decimal hypotheses
        val hyp_size = sequence_size "hyp" (map size hypothesis_texts)
        val conclusion = decimal conclusion
        val _ = sequence_size "goal-dag"
          [nodes_size,hyp_size,size conclusion]
        fun field (Atom n) = atom n | field (Number n) = decimal n
        val nodes = map (fn (tag,fields,_) =>
          sequence_checked tag (map field fields)) ordered
        val value = sequence_checked "goal-dag"
          [sequence_checked "nodes" nodes,
           sequence_checked "hyp" hypothesis_texts,conclusion]
        val _ = release meter (!metadata)
      in value end)
      fun descriptor i = Vector.sub
        (descriptors,reference (Vector.length descriptors) i)
      fun binding_text i = memo binding_texts i (fn () => let
        val {descriptor=d,name,goal} = Vector.sub(bindings,i)
        val {compatibility,...} = descriptor d
        val statement = goal_text goal
      in sequence_checked "saved-premise"
        [atom compatibility,atom name,statement] end)
      fun document_text i = memo document_texts i (fn () => let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
        val {compatibility,schema,...} = descriptor d
        val subject = case subject of
            Anonymous g => sequence_checked "anonymous" [goal_text g]
          | Saved b => sequence_checked "saved" [binding_text b]
        val features = sequence_checked "features" (vector_map atom raw)
      in sequence_checked "document"
        [atom compatibility,atom schema,subject,features] end)
    in {goal=goal_text,binding=binding_text,document=document_text} end
