  (* Only the private, completely preflighted arena reaches this adapter.
     Source IDs tag documents and bindings separately; rebound IDs name exact
     canonical strings and have their independent admission-bound domain. *)
  fun decode_v2_owner certify current ctx prepared =
    V2Syntax.with_prepared prepared
      (fn {arena,view,meter,legacy_size,...} => let
      val {atoms,descriptors,bindings,documents,rows,...}:V2Syntax.arena = arena
      val Context {names=target_names,compatibility=now,
        schema=now_schema,...} = ctx
      val proofs = new_v2_certificates current ctx prepared
      val nd = Vector.length documents
      val nb = Vector.length bindings
      val _ = V2Syntax.cells meter (nd+nb) 80
      val neutral = Array.array(nb,NONE : v2_goal_certificate option)
      val mapped = Array.array(nb,NONE : (string*bool) option option)
      val active_saved = Array.array(nb,false)
      val checked_docs = Array.array(nd,false)
      val active_docs = Array.array(nd,NONE : v2_goal_certificate option)
      val mapped_docs = Array.array(nd,NONE : (string*string option) option)
      val origins_seen = Array.array(Vector.length atoms,false)
      val _ = V2Syntax.cells meter (Vector.length atoms) 8
      val certified = Array.array(Vector.length descriptors,NONE : bool option)
      val _ = V2Syntax.cells meter (Vector.length descriptors) 8
      val previous = ref (NONE : observation_key option)
      val rebound = ref (dempty index_compare)
      val rebound_intern = ref (dempty codec_string_compare)
      val rebound_next = ref 0
      val source_rebound = Array.array(nd+nb,NONE : (string*int) option)
      val feature_hash = new_feature_hash 65536 16777216
        (64*IntInf.fromInt legacy_size)
      fun atom i = Vector.sub(atoms,i)
      fun descriptor i = let
        val {compatibility,schema,witness} = Vector.sub(descriptors,i)
      in (atom compatibility,atom schema,Option.map atom witness) end
      fun authorized i = case Array.sub(certified,i) of SOME answer => answer
        | NONE => let
            val (compatibility,schema,witness) = descriptor i
            val answer = case witness of NONE => false | SOME value =>
              same (schema,now_schema) andalso certify
                {compatibility=compatibility,schema=schema,witness=value}
            val _ = #current proofs ()
            val _ = Array.update(certified,i,SOME answer)
          in answer end
      fun binding_goal i = #goal (Vector.sub(bindings,i))
      fun source_binding compatibility i = let
        val {name,goal,...} = Vector.sub(bindings,i)
        val _ = if atom name<>"" then () else raise Fail "saved name"
      in case Array.sub(neutral,i) of
          SOME proof => #use_neutral proofs compatibility goal proof
        | NONE => let val proof = #neutral proofs compatibility goal
          in Array.update(neutral,i,SOME proof) end
      end
      fun target i = case Array.sub(mapped,i) of
          SOME (SOME value) => value
        | SOME NONE => raise UnavailableBinding
        | NONE => let
            val {descriptor=d,name,goal} = Vector.sub(bindings,i)
            val (compatibility,_,_) = descriptor d
            val name = atom name
            val candidate = if compatibility=now then #binding view i else
              bounded_sequence "saved-premise" [now,name,#goal view goal]
            val actual = Redblackmap.peek(target_names,name)
            val answer = case actual of NONE => NONE
              | SOME {identity,pure,...} => let
                  val canonical = Susp.force identity
                in if codec_string_compare(canonical,candidate)=EQUAL then
                     SOME (canonical,pure) else NONE end
            val _ = #current proofs ()
            val _ = Array.update(mapped,i,SOME answer)
          in case answer of SOME value => value
            | NONE => raise UnavailableBinding end
      fun rebind i = let
        val value = target i
        val _ = if Array.sub(active_saved,i) then #current proofs () else
          (ignore (#neutral proofs now (binding_goal i));
           Array.update(active_saved,i,true))
      in value end
      fun available [] = true
        | available (i::rest) =
            ((ignore (target i); available rest)
             handle UnavailableBinding => false)
      fun rebound_id (source,text) =
        case Array.sub(source_rebound,source) of
            SOME (canonical,n) =>
              if PolyML.pointerEq(canonical,text) orelse
                codec_string_compare(canonical,text)=EQUAL then n else
                raise CodecFailure (Internal "rebind cache target")
          | NONE => let
              val n = case Redblackmap.peek(!rebound_intern,text) of
                  SOME n => n
                | NONE => let val n = !rebound_next
                    val _ = if n < #observations limits*21 then () else
                      raise CodecFailure (Resource "rebind intern entries")
                    val _ = rebound_next := n+1
                    val _ = rebound_intern := dadd text n (!rebound_intern)
                  in n end
              val _ = Array.update(source_rebound,source,SOME(text,n))
            in n end
      fun check_origin i = if Array.sub(origins_seen,i) then () else
        (origin (atom i); Array.update(origins_seen,i,true))
      fun source_document d compatibility = let
        val {subject,raw,features,...} = Vector.sub(documents,d)
      in if Array.sub(checked_docs,d) then #current proofs () else let
        val hashes = unique Int.compare (map (fn i => let val text=atom i
          in feature_hash {owner=text,start=0,len=size text} end)
          (V2Syntax.vector_list raw))
        val _ = if hashes=V2Syntax.vector_list features then () else
          raise Fail "feature hashes"
        val _ = case subject of V2Syntax.Anonymous goal =>
            ignore (#neutral proofs compatibility goal)
          | V2Syntax.Saved i => source_binding compatibility i
        val _ = Array.update(checked_docs,d,true)
      in () end end
      fun target_document d = case Array.sub(mapped_docs,d) of
          SOME value => (#current proofs (); value)
        | NONE => let
            val {subject,descriptor=di,...} = Vector.sub(documents,d)
            val (compatibility,_,_) = descriptor di
            val original = #document view d
            val (subject_fact,subj) = case subject of
                V2Syntax.Anonymous goal => let
                  val _ = case Array.sub(active_docs,d) of
                      SOME proof => #use_live proofs goal proof
                    | NONE => let
                        val proof = #live proofs
                          (#neutral proofs compatibility goal)
                      in Array.update(active_docs,d,SOME proof) end
                in (NONE,sequence "anonymous" [#goal view goal]) end
              | V2Syntax.Saved i => let val (canonical,_) = rebind i
                in (SOME canonical,sequence "saved" [canonical]) end
            val key = if compatibility=now then original else
              case span_fields "document"
                {owner=original,start=0,len=size original} of
                  [_,schema,_,fs] => bounded_sequence "document"
                    [now,span_text schema,subj,span_text fs]
                | _ => raise CodecFailure (Internal "v2 document adapter")
            val result = (key,subject_fact)
            val _ = Array.update(mapped_docs,d,SOME result)
          in result end
      fun row ({document=d,premises,origins,representative,bytes,
                incidences}:V2Syntax.row) = let
        val _ = #current proofs ()
        val {descriptor=di,subject,features,...} = Vector.sub(documents,d)
        val (compatibility,schema,_) = descriptor di
        val ids = V2Syntax.vector_list premises
        val ps = map (#binding view) ids
        val key = #document view d
        val original_key = (key,ps)
        val _ = if ordered codec_string_compare ps then () else
          raise Fail "noncanonical proof sets"
        val _ = case !previous of NONE => () | SOME prior =>
          if observation_compare(prior,original_key)=LESS then () else
            raise Fail "duplicate or unordered proof"
        val _ = previous := SOME original_key
        val _ = app (source_binding compatibility) ids
        val _ = Vector.app check_origin origins
        val _ = source_document d compatibility
        val origin_ids = V2Syntax.vector_list origins
        val ordered_origins = List.filter (fn i => i<>representative)
          origin_ids @ [representative]
        val subject_fact = case subject of V2Syntax.Anonymous _ => NONE
          | V2Syntax.Saved i => SOME (#binding view i)
        val fs = V2Syntax.vector_list features
        fun make (key,c,subject,ps) p = Observation
          {key=(key,ps),document={key=key,compatibility=c,schema=schema,
            subject_fact=subject,features=fs},premises=ps,provenance=p,
           bytes=bytes+size(frame p),incidences=incidences}
        val original = map (make(key,compatibility,subject_fact,ps) o atom)
          ordered_origins
        val projected = if authorized di andalso available ids then
          ((let
            val (key',subject') = target_document d
            val targets = map rebind ids
            val ps' = map #1 targets
            val effective = List.mapPartial (fn (i,(p,pure)) =>
              if pure then NONE else SOME(nd+i,p)) (ListPair.zip(ids,targets))
            val all_ids = ListPair.map (fn (i,(p,_)) =>
              rebound_id(nd+i,p)) (ids,targets)
            val final_key = (rebound_id(d,key'),all_ids)
            val _ = track_collision rebound final_key (d,ids)
          in SOME(map (make(key',now,subject',ps') o atom) ordered_origins,
            effective,ListPair.zip(all_ids,ps')) end)
          handle UnavailableBinding => NONE) else NONE
        val _ = #current proofs ()
      in (original,projected) end
      val restored_rows = map row (V2Syntax.vector_list rows)
      val total = Vector.foldl
        (fn ({incidences,...}:V2Syntax.row,n) => n+incidences) 0 rows
      val _ = grant_incidence total
      val table = CheckedTable {rows=restored_rows,
        descriptors=Vector.mapi (fn (i,_) => descriptor i) descriptors,
        source_id_count=nd+nb,rebound_id_count= !rebound_next,
        rebound_intern= !rebound_intern}
      val _ = #current proofs ()
      val loaded = restore_checked (#current proofs) ctx table
      val _ = #current proofs ()
    in loaded end)
