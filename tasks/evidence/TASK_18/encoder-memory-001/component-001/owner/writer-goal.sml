    datatype local_ref = TypeRef of int | TermRef of int
    (* A canonical local goal-dag already lists its nodes in first-use
       postorder. Processing that list in order preserves the global order,
       including when an entire earlier subtree is shared with another goal. *)
    fun goal wire = case #find goal_sources wire of
        SOME id => id
      | NONE => with_fields "goal-dag" 3 wire (fn parts =>
        case parts of [definitions,hypotheses,conclusion] =>
          with_fields "nodes" 4194304 definitions (fn definitions => let
            val count = length definitions
            val _ = V2Syntax.cells meter count 8
            val refs = Array.array(count,~1)
            val next = ref 0
            fun previous wire = let val n=span_nat wire
              in if n < !next then let val value=Array.sub(refs,n)
                   in if value mod 2=0 then TypeRef(value div 2)
                      else TermRef(value div 2) end
                 else fail "forward local reference" end
            fun typ wire = case previous wire of TypeRef id => id
              | TermRef _ => fail "local type reference"
            fun term wire = case previous wire of TermRef id => id
              | TypeRef _ => fail "local term reference"
            fun define wire = let
              val value = let
                  (* Nodes have varying tags; scan once, with the same bounded
                     frame discipline as tagged containers. *)
                  val n = ref 0
                  val _ = reserve 32
                  fun field (owner,start,len) = let
                    val _ = step ()
                    val _ = if !n <= 4194307 then ()
                      else resource "node fields"
                    val _ = n := !n+1
                    val _ = reserve 128
                  in {owner=owner,start=start,len=len}:frame_span end
                  val fields = scan_frames field wire
                  fun tag t = span_text t
                  val value = case fields of
                      [t,name] => if tag t="v" then let
                        val name=atom_span name
                      in TypeRef (#intern types (#len wire) 128
                        (fn () => V2Syntax.Var name)) end
                      else fail "node shape"
                    | t::thy::name::args => if tag t="t" then let
                        val thy=atom_span thy
                        val name=atom_span name
                        val args=map typ args
                      in TypeRef (#intern types (#len wire)
                        (160+8*length args) (fn () =>
                          V2Syntax.Oper(thy,name,Vector.fromList args))) end
                      else (case fields of
                          [t,name,ty] => if tag t="F" then let
                            val name=atom_span name val ty=typ ty
                          in TermRef (#intern terms (#len wire) 128
                            (fn () => V2Syntax.Free(name,ty))) end
                          else if tag t="B" then let
                            val index=span_nat name val ty=typ ty
                          in TermRef (#intern terms (#len wire) 128
                            (fn () => V2Syntax.Bound(index,ty))) end
                          else if tag t="A" then let
                            val f=term name val x=term ty
                          in TermRef (#intern terms (#len wire) 128
                            (fn () => V2Syntax.Apply(f,x))) end
                          else if tag t="L" then let
                            val t=typ name val body=term ty
                          in TermRef (#intern terms (#len wire) 128
                            (fn () => V2Syntax.Abs(t,body))) end
                          else fail "node shape"
                        | [t,thy,name,ty] => if tag t="C" then let
                            val thy=atom_span thy val name=atom_span name
                            val ty=typ ty
                          in TermRef (#intern terms (#len wire) 128
                            (fn () => V2Syntax.Const(thy,name,ty))) end
                          else fail "node shape"
                        | _ => fail "node shape")
                    | _ => fail "node shape"
                  val _ = V2Syntax.release meter (32+128* !n)
                in value end
              val encoded = case value of TypeRef i => 2*i | TermRef i => 2*i+1
              val _ = Array.update(refs,!next,encoded)
            in next := !next+1 end
            val _ = app define definitions
            fun root wire = let val n=span_nat wire
              in if n<count andalso Array.sub(refs,n) mod 2=1 then
                   Array.sub(refs,n) div 2 else fail "goal term" end
            val id = with_fields "hyp" 4194304 hypotheses (fn fields => let
              val hs = map root fields
              val c = root conclusion
            in #intern goals (#len wire) (160+8*length hs) (fn () =>
              {hypotheses=Vector.fromList hs,conclusion=c}:V2Syntax.goal)
            end)
            val _ = #remember goal_sources (wire,id)
            val _ = V2Syntax.release meter (32+8*count)
          in id end)
        | _ => fail "goal shape")
