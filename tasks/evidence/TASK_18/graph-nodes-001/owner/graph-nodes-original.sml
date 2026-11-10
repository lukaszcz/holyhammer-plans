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
