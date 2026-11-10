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
