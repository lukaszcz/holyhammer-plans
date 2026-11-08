  (* Effective count IDs and all-premise IDs are distinct domains.
     Only checked frontends can construct this private owner table. *)
  type checked_row = observation list *
    (observation list * (int * string) list * (int * string) list) option
  datatype checked_table = CheckedTable of
    {rows:checked_row list,
     descriptors:(string * string * string option) vector,
     source_id_count:int,rebound_id_count:int,
     rebound_intern:(string,int) Redblackmap.dict}
  fun restore_checked current ctx
      (CheckedTable {rows,descriptors,source_id_count,rebound_id_count,
                     rebound_intern}) : loaded = let
    val _ = current ()
    val restore_fuel = case !shared_restore of SOME r => r | NONE => ref 0
    fun restore_charge n = if n >= 0 andalso n <= !restore_limit - !restore_fuel
      then restore_fuel := !restore_fuel+n
      else raise CodecFailure (Resource "restore work")
    fun insert (o1,s) = let
      val t = add {epoch=epoch s,observation=o1} s
      in case #outcome t of Rejected _ =>
           raise CodecFailure (Resource "semantic state")
         | _ => #state t end
    val Context {environment,generation,namespace,namespace_generation,
                 compatibility,schema,names,identities,background_oracles} = ctx
    fun fresh n = let val candidate = "fixture-inert-" ^ Int.toString n in
      if Vector.exists (fn (c,_,_) => c=candidate) descriptors then fresh (n+1)
      else candidate end
    val inert_context = Context {environment=environment,generation=generation,
      namespace=namespace,namespace_generation=namespace_generation,
      compatibility=fresh 0, schema=schema, names=names, identities=identities,
      background_oracles=background_oracles}
    val loaded = Thread_Attributes.with_attributes
      Thread_Attributes.no_interrupts
      (fn original => let
        val old_hook = !codec_restore_step
        val _ = codec_restore_step := restore_charge
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original (fn _ => let
            val _ = (!codec_restore_probe) ()
            val retained = foldl insert (empty inert_context)
              (List.concat (map #1 rows))
            val selected = List.concat (List.mapPartial
              (fn (_,projected) => Option.map (fn (os,ps,all_ps) =>
                map (fn obs => (obs,ps,all_ps)) os) projected) rows)
            (* The unpublished projection only grows. Keep count cells local
               and mutable during decoding, then publish ordered immutable
               maps once. All quota and duplicate decisions stay in add. *)
            val staged_counts = ref (dempty codec_string_compare)
            val staged_df = ref (dempty Int.compare)
            (* These IDs were interned from exact rebound text while the
               rows were validated. Include pure premises in admission;
               count-row metadata intentionally excludes them. No admission
               reads the provisional premise map except this registry. *)
            val seen_premises = Array.array (rebound_id_count,false)
            fun batch_premises indexed_ps expected_ps ps unchanged = let
              val _ = if PolyML.pointerEq (ps,expected_ps) orelse
                list_compare codec_string_compare (ps,expected_ps)=EQUAL
                then () else
                  raise CodecFailure (Internal "restore admission premises")
              fun register ((i,p),bytes) =
                if Array.sub (seen_premises,i) then bytes else
                  (Array.update (seen_premises,i,true); bytes + size (frame p))
              val bytes = foldl register 0 indexed_ps
            in (unchanged,bytes) end
            (* Admission still owns document activity and first activation.
               Only the unpublished numeric DF cells are deferred; no quota
               or duplicate decision reads provisional DF. *)
            fun batch_df amount fs unchanged = let
              val _ = if amount = 1 then () else
                raise CodecFailure (Internal "restore document increment")
              fun document_feature f = let
                val _ = (!codec_restore_step) 50
              in case Redblackmap.peek (!staged_df,f) of
                  SOME n => n := !n + 1
                | NONE => staged_df := dadd f (ref 1) (!staged_df)
              end
              val _ = List.app document_feature fs
            in unchanged end
            (* A wire ID has one checked target binding throughout this
               decode. Cache its count row only after add admits an active
               observation. Different source IDs still meet in the exact
               canonical identity map, including cross-descriptor aliases. *)
            val staged_by_source = Array.array (source_id_count,NONE)
            fun batch_counts indexed_ps expected_ps amount ps fs unchanged = let
              val _ = if amount = 1 then () else
                raise CodecFailure (Internal "restore count increment")
              val _ = if PolyML.pointerEq (ps,expected_ps) orelse
                list_compare codec_string_compare (ps,expected_ps)=EQUAL
                then () else
                  raise CodecFailure (Internal "restore count premises")
              fun premise (i,p) = let
                val (total, cells) =
                  case Array.sub (staged_by_source,i) of
                    SOME row => row
                  | NONE => let
                      val row = case Redblackmap.peek (!staged_counts,p) of
                          SOME row => row
                        | NONE => let
                            val row = (ref 0, ref (dempty Int.compare))
                            val _ = staged_counts :=
                              dadd p row (!staged_counts)
                          in row end
                      val _ = Array.update (staged_by_source,i,SOME row)
                      in row end
                val _ = total := !total + 1
                fun feature f = let
                  val _ = (!codec_restore_step) 50
                  in case Redblackmap.peek (!cells, f) of
                      SOME n => n := !n + 1
                    | NONE => cells := dadd f (ref 1) (!cells)
                  end
                val _ = List.app feature fs
              in () end
              val _ = List.app premise indexed_ps
            in unchanged end
            fun insert_active
                ((o1 as Observation {premises,...},indexed_ps,all_ps),s) = let
              val ps = map #2 indexed_ps
              (* Only these decoder-local, fully rebound rows use this seam.
                 The outer decoder retains its final live-context fence. *)
              fun classified context _ =
                if PolyML.pointerEq (context,ctx) then (NONE,ps)
                else raise CodecFailure (Internal "restore context")
              val t = add_with_registration
                (batch_premises all_ps premises) (batch_counts indexed_ps ps)
                (update_document_with_df batch_df)
                classified
                {epoch=epoch s,observation=o1} s
              in case #outcome t of Rejected _ =>
                   raise CodecFailure (Resource "semantic state")
                 | _ => #state t end
            val provisional = foldl insert_active (empty ctx) selected
            val State {context,lineage,epoch,observations,documents,
                       premise_ids,ndocs,active,bytes,incidences,...} =
              provisional
            fun freeze (p,(total,cells)) = (p,
              {total = !total, frequencies = Redblackmap.fromOrderedList
                Int.compare (map (fn (f,n) => (f,!n)) (dlist (!cells)))})
            val counts = Redblackmap.fromOrderedList codec_string_compare
              (map freeze (dlist (!staged_counts)))
            val df = Redblackmap.fromOrderedList Int.compare
              (map (fn (f,n) => (f,!n)) (dlist (!staged_df)))
            (* Exact interning already provides lexicographic order. Filter
               its document/premise union rather than sorting or interning
               accepted premise text again. Partial marks cannot escape: any
               rejected admission aborts this entire unpublished decode. *)
            val premise_ids = Redblackmap.fromOrderedList codec_string_compare
              (List.mapPartial (fn (p,i) =>
                if Array.sub (seen_premises,i) then SOME (p,()) else NONE)
                (dlist (rebound_intern)))
            val projection = State {context=context,lineage=lineage,
              epoch=epoch,observations=observations,documents=documents,
              premise_ids=premise_ids,counts=counts,df=df,ndocs=ndocs,
              active=active,bytes=bytes,incidences=incidences}
            val _ = if #active (usage projection) =
                       #observations (usage projection)
                    then ()
                    else raise CodecFailure (Internal "inactive projection")
            val inactive = #observations (usage retained) -
                           #observations (usage projection)
          fun source_row ((original,projected), table) =
              case (original,projected) of
                (Observation {key=source,...} :: _,
                 SOME (Observation {key=target,...} :: _,_,_)) =>
                   dadd target source table
              | _ => table
            val source_keys = foldl source_row
              (dempty observation_compare) rows
            val witnesses = Vector.foldl (fn ((c,s,w), table) =>
              dadd (sequence "descriptor-v1" [c,s]) w table)
              (dempty codec_string_compare) descriptors
          in Loaded {projection=projection,retained=retained,
                     inactive=inactive,witnesses=witnesses,
                     source_keys=source_keys} end)) ()
        val _ = codec_restore_step := old_hook
      in Exn.release result end)
    val _ = current ()
  in loaded end
