(* Fixture-only grouped owner. Authority pairs are supplied by a trusted test
   harness; an on-disk witness or CRC does not itself certify compatibility. *)
structure Grouped =
struct
  type extensions = (observation_key, (string,unit) Redblackmap.dict * string)
    Redblackmap.dict
  type disk = {data:Prototype.loaded, reps:string list,
    by_current:(observation_key,observation_key) Redblackmap.dict,
    by_original:(observation_key,observation list option) Redblackmap.dict,
    original:(observation_key,observation list) Redblackmap.dict,
    extensions:extensions, extra:int}
  datatype payload = Disk of disk | Current of state
  datatype group = Group of {id:int, witness:string, old:string, payload:payload}
  fun stamp_compare ((i,k),(j,l)) =
    case Int.compare (i,j) of EQUAL => observation_compare (k,l) | ord => ord
  type stamps = ((int * observation_key), (IntInf.int * string)) Redblackmap.dict
  (* Four bounded numeric fields plus framing fit within 128 bytes. *)
  fun stamp_cost (_: (int * observation_key) * (IntInf.int * string)) =
    (128:IntInf.int)
  val stamp_byte_limit = IntInf.fromInt (16777216-32)
  datatype owner = Owner of
    {stamps:stamps, stamp_bytes:IntInf.int, next_stamp:IntInf.int, context:context, serial:IntInf.int, namespace_fresh:unit -> bool,
     authorities:(string * string) list, groups:group list, projection:state, totals:{observations:int,documents:int,incidences:int,
                               payload_bytes:int}}
  fun allowed authorities (witness,old) =
    List.exists (fn (w,o1) => Prototype.same (w,witness) andalso Prototype.same (o1,old)) authorities
  fun metrics (Group {payload,...}) = case payload of
      Disk {data,extra,...} => let
        val u = Prototype.retained_usage data
      in {observations= #observations u,documents= #documents u,
          active= #active u,incidences= #incidences u,
          payload_bytes= #payload_bytes u+extra} end
    | Current s => usage s
  fun add_bound limit a b = if b >= 0 andalso a <= limit-b then a+b
    else raise PrototypeFailure (Resource "combined group quota")
  fun totals groups = let
    fun step (g,{observations,documents,incidences,payload_bytes}) = let
      val u = metrics g
    in {observations=add_bound (#observations limits) observations (#observations u),
        documents=add_bound (#documents limits) documents (#documents u),
        incidences=add_bound (#total_incidences limits) incidences (#incidences u),
        payload_bytes=add_bound (#payload_bytes limits) payload_bytes (#payload_bytes u)}
    end
  in foldl step {observations=0,documents=0,incidences=0,payload_bytes=0} groups end
  fun origin (Observation {provenance,...}) = provenance
  fun representatives (Prototype.Loaded {rows,...}) = map (fn (original,_) =>
    case rev original of [] => raise Fail "empty original provenance"
      | obs::_ => origin obs) rows
  fun exact_projection (Prototype.Loaded {projection,rows,...}) reps = let
    val _ = if length rows=length reps then () else raise Fail "representative count"
    fun find wanted obs = List.find (fn x => Prototype.same (origin x,wanted)) obs
    fun select ((original,projected),wanted) = let
      val _ = case find wanted original of SOME _ => ()
        | NONE => raise Fail "representative not in provenance set"
    in case projected of NONE => NONE | SOME xs =>
       (case find wanted xs of SOME v => SOME v
        | NONE => raise Fail "projected representative missing") end
    val chosen = List.mapPartial select (ListPair.zip (rows,reps))
    val State {context,lineage,epoch,observations,documents,premise_ids,
               counts,df,ndocs,active,bytes,incidences} = projection
    fun set (obs as Observation {key,...},table) =
      case Redblackmap.peek (table,key) of NONE => raise Fail "projection entry missing"
      | SOME (entry:entry) => dadd key {observation=obs,
          provenance= #provenance entry, reason= #reason entry,
          effective= #effective entry} table
    val observations = foldl set observations chosen
  in State {context=context,lineage=lineage,epoch=epoch,
       observations=observations,documents=documents,premise_ids=premise_ids,
       counts=counts,df=df,ndocs=ndocs,active=active,bytes=bytes,
       incidences=incidences} end
  fun key_of (Observation {key,...}) = key
  fun remade (Observation {key,document,premises,provenance,bytes,incidences}) p =
    Observation {key=key,document=document,premises=premises,provenance=p,
      bytes=bytes-size (frame provenance)+size (frame p),incidences=incidences}
  fun disk data reps extensions = let
    val Prototype.Loaded {rows,...} = data
    val original = ref (dempty observation_compare)
    val by_current = ref (dempty observation_compare)
    val by_original = ref (dempty observation_compare)
    fun row (olds,projected) = let
      val first = case olds of x::_ => x | [] => raise Fail "empty original row"
      val key = key_of first
      val _ = original := dadd key olds (!original)
      val _ = by_original := dadd key projected (!by_original)
      val _ = case projected of SOME (x::_) =>
          by_current := dadd (key_of x) key (!by_current)
        | SOME [] => raise Fail "empty projection row" | NONE => ()
    in () end
    val _ = app row rows
    fun verify (key,(origins,latest),(extra,())) = let
      val originals = case Redblackmap.peek (!original,key) of
          SOME xs => xs | NONE => raise Fail "unknown extension key"
      val _ = if dmem latest origins then () else raise Fail "extension representative"
      fun one (p,_,sum) = let
        val _ = Prototype.origin p
        val _ = if List.exists (fn obs => Prototype.same (origin obs,p)) originals
                then raise Fail "duplicate extension origin" else ()
        val n = size (frame p)
      in if n <= #payload_bytes limits-sum then sum+n
         else raise PrototypeFailure (Resource "extension bytes") end
      val total = Redblackmap.foldl one extra origins
    in (total,()) end
    val (extra,()) = Redblackmap.foldl verify (0,()) extensions
  in Disk {data=data,reps=reps,by_current= !by_current,
           by_original= !by_original,original= !original,
           extensions=extensions,extra=extra} end
  fun group_projection (Group {payload,...}) = case payload of
      Current s => s
    | Disk {data,reps,by_original,extensions,...} => let
        val base = exact_projection data reps
        fun insert (obs,state) = let
          val t = add {epoch=epoch state,observation=obs} state
        in case #outcome t of Rejected _ =>
             raise PrototypeFailure (Resource "extension projection")
           | Incompatible _ => raise PrototypeFailure (Internal "inactive extension")
           | _ => #state t end
        fun extend (key,(origins,latest),state) =
          case Redblackmap.peek (by_original,key) of
            SOME (SOME (template::_)) => let
              val others = List.filter (fn (p,_) => not (Prototype.same (p,latest)))
                (dlist origins)
              val ordered = others @ [(latest,())]
            in foldl (fn ((p,_),st) => insert (remade template p,st)) state ordered end
          | SOME NONE => state | _ => raise Fail "extension target"
      in Redblackmap.foldl extend base extensions end
  fun entries (State {observations,...}) = let
    fun unpack (_,e:entry) = let
      val Observation {key,document,premises,provenance,bytes,incidences} =
        #observation e
      fun one (p,_) = Observation {key=key,document=document,premises=premises,
        provenance=p,bytes=bytes-size (frame provenance)+size (frame p),
        incidences=incidences}
      val others = List.filter (fn (p,_) => not (Prototype.same (p,provenance)))
                     (dlist (#provenance e))
      val _ = if dmem provenance (#provenance e) then ()
              else raise Fail "representative not in provenance set"
    in map one (others @ [(provenance,())]) end
  in List.concat (map unpack (dlist observations)) end
  fun combine ctx [] = empty ctx
    | combine _ [g] = group_projection g
    | combine ctx groups = let
        fun insert (obs,s) = let val tr = add {epoch=epoch s,observation=obs} s
          in case #outcome tr of Rejected _ =>
               raise PrototypeFailure (Resource "group projection")
             | Incompatible _ => raise PrototypeFailure (Internal "inactive projection")
             | _ => #state tr end
      in foldl insert (empty ctx)
           (List.concat (map (entries o group_projection) groups)) end
  (* Reapply only bounded latest-per-record stamps, in event order.  A
     stamp for a currently inactive group is checked but cannot activate it. *)
  fun stamped_projection ctx groups stamps = let
    val base = combine ctx groups
    fun locate id = case List.find (fn Group {id=i,...} => i=id) groups of
        SOME g => g | NONE => raise Fail "stamp group missing"
    fun source (id,key,p) =
      case locate id of Group {payload,...} => (case payload of
          Disk {original,by_original,extensions,...} => let
            val originals = case Redblackmap.peek (original,key) of
                SOME xs => xs | NONE => raise Fail "stamp record missing"
            val extra = case Redblackmap.peek (extensions,key) of
                NONE => false | SOME (origins,_) => dmem p origins
            val _ = if extra orelse
                List.exists (fn obs => Prototype.same (origin obs,p)) originals
              then () else raise Fail "stamp provenance missing"
          in case Redblackmap.peek (by_original,key) of
              SOME (SOME (template::_)) => SOME (remade template p)
            | SOME NONE => NONE | _ => raise Fail "stamp projection missing" end
        | Current state => let
            val State {observations,...} = state
            val entry = case Redblackmap.peek (observations,key) of SOME e => e
              | NONE => raise Fail "stamp record missing"
            val _ = if dmem p (#provenance entry) then ()
                    else raise Fail "stamp provenance missing"
          in if Option.isSome (#reason entry) then NONE
             else SOME (remade (#observation entry) p) end)
    fun rank (_, (time,_)) (_, (later,_)) =
      IntInf.compare (time,later) <> GREATER
    val ordered = sort rank (dlist stamps)
    fun apply (((id,key),(_,p)),state) = case source (id,key,p) of
        NONE => state
      | SOME (obs as Observation {key=current,provenance,...}) => let
          val State {context,lineage,epoch,observations,documents,premise_ids,
                     counts,df,ndocs,active,bytes,incidences} = state
          val entry = case Redblackmap.peek (observations,current) of
              SOME e => e | NONE => raise Fail "stamp active record missing"
          val _ = if dmem provenance (#provenance entry) then ()
                  else raise Fail "stamp active provenance missing"
          val observations = dadd current {observation=obs,
            provenance= #provenance entry,reason= #reason entry,
            effective= #effective entry} observations
        in State {context=context,lineage=lineage,epoch=epoch,
             observations=observations,documents=documents,premise_ids=premise_ids,
             counts=counts,df=df,ndocs=ndocs,active=active,bytes=bytes,
             incidences=incidences} end
  in foldl apply base ordered end
  fun check_namespace check =
    ((if check () then () else raise PrototypeFailure (Unauthorized "namespace changed"))
     handle Interrupt => raise Interrupt
          | PrototypeFailure e => raise PrototypeFailure e
          | _ => raise PrototypeFailure (Unauthorized "namespace witness unavailable"))
  fun owner ctx authorities namespace_fresh groups stamps next_stamp = let
    val _ = check_namespace namespace_fresh
    val _ = if length authorities <= 64 then ()
            else raise PrototypeFailure (Resource "authority count")
    val _ = if length groups <= 64 then ()
            else raise PrototypeFailure (Resource "group count")
    fun control (Group {witness,old,...},used) =
      if witness<>"" andalso old<>"" andalso
         size witness <= 16777216-used andalso
         size old <= 16777216-used-size witness
      then used + size witness + size old
      else raise PrototypeFailure (Resource "group control")
    val _ = foldl control 0 groups
    val Context {environment,...} = ctx
    val serial = Context.mutation_serial ()
    val _ = if PolyML.pointerEq (environment,Context.snapshot ()) then ()
            else raise PrototypeFailure (Unauthorized "stale group context")
    val total = totals groups
    val stamp_bytes = Redblackmap.foldl
      (fn (key,value,n) => n + stamp_cost (key,value)) 0 stamps
    val _ = if stamp_bytes <= stamp_byte_limit then ()
            else raise PrototypeFailure (Resource "stamp bytes")
    val projection = stamped_projection ctx groups stamps
    val _ = check_namespace namespace_fresh
    val _ = if PolyML.pointerEq (environment,Context.snapshot ()) andalso
               serial=Context.mutation_serial () then ()
            else raise PrototypeFailure (Unauthorized "changed group context")
  in Owner {context=ctx,serial=serial,namespace_fresh=namespace_fresh,
            authorities=authorities,groups=groups,projection=projection,
            totals=total,stamps=stamps,stamp_bytes=stamp_bytes,next_stamp=next_stamp} end
  fun check_fresh (Owner {context=Context {environment,...},serial,namespace_fresh,...}) =
    (check_namespace namespace_fresh;
     if PolyML.pointerEq (environment,Context.snapshot ()) andalso
        serial=Context.mutation_serial () then ()
     else raise PrototypeFailure (Unauthorized "changed group context"))
  fun projection (owner as Owner {projection,...}) =
    (check_fresh owner; projection)
  fun summary (Owner {groups,totals,...}) =
    {groups=length groups, observations= #observations totals,
     documents= #documents totals, incidences= #incidences totals,
     payload_bytes= #payload_bytes totals}
  fun group_descriptors (own as Owner {groups,authorities,...}) =
    (check_fresh own;
     map (fn Group {id,witness,old,...} =>
       (id,witness,old,allowed authorities (witness,old))) groups)
  fun empty_owner ctx authorities namespace_fresh =
    owner ctx authorities namespace_fresh [] (dempty stamp_compare) 1
  fun reset (prior as Owner {context,authorities,namespace_fresh,...}) =
    (check_fresh prior; empty_owner context authorities namespace_fresh)
  (* Test-only work counter: pure add calls in the owner update path. *)
  val update_calls = ref 0
  val update_probe_noop = (fn () => ())
  val update_probe = ref update_probe_noop
  fun counted_add args state = (update_calls := !update_calls+1; add args state)
  fun update (prior as Owner
      {context,serial,namespace_fresh,authorities,groups,projection,stamps,stamp_bytes,next_stamp,...})
             witness old selector obs = let
    val _ = check_fresh prior
    val _ = update_calls := 0
    val _ = (!update_probe) ()
    val Context {compatibility,...} = context
    val _ = if allowed authorities (witness,old) andalso
               Prototype.same (old,compatibility) then ()
            else raise PrototypeFailure (Unauthorized "group update authority")
    val tr = counted_add {epoch=epoch projection,observation=obs} projection
    val result = #outcome tr
    val projected = #state tr
    val Observation {key,provenance,...} = obs
    val State {observations=projected_entries,...} = projection
    val exact_duplicate = case Redblackmap.peek (projected_entries,key) of
        SOME e => dmem provenance (#provenance e) | NONE => false
    fun matching (Group {payload,...}) = case payload of
        Disk {by_current,...} => Option.isSome (Redblackmap.peek (by_current,key))
      | Current (State {observations,...}) =>
          Option.isSome (Redblackmap.peek (observations,key))
    (* A duplicate in another witness group is not evidence that this
       witness group recorded the origin. Preserve per-group provenance. *)
    fun witnessed_origin (Group {witness=w,payload,...}) =
      if not (Prototype.same (w,witness)) then false
      else case payload of
          Current (State {observations,...}) =>
            (case Redblackmap.peek (observations,key) of
                SOME e => dmem provenance (#provenance e) | NONE => false)
        | Disk {by_current,original,extensions,...} =>
            (case Redblackmap.peek (by_current,key) of NONE => false
             | SOME source =>
                (case Redblackmap.peek (original,source) of NONE => false
                 | SOME obslist =>
                    List.exists (fn item => Prototype.same (origin item,provenance))
                      obslist orelse
                    (case Redblackmap.peek (extensions,source) of
                        SOME (origins,_) => dmem provenance origins | NONE => false)))
    fun group_id (Group {id,...}) = id
    fun eligible (Group {witness=w,old=o1,...}) =
      Prototype.same (w,witness) andalso allowed authorities (w,o1)
    val matches = List.filter (fn g => eligible g andalso matching g) groups
    fun unique [] = NONE
      | unique [g] = SOME g
      | unique _ = raise PrototypeFailure (Unauthorized "ambiguous group")
    val selected = case selector of
        SOME id => (case List.find (fn g => group_id g=id) groups of
            NONE => raise PrototypeFailure (Unauthorized "unknown group")
          | SOME g => if not (eligible g) then
                raise PrototypeFailure (Unauthorized "group authority")
              else if matching g then SOME g
              else (case g of Group {payload=Current _,old=o1,...} =>
                    if Prototype.same (o1,old) then SOME g
                    else raise PrototypeFailure (Unauthorized "group descriptor")
                  | _ => raise PrototypeFailure (Unsupported "new record in disk group")))
      | NONE => (case unique matches of SOME g => SOME g | NONE =>
          unique (List.filter (fn Group {witness=w,old=o1,payload,...} =>
            Prototype.same (w,witness) andalso Prototype.same (o1,old) andalso
            (case payload of Current _ => true | _ => false)) groups))
    val exact_in_selected = exact_duplicate andalso
      (case selected of SOME g => witnessed_origin g | NONE => false)
    fun replace target [] = raise Fail "selected group missing"
      | replace target (g::rest) =
        if group_id g <> target then
          let val (tail,id,source) = replace target rest
          in (g::tail,id,source) end
        else case g of Group {id,witness=w,old=o1,payload} =>
          (case payload of
             Current state => let
               val t = counted_add {epoch=epoch state,observation=obs} state
               val _ = case #outcome t of Rejected _ =>
                   raise PrototypeFailure (Resource "group update")
                 | Incompatible _ => raise PrototypeFailure (Unauthorized "inactive update")
                 | _ => ()
             in (Group {id=id,witness=w,old=o1,payload=Current (#state t)}::rest,id,key) end
           | Disk {data,reps,by_current,by_original,original,extensions,extra} => let
               val source = case Redblackmap.peek (by_current,key) of SOME k => k
                 | NONE => raise Fail "missing current extension target"
               val (origins,_) = case Redblackmap.peek (extensions,source) of
                   SOME pair => pair | NONE => (dempty prototype_string_compare,provenance)
               val origins = dadd provenance () origins
               val extensions = dadd source (origins,provenance) extensions
               val amount = size (frame provenance)
               val _ = if amount <= #payload_bytes limits-extra then ()
                       else raise PrototypeFailure (Resource "extension bytes")
               val payload = Disk {data=data,reps=reps,by_current=by_current,
                 by_original=by_original,original=original,
                 extensions=extensions,extra=extra+amount}
             in (Group {id=id,witness=w,old=o1,payload=payload}::rest,id,source) end)
    fun append () = let
      val id = case rev groups of [] => 0 | Group {id,...}::_ => id+1
      val t = counted_add {epoch=0,observation=obs} (empty context)
      val _ = case #outcome t of Rejected _ =>
          raise PrototypeFailure (Resource "group update")
        | Incompatible _ => raise PrototypeFailure (Unauthorized "inactive update")
        | _ => ()
    in (groups @ [Group {id=id,witness=witness,old=old,payload=Current (#state t)}],
        id,key) end
    fun build () = let
      val (groups',group_id,source) =
        case selected of SOME g => replace (group_id g) groups | NONE => append ()
      val stampkey = (group_id,source)
      fun inactive (Group {payload=Disk (d:disk),...}) =
            Prototype.inactive_count (#data d) > 0
        | inactive _ = false
      val needs_stamp = not exact_duplicate andalso
        (result=Duplicate orelse (result=Accepted andalso List.exists inactive groups))
      val _ = if needs_stamp andalso next_stamp > 18446744073709551615
              then raise PrototypeFailure (Resource "stamp sequence") else ()
      val prior_cost = case Redblackmap.peek (stamps,stampkey) of
          SOME value => stamp_cost (stampkey,value) | NONE => 0
      val stamp_bytes' = if needs_stamp then
          stamp_bytes - prior_cost + stamp_cost (stampkey,(next_stamp,provenance))
        else stamp_bytes
      val _ = if stamp_bytes' <= stamp_byte_limit then ()
              else raise PrototypeFailure (Resource "stamp bytes")
      val stamps' = if needs_stamp then
        dadd stampkey (next_stamp,provenance) stamps else stamps
      val next_stamp' = if needs_stamp then next_stamp+1 else next_stamp
      val _ = if Redblackmap.numItems stamps' <= #observations limits then ()
              else raise PrototypeFailure (Resource "stamp count")
      val _ = if length groups' <= 64 then ()
              else raise PrototypeFailure (Resource "group count")
      val total = totals groups'
      val _ = check_fresh prior
      val next = Owner {context=context,serial=serial,namespace_fresh=namespace_fresh,
                        authorities=authorities,groups=groups',
                        projection=projected,totals=total,stamps=stamps',
                        stamp_bytes=stamp_bytes',next_stamp=next_stamp'}
    in (next,result) end
  in case result of
       Rejected _ => (check_fresh prior; (prior,result))
     | Incompatible _ => (check_fresh prior; (prior,result))
     | _ => if exact_in_selected then (check_fresh prior; (prior,result))
            else build () end
  fun test_interrupt owner witness old obs =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn original => let
        val prior = !update_probe
        val _ = update_probe := (fn () =>
          (Thread.interrupt (Thread.self ()); Thread.testInterrupt ()))
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original (fn _ =>
            update owner witness old NONE obs)) ()
        val _ = update_probe := prior
      in Exn.release result end)
  fun group_text (Group {id,witness,old,payload}) = let
    val (wire,reps,base) = case payload of
        Disk {data=Prototype.Loaded {wire,rows,...},reps,...} =>
          (wire,reps,map (fn (original,_) => case original of
             first::_ => (key_of first,map origin original)
           | [] => raise Fail "empty original row") rows)
      | Current (state as State {observations,...}) => let
          val all = dlist observations
        in (Prototype.encode state,
            map (fn (_,e:entry) => origin (#observation e)) all,
            map (fn (key,e:entry) => (key,map #1 (dlist (#provenance e)))) all)
        end
    fun ordinal values wanted = let
      fun seek _ [] = raise Fail "representative not in provenance set"
        | seek i (x::xs) = if Prototype.same (x,wanted) then i else seek (i+1) xs
    in seek 0 values end
    val _ = if length reps=length base then () else raise Fail "representative count"
    val reptext = sequence "representatives" (ListPair.map
      (fn ((_,origins),wanted) => Int.toString (ordinal origins wanted)) (base,reps))
    val extension_map = case payload of Disk {extensions,...} => extensions
      | Current _ => dempty observation_compare
    val base_index = ref (dempty observation_compare)
    val _ = if Redblackmap.numItems extension_map=0 then () else
      ignore (foldl (fn ((key,_),i) =>
        (base_index := dadd key i (!base_index); i+1)) 0 base)
    fun extension (key,(origins,latest)) = let
      val record = case Redblackmap.peek (!base_index,key) of SOME n => n
        | NONE => raise Fail "extension source missing"
      val values = map #1 (dlist origins)
      val index = ordinal values latest
    in sequence "extension" [Int.toString record,sequence "origins" values,
                              Int.toString index] end
    val extensions = sequence "extensions" (map extension (dlist extension_map))
    fun fsize text = size text + size (Int.toString (size text)) + 1
    val _ = if IntInf.fromInt (fsize wire) + IntInf.fromInt (fsize witness) +
      IntInf.fromInt (fsize old) + IntInf.fromInt (fsize reptext) +
      IntInf.fromInt (fsize extensions) + 128
      <= IntInf.fromInt Prototype.limit
      then () else raise PrototypeFailure (Resource "group wire")
  in sequence "group" [Int.toString id,witness,old,wire,reptext,extensions] end
  fun source_rows (Group {payload,...}) =
    case payload of
      Disk {original,extensions,...} =>
        map (fn (key,olds) => let
          val added = case Redblackmap.peek (extensions,key) of NONE => []
            | SOME (origins,_) => map #1 (dlist origins)
          val all = unique prototype_string_compare (map origin olds @ added)
        in (key,Vector.fromList all) end) (dlist original)
    | Current (State {observations,...}) =>
        map (fn (key,e:entry) =>
          (key,Vector.fromList (map #1 (dlist (#provenance e)))))
          (dlist observations)
  fun source_indexes groups =
    map (fn (g as Group {id,...}) => let
      val rows = Vector.fromList (source_rows g)
      val index = ref (dempty observation_compare)
      val _ = Vector.appi (fn (i,(key,_)) => index := dadd key i (!index)) rows
    in (id,rows,!index) end) groups
  fun find_index indexes id = case List.find (fn (n,_,_) => n=id) indexes of
      SOME item => item | NONE => raise Fail "stamp group missing"
  fun find_origin vector wanted = let
    fun loop i = if i=Vector.length vector then raise Fail "stamp provenance missing"
      else if Prototype.same (Vector.sub(vector,i),wanted) then i else loop (i+1)
  in loop 0 end
  fun encode (Owner {groups,stamps,...}) = let
    fun one (g,(used,acc)) = let val piece = group_text g
      val n = size piece + size (Int.toString (size piece)) + 1
      val _ = if n <= Prototype.limit-used then ()
              else raise PrototypeFailure (Resource "group wire")
    in (used+n,piece::acc) end
    val (_,pieces) = foldl one (32,[]) groups
    val stamp_entries = dlist stamps
    val ids = foldl (fn (((id,_),_),table) => dadd id () table)
      (dempty Int.compare) stamp_entries
    val indexed_groups = List.filter (fn Group {id,...} => dmem id ids) groups
    val indexes = source_indexes indexed_groups
    fun stamp ((id,key),(time,provenance)) = let
      val (_,rows,by_key) = find_index indexes id
      val record = case Redblackmap.peek (by_key,key) of SOME n => n
        | NONE => raise Fail "stamp record missing"
      val (_,origins) = Vector.sub(rows,record)
      val index = find_origin origins provenance
    in sequence "stamp" [Int.toString id,Int.toString record,
                         Int.toString index,IntInf.toString time] end
    fun bounded_stamp (entry,(used,acc)) = let
      val text = stamp entry
      val n = size text + size (Int.toString (size text)) + 1
      val _ = if n <= 16777216-used then ()
              else raise PrototypeFailure (Resource "stamp bytes")
    in (used+n,text::acc) end
    val (_,stamp_rows) = foldl bounded_stamp (32,[]) stamp_entries
    val stamptext = sequence "stamps" (rev stamp_rows)
    val body = sequence "grouped" [sequence "groups" (rev pieces),stamptext]
    val prefix = "HH16G004" ^ frame body
    val _ = if size prefix <= Prototype.limit-8 then ()
            else raise PrototypeFailure (Resource "group wire")
  in prefix ^ Prototype.checksum prefix end
  val save_probe_noop = (fn (_:string) => ())
  val save_probe = ref save_probe_noop
  val handoff_probe_noop = (fn (_:string) => ())
  val handoff_probe = ref handoff_probe_noop
  val owned_probe_noop = (fn (_:string,_:string) => ())
  val owned_probe = ref owned_probe_noop
  val temporary_counter = ref 0
  fun default_temporary_name (target,n) =
    target ^ ".hh16tmp." ^ Portable.unique_tmp_suffix () ^ "." ^ Int.toString n
  val temporary_name = ref default_temporary_name
  fun cleanup_owned tmp =
    ((!owned_probe) ("cleanup",tmp); OS.FileSys.remove tmp)
    handle e as OS.SysErr (_,SOME code) =>
      if code=Posix.Error.noent then () else raise e
  fun failed_with_cleanup error cleanup =
    case cleanup of Exn.Res () => Exn.reraise error
    | Exn.Exn cleanup_error => let
        val detail = General.exnMessage cleanup_error
      in case error of Interrupt =>
           raise PrototypeFailure (InterruptedCleanup detail)
         | _ => raise PrototypeFailure (Io
             ("owned temporary cleanup failed after " ^ General.exnMessage error ^
              ": " ^ detail))
      end
  (* Fixture helper: exclusive creation and all ownership handoffs run masked.
     Bounded whole-file writing delays cancellation until the caller restores
     its interrupt attributes after the temporary path has been transferred. *)
  fun owned_temporary target wire = let
    val bytes = Byte.stringToBytes wire
    fun reserve attempts = if attempts=0 then
        raise PrototypeFailure (Resource "temporary name attempts")
      else let
        val _ = temporary_counter := !temporary_counter+1
        val tmp = (!temporary_name) (target,!temporary_counter)
        val _ = (!owned_probe) ("create",tmp)
        val result = Exn.capture (fn () =>
          Posix.FileSys.createf (tmp,Posix.FileSys.O_WRONLY,
            Posix.FileSys.O.flags [Posix.FileSys.O.excl],
            Posix.FileSys.S.flags [Posix.FileSys.S.irusr,Posix.FileSys.S.iwusr])) ()
      in case result of Exn.Res fd => (tmp,fd)
       | Exn.Exn (e as OS.SysErr (_,SOME code)) =>
           if code=Posix.Error.exist then reserve (attempts-1) else Exn.reraise e
       | Exn.Exn e => Exn.reraise e end
    val (tmp,fd) = reserve 32
    val open_fd = ref (SOME fd)
    fun close () = case !open_fd of NONE => () | SOME f =>
      (open_fd := NONE; Posix.IO.close f)
    fun write offset = if offset=Word8Vector.length bytes then () else let
      val _ = (!owned_probe) ("write",tmp)
      val size = Int.min (65536,Word8Vector.length bytes-offset)
      val n = Posix.IO.writeVec (fd,Word8VectorSlice.slice(bytes,offset,SOME size))
      val _ = if n > 0 then () else raise Fail "zero temporary write"
    in write (offset+n) end
    val result = Exn.capture (fn () =>
      (write 0; Posix.IO.fsync fd; close ();
       if hhPosixFS.read_text tmp=wire then () else raise Fail "readback";
       (!handoff_probe) tmp; tmp)) ()
  in case result of Exn.Res path => path | Exn.Exn error => let
       val closed = Exn.capture close ()
       val removed = Exn.capture cleanup_owned tmp
       val cleanup = case (closed,removed) of (Exn.Res (),Exn.Res ()) => Exn.Res ()
         | (Exn.Exn e,_) => Exn.Exn e | (_,Exn.Exn e) => Exn.Exn e
     in failed_with_cleanup error cleanup end end
  fun save path own = let
    val _ = check_fresh own
    val wire = encode own
  in Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val tmp = owned_temporary path wire
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ =>
          ((!save_probe) tmp; check_fresh own;
           hhPosixFS.atomic_publish {temporary=tmp,target=path}))) ()
      val cleanup = case result of Exn.Res () => Exn.Res ()
        | Exn.Exn _ => Exn.capture cleanup_owned tmp
    in case result of Exn.Res () => size wire
       | Exn.Exn error => failed_with_cleanup error cleanup
    end) end
  fun test_exclusive_collision path owner inject_interrupt =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn original => let
        val target = path ^ ".collision-fixture." ^ Portable.unique_tmp_suffix ()
        val existing = target ^ ".occupied"
        val sentinel = "do-not-overwrite"
        val created = ref ([]:string list)
        val active_fd = ref (NONE:Posix.FileSys.file_desc option)
        val attempts = ref 0
        val old_name = !temporary_name
        fun close () = case !active_fd of NONE => () | SOME fd =>
          (active_fd := NONE; Posix.IO.close fd)
        fun create_owned file contents = let
          val fd = Posix.FileSys.createf (file,Posix.FileSys.O_WRONLY,
            Posix.FileSys.O.flags [Posix.FileSys.O.excl],
            Posix.FileSys.S.flags [Posix.FileSys.S.irusr,Posix.FileSys.S.iwusr])
          val _ = active_fd := SOME fd
          val _ = created := file:: !created
          val bytes = Byte.stringToBytes contents
          fun write offset = if offset=Word8Vector.length bytes then () else let
            val n = Posix.IO.writeVec (fd,Word8VectorSlice.slice(bytes,offset,NONE))
            val _ = if n>0 then () else raise Fail "fixture short write"
          in write (offset+n) end
          val result = Exn.capture (fn () =>
            Thread_Attributes.with_attributes original (fn _ => write 0)) ()
          val closed = Exn.capture close ()
        in case (result,closed) of (Exn.Res (),Exn.Res ()) => ()
         | (Exn.Exn e,_) => Exn.reraise e | (_,Exn.Exn e) => Exn.reraise e end
        fun remove path =
          OS.FileSys.remove path
          handle e as OS.SysErr (_,SOME code) =>
            if code=Posix.Error.noent then () else raise e
        fun cleanup () = let
          val failures = ref ([]:string list)
          fun try f = case Exn.capture f () of Exn.Res () => ()
            | Exn.Exn e => failures := General.exnMessage e :: !failures
          val _ = try close
          val _ = app (fn path => try (fn () => remove path)) (!created)
        in if null (!failures) then ()
           else raise Fail (String.concatWith "; " (rev (!failures))) end
        val result = Exn.capture (fn () => let
          val _ = create_owned target "fixture-target"
          val _ = create_owned existing sentinel
          val _ = temporary_name := (fn args =>
            (attempts := !attempts+1;
             if !attempts=1 then
               (if inject_interrupt then
                  Thread_Attributes.with_attributes original (fn _ =>
                    (Thread.interrupt (Thread.self ()); Thread.testInterrupt ()))
                else (); existing)
             else default_temporary_name args))
          val _ = Thread_Attributes.with_attributes original (fn _ => save target owner)
          val _ = if !attempts=2 andalso hhPosixFS.read_text existing=sentinel
                  then () else raise Fail "collision fixture check"
        in () end) ()
        val _ = temporary_name := old_name
        val cleaned = Exn.capture cleanup ()
        val absent = List.all (fn file => not (OS.FileSys.access (file,[]))) (!created)
        val checked = case cleaned of Exn.Res () =>
            if absent then Exn.Res () else Exn.Exn (Fail "collision fixture orphan")
          | Exn.Exn e => Exn.Exn e
      in case (result,checked) of
          (Exn.Res (),Exn.Res ()) => not inject_interrupt andalso
            PolyML.pointerEq (!temporary_name,default_temporary_name)
        | (Exn.Exn Interrupt,Exn.Res ()) => inject_interrupt andalso
            PolyML.pointerEq (!temporary_name,default_temporary_name)
        | (Exn.Exn e,Exn.Res ()) => Exn.reraise e
        | (Exn.Exn Interrupt,Exn.Exn e) => raise PrototypeFailure
            (InterruptedCleanup ("collision fixture: " ^ General.exnMessage e))
        | (_,Exn.Exn e) => raise PrototypeFailure
            (Io ("collision fixture cleanup failed: " ^ General.exnMessage e))
      end)
  fun test_handoff_interrupt path owner = let
    val captured = ref (NONE:string option)
    val (result,temporary) =
      Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
        (fn original => let
          val old = !handoff_probe
          val _ = handoff_probe := (fn tmp =>
            (captured := SOME tmp; Thread.interrupt (Thread.self ())))
          val result = Exn.capture (fn () =>
            Thread_Attributes.with_attributes original (fn _ => save path owner)) ()
          val _ = handoff_probe := old
        in (result,!captured) end)
    val missing = case temporary of NONE => false | SOME tmp =>
      not (OS.FileSys.access (tmp,[]))
    val interrupted = case result of Exn.Exn Interrupt => true | _ => false
  in interrupted andalso missing andalso
     PolyML.pointerEq (!handoff_probe,handoff_probe_noop) end
  fun test_cleanup_failure path owner = let
    val captured = ref (NONE:string option)
    val (result,temporary) =
      Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
        (fn original => let
          val old = !save_probe
          val _ = save_probe := (fn tmp =>
            (captured := SOME tmp; OS.FileSys.remove tmp;
             OS.FileSys.mkDir tmp; raise Fail "injected cleanup failure"))
          val result = Exn.capture (fn () =>
            Thread_Attributes.with_attributes original (fn _ => save path owner)) ()
          val _ = save_probe := old
        in (result,!captured) end)
    val surfaced = case result of Exn.Exn (PrototypeFailure (Io message)) =>
        String.isPrefix "owned temporary cleanup failed" message | _ => false
    val _ = case temporary of SOME tmp => OS.FileSys.rmDir tmp | NONE => ()
  in surfaced andalso PolyML.pointerEq (!save_probe,save_probe_noop) end
  fun test_owned_fault path owner mode = let
    val captured = ref (NONE:string option)
    val writes = ref 0
    val (result,temporary) =
      Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
        (fn original => let
          val old_probe = !owned_probe
          val old_handoff = !handoff_probe
          val _ = owned_probe := (fn (stage,tmp) =>
            (captured := SOME tmp;
             if stage="write" then writes := !writes+1 else ();
             if (mode="partial" andalso stage="write" andalso !writes=2) orelse
                (mode="create" andalso stage="create") orelse
                ((mode="write" orelse mode="cleanup") andalso stage="write") orelse
                ((mode="cleanup" orelse mode="interrupt-cleanup") andalso stage="cleanup")
             then raise OS.SysErr ("injected " ^ stage,NONE) else ()))
          val _ = if mode="interrupt-cleanup" then
            handoff_probe := (fn tmp =>
              (captured := SOME tmp; Thread.interrupt (Thread.self ())))
            else ()
          val result = Exn.capture (fn () =>
            Thread_Attributes.with_attributes original (fn _ => save path owner)) ()
          val _ = owned_probe := old_probe
          val _ = handoff_probe := old_handoff
        in (result,!captured) end)
    val exists = case temporary of NONE => false | SOME tmp =>
      OS.FileSys.access (tmp,[])
    val expected = case (mode,result) of
        ("create",Exn.Exn (OS.SysErr _)) => not exists
      | ("write",Exn.Exn (OS.SysErr _)) => not exists
      | ("partial",Exn.Exn (OS.SysErr _)) => not exists andalso !writes=2
      | ("cleanup",Exn.Exn (PrototypeFailure (Io _))) => exists
      | ("interrupt-cleanup",Exn.Exn (PrototypeFailure (InterruptedCleanup _))) => exists
      | _ => false
    val _ = case temporary of SOME tmp => if exists then OS.FileSys.remove tmp else ()
      | NONE => ()
  in expected andalso PolyML.pointerEq (!owned_probe,owned_probe_noop) andalso
     PolyML.pointerEq (!handoff_probe,handoff_probe_noop) end
  fun test_save_fault path owner interrupt = let
    val captured = ref (NONE:string option)
    val snapshot = Context.snapshot ()
    val (result,temporary) =
      Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
        (fn original => let
          val old = !save_probe
          val _ = save_probe := (fn tmp =>
            (captured := SOME tmp;
             if interrupt then
               (Thread.interrupt (Thread.self ()); Thread.testInterrupt ())
             else (Context.update (fn c => c); Context.restore snapshot)))
          val result = Exn.capture (fn () =>
            Thread_Attributes.with_attributes original (fn _ => save path owner)) ()
          val _ = save_probe := old
        in (result,!captured) end)
    val missing = case temporary of NONE => false | SOME tmp =>
      not (OS.FileSys.access (tmp,[]))
    val expected = case result of Exn.Exn Interrupt => interrupt
      | Exn.Exn (PrototypeFailure (Unauthorized _)) => not interrupt
      | _ => false
  in expected andalso missing andalso
     PolyML.pointerEq (!save_probe,save_probe_noop) end
  fun frames_limit maximum input = let
    val _ = Prototype.spend_bytes (size input)
    val pos = ref 0
    fun one () = let
      val start = !pos
      fun colon i = if i >= size input orelse i-start > 10 then
          raise Fail "group frame length"
        else if String.sub(input,i)= #":" then i else colon (i+1)
      val stop = colon start
      val digits = String.substring(input,start,stop-start)
      val n = Prototype.nat digits
      val _ = if n <= size input-stop-1 then () else raise Fail "group frame bounds"
      val _ = pos := stop+1+n
    in String.substring(input,stop+1,n) end
    fun loop count acc =
      if !pos=size input then rev acc
      else if count>=maximum then raise PrototypeFailure (Resource "group count")
      else loop (count+1) (one()::acc)
  in loop 0 [] end
  fun fields_limit maximum tag input =
    case frames_limit (maximum+1) input of
      actual::rows => if Prototype.same (actual,tag) then rows
                      else raise Fail "group frame tag"
    | [] => raise Fail "empty group frame"
  fun test_bad_order wire = let
    val prefix = String.substring(wire,0,size wire-8)
    val body = case frames_limit 1 (String.extract(prefix,8,NONE)) of [b] => b
      | _ => raise Fail "test group body"
    val (grouptext,stamptext) = case fields_limit 2 "grouped" body of
      [gs,ss] => (gs,ss) | _ => raise Fail "test grouped body"
    val rows = fields_limit 64 "groups" grouptext
    val swapped = case rows of a::b::rest => b::a::rest
      | _ => raise Fail "test requires two groups"
    val pre = "HH16G004" ^ frame
      (sequence "grouped" [sequence "groups" swapped,stamptext])
  in pre ^ Prototype.checksum pre end
  fun test_bad_representative wire = let
    val prefix = String.substring(wire,0,size wire-8)
    val body = case frames_limit 1 (String.extract(prefix,8,NONE)) of [b] => b
      | _ => raise Fail "test group body"
    val (grouptext,stamptext) = case fields_limit 2 "grouped" body of
      [gs,ss] => (gs,ss) | _ => raise Fail "test grouped body"
    val rows = fields_limit 64 "groups" grouptext
    fun change row = case fields_limit 6 "group" row of
        [id,witness,old,payload,reps,extensions] =>
          sequence "group" [id,witness,old,payload,
            sequence "representatives" ["999999999"],extensions]
      | _ => raise Fail "test group"
    val altered = case rows of a::rest => change a::rest
      | _ => raise Fail "test requires group"
    val pre = "HH16G004" ^ frame
      (sequence "grouped" [sequence "groups" altered,stamptext])
  in pre ^ Prototype.checksum pre end
  fun test_bad_extension wire = let
    val prefix = String.substring(wire,0,size wire-8)
    val body = case frames_limit 1 (String.extract(prefix,8,NONE)) of [b] => b
      | _ => raise Fail "test group body"
    val (grouptext,stamptext) = case fields_limit 2 "grouped" body of
      [gs,ss] => (gs,ss) | _ => raise Fail "test grouped body"
    val rows = fields_limit 64 "groups" grouptext
    fun change row = case fields_limit 6 "group" row of
        [id,witness,old,payload,reps,extensions] => let
          val ext = fields_limit (#observations limits) "extensions" extensions
        in case ext of [] => NONE
         | first::rest => (case fields_limit 3 "extension" first of
             [record,origins,_] => SOME (sequence "group"
               [id,witness,old,payload,reps,sequence "extensions"
                 (sequence "extension" [record,origins,"999999999"]::rest)])
           | _ => raise Fail "test extension") end
      | _ => raise Fail "test group"
    fun alter [] = raise Fail "test requires extension"
      | alter (row::rest) = case change row of SOME fixed => fixed::rest
          | NONE => row::alter rest
    val pre = "HH16G004" ^ frame
      (sequence "grouped" [sequence "groups" (alter rows),stamptext])
  in pre ^ Prototype.checksum pre end
  fun test_bad_stamp wire = let
    val prefix = String.substring(wire,0,size wire-8)
    val body = case frames_limit 1 (String.extract(prefix,8,NONE)) of [b] => b
      | _ => raise Fail "test group body"
    val (grouptext,stamptext) = case fields_limit 2 "grouped" body of
      [gs,ss] => (gs,ss) | _ => raise Fail "test grouped body"
    val rows = fields_limit (#observations limits) "stamps" stamptext
    val altered = case rows of first::rest =>
      (case fields_limit 4 "stamp" first of [id,record,_,time] =>
        sequence "stamp" [id,record,"999999999",time]::rest
       | _ => raise Fail "test stamp")
      | _ => raise Fail "test requires stamp"
    val pre = "HH16G004" ^ frame
      (sequence "grouped" [grouptext,sequence "stamps" altered])
  in pre ^ Prototype.checksum pre end
  val load_probe_noop = (fn () => ())
  val load_probe = ref load_probe_noop
  fun load authorities ctx namespace_fresh path = let
    val _ = check_namespace namespace_fresh
    val Context {environment,...} = ctx
    val serial = Context.mutation_serial ()
    val _ = if PolyML.pointerEq (environment,Context.snapshot ()) then ()
            else raise PrototypeFailure (Unauthorized "stale group context")
    val _ = (!load_probe) ()
    val wire = Prototype.bounded_read path
    val n = size wire
    val _ = if n >= 16 then () else raise Fail "group wire length"
    val prefix = String.substring (wire,0,n-8)
    val _ = if String.substring(wire,n-8,8)=Prototype.checksum prefix then ()
            else raise Fail "group CRC"
    val _ = if String.substring(prefix,0,8)="HH16G004" then ()
            else raise PrototypeFailure (Unsupported "group wire version")
    val body = String.extract(prefix,8,NONE)
    val body = case frames_limit 1 body of [b] => b | _ => raise Fail "group body"
    val (grouptext,stamptext) = case fields_limit 2 "grouped" body of
      [gs,ss] => (gs,ss) | _ => raise Fail "grouped body"
    val rows = fields_limit 64 "groups" grouptext
    val _ = if length rows <= 64 then ()
            else raise PrototypeFailure (Resource "group count")
    val scan_total = Prototype.new_scan n
    val control = ref 0
    fun parse (row,(last,acc)) = case fields_limit 6 "group" row of
        [ids,witness,old,payload,reptext,extensiontext] => let
          val id = Prototype.canonical_int ids
          val _ = if id > last andalso witness<>"" andalso old<>"" then ()
                  else raise Fail "group order or witness"
          val _ = if size witness + size old <= 16777216 - !control then
              control := !control + size witness + size old
            else raise PrototypeFailure (Resource "group control")
          val selected = if allowed authorities (witness,old) then SOME old else NONE
          val data as Prototype.Loaded {rows,...} =
            Prototype.decode selected ctx payload
          val repids = fields_limit (#observations limits) "representatives" reptext
          val _ = if length repids=length rows then () else raise Fail "representative count"
          fun representative ((original,_),text) = let
            val index = Prototype.nat text
            val _ = if index<length original then () else raise Fail "representative reference"
          in origin (List.nth(original,index)) end
          val reps = ListPair.map representative (rows,repids)
          val row_vector = Vector.fromList rows
          val extrows = fields_limit (#observations limits) "extensions" extensiontext
          fun parse_extension (row,(previous,tree)) =
            case fields_limit 3 "extension" row of [recordstr,origins,lateststr] => let
              val record = Prototype.nat recordstr
              val _ = if record<Vector.length row_vector then () else raise Fail "extension record"
              val _ = case previous of NONE => () | SOME prior =>
                if prior<record then () else raise Fail "extension order"
              val original = #1 (Vector.sub(row_vector,record))
              val key = case original of first::_ => key_of first
                | [] => raise Fail "empty extension record"
              val values = fields_limit 4194304 "origins" origins
              val _ = if not (null values) andalso
                Prototype.ordered prototype_string_compare values then ()
                else raise Fail "extension origin order"
              val latest_index = Prototype.nat lateststr
              val _ = if latest_index<length values then () else raise Fail "extension representative"
              val latest = List.nth(values,latest_index)
              val set = foldl (fn (p,t) => dadd p () t)
                (dempty prototype_string_compare) values
            in (SOME record,dadd key (set,latest) tree) end
            | _ => raise Fail "extension shape"
          val (_,extensions) = foldl parse_extension
            (NONE,dempty observation_compare) extrows
          val disk_payload = disk data reps extensions
          val _ = Prototype.charge_scan scan_total
                    (IntInf.toInt (Prototype.scan_used ()))
        in (id,Group {id=id,witness=witness,old=old,payload=disk_payload}::acc) end
      | _ => raise Fail "group shape"
    val (_,groups) = foldl parse (~1,[]) rows
    val _ = if size stamptext <= 16777216 then ()
            else raise PrototypeFailure (Resource "stamp bytes")
    val stamp_rows = fields_limit (#observations limits) "stamps" stamptext
    fun stamp_id row = case fields_limit 4 "stamp" row of [ids,_,_,_] =>
          Prototype.nat ids | _ => raise Fail "stamp shape"
    val ids = foldl (fn (row,table) => dadd (stamp_id row) () table)
      (dempty Int.compare) stamp_rows
    val indexed_groups =
      List.filter (fn Group {id,...} => dmem id ids) (rev groups)
    val indexes = source_indexes indexed_groups
    val times = ref (dempty IntInf.compare)
    fun stamp (row,(previous,tree,max_time)) =
      case fields_limit 4 "stamp" row of [ids,recordstr,originstr,timestr] => let
        val id = Prototype.nat ids
        val record = Prototype.nat recordstr
        val origin_index = Prototype.nat originstr
        val (_,source,_) = find_index indexes id
        val _ = if record<Vector.length source then () else raise Fail "stamp record"
        val (source_key,origins) = Vector.sub(source,record)
        val _ = if origin_index<Vector.length origins then () else raise Fail "stamp origin"
        val p = Vector.sub(origins,origin_index)
        val key = (id,source_key)
        val _ = case previous of NONE => () | SOME prior =>
          if stamp_compare (prior,key)=LESS then () else raise Fail "stamp order"
        val _ = if size timestr <= 20 then () else raise Fail "stamp time"
        val t = case IntInf.fromString timestr of SOME t =>
          if t>0 andalso t<=18446744073709551615 andalso IntInf.toString t=timestr
          then t else raise Fail "stamp time"
          | NONE => raise Fail "stamp time"
        val _ = if dmem t (!times) then raise Fail "duplicate stamp time"
                else times := dadd t () (!times)
      in (SOME key,dadd key (t,p) tree,IntInf.max (t,max_time)) end
      | _ => raise Fail "stamp shape"
    val (_,stamps,max_time) = foldl stamp
      (NONE,dempty stamp_compare,0:IntInf.int) stamp_rows
    val _ = check_namespace namespace_fresh
    val _ = if PolyML.pointerEq (environment,Context.snapshot ()) andalso
               serial=Context.mutation_serial () then ()
            else raise PrototypeFailure (Unauthorized "changed group context")
  in owner ctx authorities namespace_fresh (rev groups) stamps (max_time+1) end
  (* Test-only composition of two already valid singleton grouped snapshots.
     This is not a legacy import or a public merge API. *)
  fun test_join authorities ctx namespace_fresh first second = let
    val Owner {groups=left,stamps=ls,...} = load authorities ctx namespace_fresh first
    val Owner {groups=right,stamps=rs,...} = load authorities ctx namespace_fresh second
    val _ = if Redblackmap.numItems ls=0 andalso Redblackmap.numItems rs=0
            then () else raise Fail "test join requires unstamped inputs"
    val (a,b) = case (left,right) of ([a],[b]) => (a,b)
      | _ => raise Fail "test join requires singleton inputs"
    val Group {witness,old,payload,...} = b
    val second_group = Group {id=1,witness=witness,old=old,payload=payload}
  in owner ctx authorities namespace_fresh [a,second_group] (dempty stamp_compare) 1 end
  fun test_mutation_load authorities ctx namespace_fresh path =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn original => let
        val prior = !load_probe
        val snapshot = Context.snapshot ()
        val _ = load_probe := (fn () =>
          (Context.update (fn current => current); Context.restore snapshot))
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original (fn _ =>
            load authorities ctx namespace_fresh path)) ()
        val _ = load_probe := prior
      in Exn.release result end)
end
