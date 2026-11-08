    fun binding did compatibility wire = let
      val cid = atom compatibility
    in case #find binding_sources (cid,wire) of SOME id => id
      | NONE => with_fields "saved-premise" 3 wire (fn parts =>
          case parts of [c,name,statement] => let
            val _ = if span_compare(c,view compatibility)=EQUAL andalso
              #len name>0 then () else fail "saved compatibility/name"
            val name = atom_span name
            val g = goal statement
            val id = #intern bindings (#len wire) 128 (fn () =>
              {descriptor=did,name=name,goal=g}:V2Syntax.binding)
            val _ = #remember binding_sources ((cid,wire),id)
          in id end | _ => fail "saved shape") end
    fun document ({key,compatibility,schema,subject_fact,features}:document) =
      case #find document_sources key of
          SOME (id,old_features) => if old_features=features then id
            else fail "document feature disagreement"
        | NONE => let
          val did = descriptor compatibility schema
          val id = with_fields "document" 4 (view key) (fn parts =>
            case parts of [c,s,subject,raw] => let
              val _ = if span_compare(c,view compatibility)=EQUAL andalso
                span_compare(s,view schema)=EQUAL then () else
                fail "document descriptor"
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
              val _ = if ordered Int.compare features andalso
                length features<= #features limits then () else
                fail "numeric features"
            in with_fields "features" (#features limits) raw (fn values =>
              if not (ordered span_compare values) then fail "raw feature order"
              else let
                val ids = map atom_span values
                val amount = 192+8*(length ids+length features)
                val id = #intern documents (size key) amount (fn () =>
                  {descriptor=did,subject=subject,raw=Vector.fromList ids,
                    features=Vector.fromList features}:V2Syntax.document)
                val prior = #features (#sub documents id)
                fun agrees i [] = i=Vector.length prior
                  | agrees i (f::rest) = i<Vector.length prior andalso
                      compare_int(f,Vector.sub(prior,i))=EQUAL andalso
                      agrees (i+1) rest
                val _ = if agrees 0 features then () else
                  fail "document feature disagreement"
              in id end) end
            | _ => fail "document shape")
          (* Features and source strings are borrowed from the input state. *)
          val _ = #remember document_sources (key,(id,features))
        in id end
    val total_incidences = ref 0
    val total_bytes = ref 0
    fun row (_,e:entry,()) = let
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
      val n = Redblackmap.numItems (#provenance e)
      val _ = if n<=4194304 then () else resource "provenance count"
      val _ = V2Syntax.cells meter n 96
      val origins = dlist (#provenance e)
      val _ = if dmem provenance (#provenance e) then () else
        raise CodecFailure (Internal "representative provenance")
      val os = map (atom o #1) origins
      val representative = atom provenance
      val temporary = 192+8*(length ps+length os)
      val _ = reserve temporary
      val value = {document=d,premises=Vector.fromList ps,
        origins=Vector.fromList os,representative=representative,
        bytes=bytes,incidences=incidences}:V2Syntax.row
      val _ = wire_bytes (24+4*(length ps+length os))
      val _ = ignore (#push rows value)
      val _ = V2Syntax.release meter temporary
      val _ = V2Syntax.release meter (32+96*n)
    in () end
    val count = Redblackmap.numItems observations
    val _ = if count<= #observations limits then () else
      resource "observation count"
    val _ = Redblackmap.foldl row () observations
    val _ = app (fn f => f ())
      [#close_index atoms,#close_index descriptors,#close_index types,
       #close_index terms,#close_index goals,#close_index bindings,
       #close_index documents,#close descriptor_sources,#close goal_sources,
       #close binding_sources,#close document_sources]
    val _ = controls := dempty control_compare
    val _ = V2Syntax.release meter (192* !control_count)
    (* Sort authoritative atoms in place. Other records retain original atom
       IDs and are translated only while writing; no second arena is built. *)
    val na = #length atoms ()
    fun swap (i,j) = let
      val _ = step ()
      val a = #sub atoms i and b = #sub atoms j
    in #update atoms (i,b); #update atoms (j,a) end
    fun less (i,j) = compare_text(atom_text i,atom_text j)=LESS
    fun sift root stop = let val child=2*root+1 in
      if child>=stop then () else let
        val greater = if child+1<stop andalso less(child,child+1)
          then child+1 else child
      in if less(root,greater) then
           (swap(root,greater); sift greater stop) else () end end
    fun heap i = if i<0 then () else (sift i na; heap (i-1))
    fun sorted last = if last<=0 then () else
      (swap(0,last); sift 0 last; sorted (last-1))
    val _ = heap (na div 2-1)
    val _ = sorted (na-1)
    (* CRC needs its existing 4096-byte mandatory table after body writing.
       An optional remap must leave that known temporary allocation room. *)
    val V2Syntax.Meter {scratch,...} = meter
    val remap_room = IntInf.fromInt(V2Syntax.scratch_limit- !scratch-4096)
    val remap_bytes = 32+8*IntInf.fromInt na
    val mapping = ref (if remap_bytes<=remap_room andalso
        V2Syntax.optional_cells meter na 8 then
        SOME (Array.array(na,0)) else NONE)
    val mapping_charge = if Option.isSome (!mapping) then 32+8*na else 0
    fun fill i = if i=na then () else
      (step ();
       case !mapping of NONE => () | SOME values =>
         (Array.update(values,#original (#sub atoms i),i); fill (i+1)))
    val _ = fill 0
    fun atom_id original = let
      val _ = V2Syntax.reference na original
      fun find i = if i=na then
          raise CodecFailure (Internal "atom remap")
        else (step ();
          if #original (#sub atoms i)=original then i else find (i+1))
    in case !mapping of SOME values => Array.sub(values,original)
      | NONE => find 0 end
    fun close () =
      (mapping := NONE; V2Syntax.release meter mapping_charge;
       app (fn f => f ())
        [#discard atoms,#discard descriptors,#discard types,#discard terms,
         #discard goals,#discard bindings,#discard documents,#discard rows])
  in V2Encoding {atoms= #view atoms (),descriptors= #view descriptors (),
      types= #view types (),terms= #view terms (),goals= #view goals (),
      bindings= #view bindings (),documents= #view documents (),
      rows= #view rows (),atom_id=atom_id,bytes= !physical,
      meter=meter,close=close} end
