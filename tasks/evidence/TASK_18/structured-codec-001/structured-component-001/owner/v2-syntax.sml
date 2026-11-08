  (* This frontend produces syntax only. It cannot manufacture a checked row
     or a neutral/live certificate, and is not an admission entry point. *)
  structure V2Syntax = struct
    datatype typ = Var of int | Oper of int * int * int vector
    datatype term = Free of int * int | Bound of int * int
      | Const of int * int * int | Apply of int * int | Abs of int * int
    type descriptor = {compatibility:int,schema:int,witness:int option}
    type goal = {hypotheses:int vector,conclusion:int}
    type binding = {descriptor:int,name:int,goal:int}
    datatype subject = Anonymous of int | Saved of int
    type document = {descriptor:int,subject:subject,raw:int vector,
                     features:int vector}
    type row = {document:int,premises:int vector,origins:int vector,
                representative:int,bytes:int,incidences:int}
    type arena = {atoms:string vector,descriptors:descriptor vector,
                  types:typ vector,terms:term vector,goals:goal vector,
                  bindings:binding vector,documents:document vector,
                  rows:row vector}
    datatype meter = Meter of
      {scratch:int ref,peak:int ref,output:int ref,work:work ref,aggregate:work ref}
    val scratch_limit = 33554432
    fun new_meter () = let val work = ref (new_work limit) in Meter
      {scratch=ref 0,peak=ref 0,output=ref 0,work=work,aggregate=work} end
    fun owner_meter (Meter {scratch,peak,output,aggregate,...}) = Meter
      {scratch=scratch,peak=peak,output=output,
       work=ref (new_work limit),aggregate=aggregate}
    fun step (Meter {work,aggregate,...}) () = let
      val Work {index,...} = !work
      val Work {index=total,...} = !aggregate
      val _ = spend_index (!work) 1
    in if PolyML.pointerEq(index,total) then ()
       else spend_index (!aggregate) 1 end
    fun reconcile_work
        (Work {index,expansion,...}) bytes = let
      val Work {index_limit,expansion_limit,...} = new_work bytes
      val _ = if !index <= index_limit then () else
        raise CodecFailure (Resource "index work")
      val _ = if !expansion <= expansion_limit then () else
        raise CodecFailure (Resource "expansion work")
    in Work {index=index,expansion=expansion,
      index_limit=index_limit,expansion_limit=expansion_limit} end
    fun owner_work (Meter {work,...}) bytes = let
      val bounded = reconcile_work (!work) bytes
      val _ = work := bounded
    in bounded end
    fun reconcile_total (Meter {aggregate,...}) bytes =
      aggregate := reconcile_work (!aggregate) bytes
    fun reserve (Meter {scratch,peak,...}) amount =
      if amount < 0 orelse amount > scratch_limit - !scratch then
        raise CodecFailure (Resource "v2 scratch")
      else (scratch := !scratch+amount; peak := Int.max (!peak,!scratch))
    fun output (Meter {output,...}) amount =
      if amount < 0 orelse amount > 2147483647 - !output then
        raise CodecFailure (Resource "expanded bytes")
      else (output := !output+amount; spend_bytes amount)
    fun release (Meter {scratch,...}) amount =
      if amount >= 0 andalso amount <= !scratch then
        scratch := !scratch-amount
      else raise CodecFailure (Internal "v2 scratch release")
    fun cells meter count bytes = let
      val n = IntInf.fromInt count * IntInf.fromInt bytes + 32
    in if count < 0 orelse n > IntInf.fromInt scratch_limit then
         raise CodecFailure (Resource "v2 scratch")
       else reserve meter (IntInf.toInt n) end
    fun reference bound i = if i >= 0 andalso i < bound then i
      else raise Fail "v2 reference"
    fun ordered_vector compare values = let
      fun loop i = i >= Vector.length values orelse
        (compare (Vector.sub(values,i-1),Vector.sub(values,i))=LESS andalso
         loop (i+1))
    in Vector.length values < 2 orelse loop 1 end
    (* CRC reads a checked slice directly; preflight never copies an entire
       compressed owner merely to obtain a prefix for checksum validation. *)
    fun checksum_view meter {owner,start,len} = let
      val _ = reserve meter 4096
      val table = Vector.tabulate (256,fn n => let
        fun bits 0 w = w
          | bits k w = bits (k-1) (Word32.xorb (Word32.>> (w,0w1),
              if Word32.andb(w,0w1)=0w0 then 0w0 else 0wxedb88320))
      in bits 8 (Word32.fromInt n) end)
      fun loop i w = if i=len then Word32.notb w else let
        val c = Char.ord (String.sub(owner,start+i))
        val k = Word32.toInt (Word32.andb
          (Word32.xorb(w,Word32.fromInt c),0wxff))
      in loop (i+1) (Word32.xorb(Word32.>> (w,0w8),Vector.sub(table,k))) end
      val value = loop 0 0wxffffffff
      val _ = release meter 4096
    in StringCvt.padLeft #"0" 8
      (String.map Char.toLower (Word32.toString value)) end
    fun parse meter {owner,start,len} : arena = let
      val _ = if start >= 0 andalso start <= size owner andalso len >= 16
        andalso len <= size owner-start andalso len <= limit then ()
        else raise Fail "v2 owner bounds"
      val stop = start+len-8
      val position = ref start
      fun u () = let
        val _ = step meter ()
        val i = !position
        val _ = if 4 <= stop-i then () else raise Fail "v2 truncated"
        val _ = position := i + 4
        val a = Char.ord (String.sub(owner,i))
        val b = Char.ord (String.sub(owner,i+1))
        val c = Char.ord (String.sub(owner,i+2))
        val d = Char.ord (String.sub(owner,i+3))
      in ((a*256+b)*256+c)*256+d end
      fun text () = let
        val n = u ()
        val _ = if n <= stop- !position then ()
          else raise Fail "v2 text bounds"
        val _ = if n <= scratch_limit-64 then reserve meter (n+64)
          else raise CodecFailure (Resource "v2 scratch")
        val value = String.substring(owner,!position,n)
        val _ = position := !position+n
      in value end
      fun many maximum read = let
        val n = u ()
        val _ = if n <= maximum andalso n <= (stop- !position) div 4 then ()
          else raise CodecFailure (Resource "v2 count")
        (* Reserve the accumulator, reversal and vector before building any
           list; parsed element payloads have separate reservations. *)
        val _ = cells meter n 56
        fun loop 0 acc = Vector.fromList (rev acc)
          | loop k acc = loop (k-1) (read ()::acc)
        val values = loop n []
        val _ = release meter (48*n)
      in values end
      fun ref_to n () = reference n (u ())
      fun option read = case u () of 0 => NONE | 1 => SOME (read ())
        | _ => raise Fail "v2 option"
      fun signed () = let
        val value = text ()
        val number = canonical_int value
        val _ = release meter (size value+64)
      in number end
      val _ = if String.substring(owner,start,8)="HHDLTA02" then ()
        else raise CodecFailure (Unsupported "v2 owner version")
      val _ = position := start+8
      val _ = if checksum_view meter {owner=owner,start=start,len=len-8}=
        String.substring(owner,stop,8) then () else raise Fail "CRC"
      val _ = if u ()=stop- !position then () else raise Fail "body length"
      val atoms = many 4194304 text
      val _ = if ordered_vector codec_string_compare atoms then ()
        else raise Fail "v2 atoms"
      val atom = ref_to (Vector.length atoms)
      fun descriptor () = let
        val _ = reserve meter 64
        val c = atom ()
        val s = atom ()
        val witness = option atom
      in {compatibility=c,schema=s,witness=witness}:descriptor end
      val descriptors = many 8192 descriptor
      val descriptor_id = ref_to (Vector.length descriptors)
      val type_next = ref 0
      fun typ () = let
        val _ = reserve meter 64
        val tag = u ()
        val result = case tag of 0 => Var (atom ())
          | 1 => let val thy = atom ()
              val name = atom ()
              val args = many 4194304 (ref_to (!type_next))
            in Oper (thy,name,args) end
          | _ => raise Fail "v2 type tag"
        val _ = type_next := !type_next+1
      in result end
      val types = many 4194304 typ
      val type_id = ref_to (Vector.length types)
      val term_next = ref 0
      fun term () = let
        val _ = reserve meter 64
        val tag = u ()
        val result = case tag of
            0 => let val n=atom () val t=type_id () in Free(n,t) end
          | 1 => let val n=u () val t=type_id () in Bound(n,t) end
          | 2 => let val thy=atom () val n=atom () val t=type_id ()
            in Const(thy,n,t) end
          | 3 => let val f=ref_to (!term_next) ()
              val x=ref_to (!term_next) () in Apply(f,x) end
          | 4 => let val t=type_id () val b=ref_to (!term_next) ()
            in Abs(t,b) end
          | _ => raise Fail "v2 term tag"
        val _ = term_next := !term_next+1
      in result end
      val terms = many (4194304-Vector.length types) term
      val term_id = ref_to (Vector.length terms)
      fun goal () = let
        val _ = reserve meter 48
        val hypotheses = many 4194304 term_id
        val conclusion = term_id ()
      in {hypotheses=hypotheses,conclusion=conclusion}:goal end
      val goals = many (#observations limits*21) goal
      val goal_id = ref_to (Vector.length goals)
      fun binding () = let
        val _ = reserve meter 48
        val d=descriptor_id ()
        val n=atom ()
        val g=goal_id ()
      in {descriptor=d,name=n,goal=g}:binding end
      val bindings = many (#observations limits*21) binding
      val binding_id = ref_to (Vector.length bindings)
      fun document () = let
        val _ = reserve meter 80
        val d = descriptor_id ()
        val subject = case u () of 0 => Anonymous (goal_id ())
          | 1 => Saved (binding_id ()) | _ => raise Fail "v2 subject tag"
        val raw = many (#features limits) atom
        val features = many (#features limits) signed
        val _ = if ordered_vector Int.compare raw andalso
          ordered_vector Int.compare features then ()
          else raise Fail "v2 features"
      in {descriptor=d,subject=subject,raw=raw,features=features}:document end
      val documents = many (#documents limits) document
      val document_id = ref_to (Vector.length documents)
      fun row () = let
        val _ = reserve meter 80
        val d = document_id ()
        val premises = many 20 binding_id
        val origins = many 4194304 atom
        val representative = atom ()
        val bytes = u ()
        val incidences = u ()
        val _ = if ordered_vector Int.compare origins andalso
          Vector.exists (fn i => i=representative) origins then ()
          else raise Fail "v2 provenance set"
        val _ = if bytes=8*(1+Vector.length premises) then ()
          else raise Fail "v2 base bytes"
      in {document=d,premises=premises,origins=origins,
          representative=representative,bytes=bytes,incidences=incidences}:row
      end
      val rows = many (#observations limits) row
      val _ = if !position=stop then () else raise Fail "v2 trailing"
    in {atoms=atoms,descriptors=descriptors,types=types,terms=terms,
        goals=goals,bindings=bindings,documents=documents,rows=rows} end
    (* Output strings use the existing cumulative expanded-byte/output limits.
       The 32MiB scratch ceiling instead covers graph/index metadata and
       transient lists, so final compatibility values are not charged twice. *)
    datatype field = Atom of int | Number of int
    type materialized =
      {goal:int -> string,binding:int -> string,document:int -> string,
       goal_size:int -> int,binding_size:int -> int,document_size:int -> int,
       nodes:int -> int list,release_nodes:int list -> unit}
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
      val _ = cells meter (Vector.length goals+Vector.length bindings+
        Vector.length documents) 32
      val goal_lengths = Array.array (Vector.length goals,NONE : int option)
      val binding_lengths = Array.array
        (Vector.length bindings,NONE : int option)
      val document_lengths = Array.array
        (Vector.length documents,NONE : int option)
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
      fun memo cache i make = let
        val _ = reference (Array.length cache) i
      in case Array.sub(cache,i) of SOME value => value | NONE => let
        val value = make ()
        val _ = Array.update(cache,i,SOME value)
      in value end end
      fun goal_plan materialize i = let
        val _ = epoch := !epoch+1
        val generation = !epoch
        val next = ref 0
        val definitions = ref ([] : (string * field list * int) list)
        val metadata = ref 0
        fun field_size (Atom a) = size (atom a)
          | field_size (Number n) = size (decimal n)
        fun emit tag fields = let
          val amount = 192+96*length fields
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
      fun goal_size i = memo goal_lengths i
        (fn () => #length (goal_plan false i))
      fun goal_text i = memo goal_texts i (fn () => let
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
        fun visit marks offset d j children = let
          val _ = step meter ()
          val _ = if d <= 4096 then () else
            raise CodecFailure (Resource "recipe depth")
          val (old,_) = Array.sub(marks,j)
        in if old=generation then () else
          (children ();
           reserve meter 64; charged := !charged+64;
           pending := (offset+j):: !pending;
           Array.update(marks,j,(generation,0))) end
        fun typ d j = visit type_marks 0 d j (fn () =>
          case Vector.sub(types,j) of Var _ => ()
          | Oper (_,_,args) => Vector.app (typ (d+1)) args)
        fun term d j = visit term_marks (Vector.length types) d j (fn () =>
          case Vector.sub(terms,j) of Free (_,t) => typ (d+1) t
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
      fun binding_size i = memo binding_lengths i (fn () => let
        val {descriptor=d,name,goal} = Vector.sub(bindings,i)
        val {compatibility,...} = descriptor d
      in sequence_size "saved-premise"
        [size (atom compatibility),size (atom name),goal_size goal] end)
      fun document_size i = memo document_lengths i (fn () => let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
        val {compatibility,schema,...} = descriptor d
        val subject_size = case subject of
            Anonymous g => sequence_size "anonymous" [goal_size g]
          | Saved b => sequence_size "saved" [binding_size b]
        val features_size = sequence_size "features"
          (vector_map (size o atom) raw)
      in sequence_size "document" [size (atom compatibility),
        size (atom schema),subject_size,features_size] end)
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
    in {goal=goal_text,binding=binding_text,document=document_text,
        goal_size=goal_size,binding_size=binding_size,
        document_size=document_size,nodes=graph_nodes,
        release_nodes=release_nodes}:materialized end
    fun vector_list values = Vector.foldr op:: [] values
    fun check_layout meter
        ({atoms,types,terms,goals,bindings,documents,descriptors,rows}:arena) =
    let
      fun distinct values key_size key = let
        val charged = ref 4096
        val _ = reserve meter 4096
        val (intern,_) = new_key_index (step meter)
          (numeric_key_hash (step meter)) (Vector.length values) scratch_limit
        fun one value = let
          val n = key_size value
          val amount = 128+32*n
          val _ = reserve meter amount
          val _ = charged := !charged+amount
          val (_,added) = intern (key value) (fn () => ())
        in if added then () else raise Fail "v2 duplicate table value" end
        val _ = Vector.app one values
      in !charged end
      fun unique values size key =
        let val charged = distinct values size key
        in release meter charged end
      val _ = unique descriptors (fn _ => 2)
        (fn {compatibility,schema,...}:descriptor => [compatibility,schema])
      val _ = unique types
        (fn Var _ => 2 | Oper (_,_,args) => 3+Vector.length args)
        (fn Var n => [0,n] | Oper (thy,name,args) =>
          1::thy::name::vector_list args)
      val _ = unique terms
        (fn Const _ => 4 | _ => 3)
        (fn Free (n,t) => [0,n,t] | Bound (n,t) => [1,n,t]
          | Const (thy,n,t) => [2,thy,n,t] | Apply (f,x) => [3,f,x]
          | Abs (t,b) => [4,t,b])
      val _ = unique goals
        (fn {hypotheses,...}:goal => 1+Vector.length hypotheses)
        (fn {hypotheses,conclusion}:goal =>
          conclusion::vector_list hypotheses)
      val _ = unique bindings (fn _ => 3)
        (fn {descriptor,name,goal}:binding => let
          val {compatibility,...} = Vector.sub(descriptors,descriptor)
        in [compatibility,name,goal] end)
      fun vector_compare (left,right) = let
        val n = Int.min(Vector.length left,Vector.length right)
        fun loop i = if i=n then
            Int.compare(Vector.length left,Vector.length right)
          else (step meter (); case Int.compare
            (Vector.sub(left,i),Vector.sub(right,i)) of
              EQUAL => loop (i+1) | order => order)
      in loop 0 end
      fun subject_compare (Anonymous x,Anonymous y) = Int.compare(x,y)
        | subject_compare (Saved x,Saved y) = Int.compare(x,y)
        | subject_compare (Anonymous _,Saved _) = LESS
        | subject_compare (Saved _,Anonymous _) = GREATER
      fun doc_compare (left:document,right:document) =
        (step meter (); case Int.compare(#descriptor left,#descriptor right) of
           EQUAL => (case subject_compare (#subject left,#subject right) of
             EQUAL => vector_compare (#raw left,#raw right) | order => order)
         | order => order)
      val _ = cells meter (Vector.length documents) 192
      val temporary = ref (dempty doc_compare)
      val _ = Vector.app (fn doc =>
        if dmem doc (!temporary) then raise Fail "v2 duplicate document"
        else temporary := dadd doc () (!temporary)) documents
      val _ = temporary := dempty doc_compare
      val _ = release meter (32+192*Vector.length documents)
      val _ = cells meter (Vector.length types+Vector.length terms) 8
      val type_heights = Array.array (Vector.length types,0)
      val term_heights = Array.array (Vector.length terms,0)
      fun maximum values lookup = Vector.foldl
        (fn (i,n) => Int.max(n,lookup i)) 0 values
      val _ = Vector.appi (fn (i,value) => let
        val height = case value of Var _ => 1
          | Oper (_,_,args) => 1+maximum args
              (fn j => Array.sub(type_heights,j))
        val _ = if height <= 4096 then () else
          raise CodecFailure (Resource "type depth")
      in Array.update(type_heights,i,height) end) types
      fun th i = Array.sub(type_heights,i)
      fun mh i = Array.sub(term_heights,i)
      val _ = Vector.appi (fn (i,value) => let
        val height = 1+(case value of Free (_,t) => th t
          | Bound (_,t) => th t | Const (_,_,t) => th t
          | Apply (f,x) => Int.max(mh f,mh x)
          | Abs (t,b) => Int.max(th t,mh b))
        val _ = if height <= 4097 then () else
          raise CodecFailure (Resource "recipe depth")
      in Array.update(term_heights,i,height) end) terms
      val _ = release meter
        (32+8*(Vector.length types+Vector.length terms))
      (* Atom order is lexical; every other table is first-use postorder.
         Shared nodes are visited once, with depth bounded above beforehand. *)
      fun flags n = (cells meter n 8; Array.array(n,false))
      val ua=flags (Vector.length atoms)
      val ud=flags (Vector.length descriptors)
      val ut=flags (Vector.length types)
      val um=flags (Vector.length terms)
      val ug=flags (Vector.length goals)
      val ub=flags (Vector.length bindings)
      val uk=flags (Vector.length documents)
      val nd=ref 0 and nt=ref 0 and nm=ref 0
      val ng=ref 0 and nb=ref 0 and nk=ref 0
      fun atom i = Array.update(ua,i,true)
      fun first seen next i children =
        (step meter (); if Array.sub(seen,i) then () else
          (children ();
           if i= !next then () else raise Fail "v2 table order";
           next := !next+1; Array.update(seen,i,true)))
      fun descriptor i = first ud nd i (fn () => let
        val {compatibility,schema,witness} = Vector.sub(descriptors,i)
      in atom compatibility; atom schema; Option.app atom witness end)
      fun typ i = first ut nt i (fn () => case Vector.sub(types,i) of
          Var n => atom n
        | Oper (thy,name,args) =>
            (atom thy; atom name; Vector.app typ args))
      fun term i = first um nm i (fn () => case Vector.sub(terms,i) of
          Free (n,t) => (atom n; typ t) | Bound (_,t) => typ t
        | Const (thy,n,t) => (atom thy; atom n; typ t)
        | Apply (f,x) => (term f; term x) | Abs (t,b) => (typ t; term b))
      fun goal i = first ug ng i (fn () => let
        val {hypotheses,conclusion} = Vector.sub(goals,i)
      in Vector.app term hypotheses; term conclusion end)
      fun binding current i = let
        val {descriptor=d,name,goal=g} = Vector.sub(bindings,i)
        val {compatibility=c,...} = Vector.sub(descriptors,d)
        val {compatibility=expected,...} = Vector.sub(descriptors,current)
        val _ = if c=expected then () else raise Fail "v2 binding context"
      in first ub nb i (fn () =>
        (if d=current then () else raise Fail "v2 binding descriptor";
         atom name; goal g)) end
      fun document i = first uk nk i (fn () => let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
      in descriptor d;
         (case subject of Anonymous g => goal g | Saved b => binding d b);
         Vector.app atom raw end)
      val _ = Vector.app (fn {document=d,premises,origins,...}:row => let
        val {descriptor=current,...} = Vector.sub(documents,d)
      in document d; Vector.app (binding current) premises;
         Vector.app atom origins end) rows
      val _ = if List.all (fn used => Array.all (fn x => x) used)
        [ua,ud,ut,um,ug,ub,uk] then () else raise Fail "v2 unused table value"
      val _ = release meter (7*32+8*(Vector.length atoms+
        Vector.length descriptors+Vector.length types+Vector.length terms+
        Vector.length goals+Vector.length bindings+Vector.length documents))
    in () end
    (* The legacy string table contains controls/origins, saved identities and
       document keys, not standalone goal strings. Binding/document grammar
       tags are disjoint and their checked structured tables are injective.
       Only arbitrary control atoms can equal a value from another category. *)
    fun logical_size meter
        ({atoms,descriptors,documents,bindings,rows,...}:arena)
        ({binding,document,...}:materialized) = let
      val _ = cells meter (Vector.length atoms) 8
      val controls = Array.array (Vector.length atoms,false)
      fun control i = Array.update(controls,i,true)
      val _ = Vector.app (fn {compatibility,schema,witness}:descriptor =>
        (control compatibility; control schema; Option.app control witness))
        descriptors
      val _ = Vector.app (fn {origins,...}:row =>
        Vector.app control origins) rows
      fun find text = let
        fun search a b = if a=b then NONE else let
          val _ = step meter ()
          val middle = a+(b-a) div 2
        in case codec_string_compare (text,Vector.sub(atoms,middle)) of
            EQUAL => SOME middle | LESS => search a middle
          | GREATER => search (middle+1) b end
      in search 0 (Vector.length atoms) end
      val strings = ref 0 and string_bytes = ref (4:IntInf.int)
      fun add text = (strings := !strings+1;
        string_bytes := !string_bytes+4+IntInf.fromInt(size text))
      val _ = Vector.appi (fn (i,text) =>
        if Array.sub(controls,i) then add text else ()) atoms
      fun structured text = case find text of
          SOME i => if Array.sub(controls,i) then () else add text
        | NONE => add text
      val _ = Vector.appi (fn (i,_) => structured (binding i)) bindings
      val _ = Vector.appi (fn (i,_) => structured (document i)) documents
      val _ = if !strings <= 4194304 then () else
        raise CodecFailure (Resource "count")
      val descriptor_bytes = Vector.foldl
        (fn ({witness,...}:descriptor,n) => n+16+
          (if Option.isSome witness then 4 else 0)) (4:IntInf.int) descriptors
      fun row_size ({document=d,premises,origins,...}:row,n) = let
        val {subject,features,...} = Vector.sub(documents,d)
        val feature_bytes = Vector.foldl (fn (f,n) =>
          n+4+IntInf.fromInt(size (Int.toString f))) (0:IntInf.int) features
      in n+36+(case subject of Anonymous _ => 0 | Saved _ => 4)+feature_bytes+
        4*IntInf.fromInt(Vector.length premises+Vector.length origins) end
      val row_bytes = Vector.foldl row_size (4:IntInf.int) rows
      val size = 20+ !string_bytes+descriptor_bytes+row_bytes
      val _ = release meter (32+8*Vector.length atoms)
    in if size <= IntInf.fromInt limit then IntInf.toInt size
       else raise CodecFailure (Resource "wire") end
    (* This pass computes the retained admission bytes from lengths and exact
       structured IDs before constructing any complete compatibility key. *)
    fun payload_preflight meter
        ({atoms,documents,bindings,rows,...}:arena)
        ({binding_size,document_size,...}:materialized) = let
      val _ = cells meter (Vector.length bindings+Vector.length documents) 8
      val seen_bindings = Array.array(Vector.length bindings,false)
      val seen_documents = Array.array(Vector.length documents,false)
      val key_charge = ref 4096
      val _ = reserve meter 4096
      val (proof,_) = new_key_index (step meter)
        (numeric_key_hash (step meter)) (#observations limits) scratch_limit
      fun framed n = IntInf.fromInt(size (Int.toString n)+1)+IntInf.fromInt n
      fun check maximum n = if n <= IntInf.fromInt maximum then () else
        raise CodecFailure (Resource "semantic state")
      val payload = ref (0:IntInf.int)
      val incidences = ref (0:IntInf.int)
      fun row ({document=d,premises,origins,bytes,incidences=n,...}:row) = let
        val amount = 128+32*(Vector.length premises+1)
        val _ = reserve meter amount
        val _ = key_charge := !key_charge+amount
        val (_,added) = proof (d::vector_list premises) (fn () => ())
        val _ = if added then () else raise Fail "v2 duplicate proof"
        val {raw,...} = Vector.sub(documents,d)
        val expected = Vector.length raw*Vector.length premises
        val _ = if n=expected then () else raise Fail "incidences"
        val _ = check (#incidences limits) (IntInf.fromInt n)
        val _ = incidences := !incidences+IntInf.fromInt n
        val _ = check (#total_incidences limits) (!incidences)
        val origin_bytes = Vector.foldl (fn (i,total) =>
          total+framed (size (Vector.sub(atoms,i)))) (0:IntInf.int) origins
        fun premise (i,total) = if Array.sub(seen_bindings,i) then total else
          (Array.update(seen_bindings,i,true); total+framed(binding_size i))
        val premise_bytes = Vector.foldl premise (0:IntInf.int) premises
        val doc_bytes = if Array.sub(seen_documents,d) then 0 else
          (Array.update(seen_documents,d,true);
           IntInf.fromInt(document_size d))
        val _ = payload := !payload+IntInf.fromInt bytes+
          origin_bytes+premise_bytes+doc_bytes
        val _ = check (#payload_bytes limits) (!payload)
      in () end
      val _ = Vector.app row rows
      val _ = release meter (!key_charge+32+
        8*(Vector.length bindings+Vector.length documents))
    in IntInf.toInt (!payload) end
    local
      datatype prepared = Prepared of
        {arena:arena,view:materialized,legacy_size:int,payload:int,meter:meter}
    in
      fun prepare meter arena = let
        val _ = check_layout meter arena
        val view = materializer meter arena
        val payload = payload_preflight meter arena view
        val size = logical_size meter arena view
      in Prepared {arena=arena,view=view,legacy_size=size,
        payload=payload,meter=meter} end
      fun with_prepared (Prepared value) f = f value
    end
  end
