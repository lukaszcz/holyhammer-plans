  datatype v2_goal_property = V2Neutral of string | V2Live
  datatype v2_goal_certificate = V2GoalCertificate of
    {scope:unit ref,goal:int,property:v2_goal_property,context:context,
     environment:Context.t,generation:IntInf.int}
  (* The only issuer closes over one privately prepared arena and capture.
     No wire field can supply the fresh scope reference or select a proof. *)
  fun new_v2_certificates current ctx prepared =
    V2Syntax.with_prepared prepared (fn {arena,view,legacy_size,meter,...} => let
      val {atoms,types,terms,goals,...}:V2Syntax.arena = arena
      val Context {compatibility=now,...} = ctx
      val environment = Context.snapshot ()
      val generation = Context.mutation_serial ()
      val namespace = hhAuthority.capture_namespace_fence ()
      val scope = ref ()
      val definition_scope = ref ()
      val fuel = V2Syntax.owner_work meter legacy_size
      val arities = ref (dempty codec_string_compare)
      val count = Vector.length types+Vector.length terms
      (* The typed graph is required semantic data with fixed per-node fields
         and charged input edges, after exact logical/payload preflight. Its
         optional legacy indexes stay empty on verified structured definitions. *)
      val _ = V2Syntax.reserve meter 4096
      val graph = new_recipe_graph NONE arities fuel [] true false count
        (fn _ => ()) (SOME definition_scope)
      fun check_current () =
        (current ();
         if PolyML.pointerEq(environment,Context.snapshot ()) andalso
           generation=Context.mutation_serial () andalso
           PolyML.pointerEq(environment,Context.snapshot ()) andalso
           (case namespace of NONE => true | SOME _ =>
             namespace_generation_matches namespace) then ()
         else raise CodecFailure (Unauthorized "v2 validation capture changed");
         current ())
      fun atom i = Vector.sub(atoms,i)
      fun number i = Int.toString i
      fun values f vector = Vector.foldr (fn (x,xs) => f x::xs) [] vector
      fun define i parts =
        (check_current ();
         ignore (#verified graph (CheckedDefinition(definition_scope,i,parts)));
         check_current ())
      val _ = Vector.appi (fn (i,value) => define i
        (case value of V2Syntax.Var n => ["v",atom n]
         | V2Syntax.Oper (thy,name,args) =>
             "t"::atom thy::atom name::values number args)) types
      val offset = Vector.length types
      fun term_id i = number (offset+i)
      val _ = Vector.appi (fn (i,value) => define (offset+i)
        (case value of
            V2Syntax.Free (n,t) => ["F",atom n,number t]
          | V2Syntax.Bound (n,t) => ["B",number n,number t]
          | V2Syntax.Const (thy,n,t) => ["C",atom thy,atom n,number t]
          | V2Syntax.Apply (f,x) => ["A",term_id f,term_id x]
          | V2Syntax.Abs (t,b) => ["L",number t,term_id b])) terms
      datatype symbol_certificate = SymbolCertificate of unit ref * int
      (* One successful live property per exact global node, not a second
         collection of kernel values or per-root copies of semantic graphs. *)
      val symbols = Array.array
        (if Option.isSome namespace then count else 0,
         NONE : symbol_certificate option)
      fun is_symbol i = i<offset orelse
        (case Vector.sub(terms,i-offset) of V2Syntax.Const _ => true
         | _ => false)
      fun check_certificate expected (SymbolCertificate (saved,i)) =
        if PolyML.pointerEq(saved,scope) andalso i=expected then
          check_current ()
        else raise CodecFailure (Internal "v2 symbol certificate scope")
      fun activate i = if not (is_symbol i) then () else
        if Array.length symbols=0 then
          (check_current (); #activate graph i; check_current ())
        else case Array.sub(symbols,i) of
            SOME proof => check_certificate i proof
          | NONE =>
              (check_current (); #activate graph i; check_current ();
               Array.update(symbols,i,SOME (SymbolCertificate(scope,i))))
      fun issue goal property = V2GoalCertificate
        {scope=scope,goal=goal,property=property,context=ctx,
         environment=environment,generation=generation}
      fun inspect (V2GoalCertificate
          {scope=saved,goal,property,context,environment=prior,
           generation=serial}) =
        (check_current ();
         if PolyML.pointerEq(saved,scope) andalso
           PolyML.pointerEq(context,ctx) andalso
           PolyML.pointerEq(prior,environment) andalso serial=generation
         then (goal,property)
         else raise CodecFailure (Internal "v2 goal certificate scope"))
      fun neutral descriptor goal = let
        val _ = check_current ()
        val _ = V2Syntax.reference (Vector.length goals) goal
        val ids = #nodes view goal
        val _ = (#arities graph) [descriptor] ids
        val {hypotheses,conclusion} = Vector.sub(goals,goal)
        val hs = values term_id hypotheses
        val result = term_id conclusion
        val _ = (#scope graph) (hs,result)
        val _ = (#ordered graph) hs
        val _ = #release_nodes view ids
        val _ = check_current ()
      in issue goal (V2Neutral descriptor) end
      fun live proof = let
        val (goal,_) = inspect proof
        val _ = if live_context ctx then () else
          raise CodecFailure (Unauthorized "v2 stale live context")
        val ids = #nodes view goal
        val _ = (#arities graph) [now] ids
        val _ = List.app activate ids
        val _ = #release_nodes view ids
        val _ = check_current ()
      in issue goal V2Live end
      fun use_neutral descriptor expected proof = let
        val (goal,property) = inspect proof
        val actual = case property of V2Neutral value => value | V2Live => now
      in if goal=expected andalso same (actual,descriptor) then () else
        raise CodecFailure (Internal "v2 neutral certificate property") end
      fun use_live expected proof = let
        val (goal,property) = inspect proof
        val _ = if goal=expected then () else
          raise CodecFailure (Internal "v2 live certificate goal")
      in case property of V2Neutral _ =>
           raise CodecFailure (Internal "v2 live certificate property")
        | V2Live =>
            (case namespace of SOME _ => check_current ()
             | NONE => ignore (live proof)) end
      val _ = check_current ()
    in {neutral=neutral,live=live,use_neutral=use_neutral,use_live=use_live,
        current=check_current,view=view,arena=arena} end)
