structure selftest = struct
open HolKernel boolLib aiLib testutils
structure M = hhMePo

fun expect label truth = (tprint label;
  if truth then OK () else die ("FAILED: " ^ label))
fun same_ptype ((n,ts),(m,us)) = n=m andalso
  ListPair.allEq (fn (t,u) => Type.compare (t,u)=EQUAL) (ts,us)
fun same_pconst ((n,t),(m,u)) = n=m andalso same_ptype (t,u)
fun same_features (xs,ys) = ListPair.allEq same_pconst (xs,ys)
fun same_frequencies (xs,ys) = ListPair.allEq
  (fn ((p,n),(q,m)) => n=m andalso same_pconst (p,q)) (xs,ys)
fun frequencies table = M.frequency_entries table

val p = mk_var ("p",bool)
val q = mk_var ("q",bool)
val x = mk_var ("x",bool)
val y = mk_var ("y",bool)
val f = mk_var ("f",mk_type ("fun",[bool,bool]))
val predicate = mk_var ("predicate",mk_type ("fun",[bool,bool]))
val negation = fst (strip_comb (mk_neg p))
val conjunction = fst (strip_comb (mk_conj (p,q)))
val equality = fst (strip_comb (mk_eq (p,q)))
val universal = fst (strip_comb (mk_forall (x,p)))
val restriction_lambda = mk_abs (y,mk_conj (x,y))
val logical_partial = mk_comb (conjunction,p)
val equality_partial = mk_comb (equality,p)
val nested = mk_abs (x,mk_abs (y,mk_conj (x,y)))
val abstraction = mk_abs (x,mk_comb (f,x))
val rich_terms =
  [p, T, mk_conj (p,q), mk_disj (p,q), mk_imp (p,q), mk_neg p,
   mk_eq (mk_conj (p,q),mk_disj (q,p)),
   mk_forall (x,mk_imp (x,p)), mk_exists (x,mk_conj (x,p)),
   mk_exists1 (x,mk_eq (x,p)), mk_cond (p,q,mk_neg q),
   mk_eq (mk_cond (p,f,abstraction),abstraction),
   mk_eq (abstraction,mk_abs (y,mk_comb (f,y))),
   mk_eq (mk_comb (abstraction,p),q), mk_eq (nested,nested),
   mk_res_forall (x,predicate,mk_imp (x,p)),
   mk_res_exists (x,negation,mk_conj (x,q)),
   mk_res_forall (x,logical_partial,mk_disj (x,q)),
   mk_res_exists (x,equality_partial,mk_eq (x,q)),
   mk_res_forall (x,restriction_lambda,mk_eq (x,p)),
   mk_res_forall (predicate,universal,mk_comb (predicate,p)),
   ``(MAP : ('a -> 'b) -> 'a list -> 'b list) = MAP``,
   ``(MAP : (num -> num) -> num list -> num list) = MAP``,
   ``!s x. x IN s ==> (x IN {y | y IN s})``,
   ``LET (\x:bool. x /\ p) q``]
fun generated seed =
  let
    val a = List.nth (rich_terms, seed mod length rich_terms)
    val b = List.nth (rich_terms, (seed*7+3) mod length rich_terms)
  in case seed mod 7 of
      0 => mk_conj (a,b)
    | 1 => mk_eq (a,b)
    | 2 => mk_cond (p,a,b)
    | 3 => mk_forall (x,mk_imp (a,b))
    | 4 => mk_res_exists (x,logical_partial,mk_conj (a,b))
    | 5 => mk_exists1 (y,mk_disj (a,b))
    | _ => mk_neg (mk_conj (a,a))
  end
val terms = rich_terms @ List.tabulate (80,generated)
val entries = Portable.mapi
  (fn i => fn tm => ("Fixture" ^ Int.toString (i mod 3),tm)) terms
val _ = let
  fun step ((thy,tm),(frequency,verified)) =
    let
      val (actual,frequency') = M.project_fact thy tm frequency
      val expected = M.pconsts_in_term thy tm
    in (frequency',verified andalso same_features (actual,expected)) end
  val (actual,verified) = foldl step (M.empty_frequency_table (),true) entries
  val expected = M.count_fact_consts entries
  in
    expect "paired features retain exact legacy order/types on rich formulas"
      verified;
    expect "paired raw counts retain all occurrences and exact typed keys"
      (same_frequencies (frequencies actual,frequencies expected))
  end

val plain : hhStature.stature =
  {simp=false,local_=false,def=false,induction=false}
val local_ : hhStature.stature =
  {simp=false,local_=true,def=false,induction=false}
val simp : hhStature.stature =
  {simp=true,local_=true,def=true,induction=false}
fun fact name tm stature = {thmid=name,theory="Fixture",concl=tm,
  stature=stature}
fun context facts = M.make_context {current_theory="Fixture",facts=facts}
fun parity context goals counts = List.all (fn goal => List.all (fn n =>
  M.mepo_rank context goal n =
    M.mepo_rank_with_fudge M.default_fudge context goal n) counts) goals
val _ = let
  val symbol = ("Fixture$typed",(0,[bool]))
  fun add ty table = M.add_pconst_to_table
    ("Fixture$typed",(0,[ty])) table
  val empty = M.empty_pconst_table ()
  val generic = add (mk_vartype "'fixture") empty
  val unrelated = add ``:num`` generic
  val forward = add bool unrelated
  val larger = add (mk_type ("list",[bool])) forward
  val tables = [empty,generic,unrelated,forward,larger]
  fun original rel : Word8.word =
    if M.pconst_hyper_mem M.match_ptype rel symbol then 0w1
    else if M.pconst_hyper_mem M.swapped_match rel symbol then 0w2
    else 0w0
  fun walk [] _ states verified = (rev states,verified)
    | walk (table::rest) old states verified =
        let val next = M.next_pconst_status table symbol old
        in walk rest next (next::states)
          (verified andalso next=original table) end
  val (states,verified) = walk tables 0w0 [] true
  in expect "monotone typed states retain reverse and absorbing matches"
    (verified andalso states=[0w0,0w2,0w2,0w1,0w1] andalso
     M.table_name_changed generic unrelated "Fixture$typed" andalso
     not (M.table_name_changed forward (add bool forward) "Fixture$typed"))
  end
val aliases = List.tabulate (24,fn i =>
  fact ("FixtureTheory.alias" ^ Int.toString (i mod 13))
    (mk_conj (p,q)) (case i mod 3 of 0 => plain | 1 => local_ | _ => simp))
val alias_context = context aliases
val _ = expect "profiles share indices but retain all fact/alias payloads"
  (length (#facts alias_context)=24 andalso #score_count alias_context=3 andalso
   List.all (fn f => #indices f = #indices (hd (#facts alias_context)))
     (#facts alias_context))
val _ = expect "alias recipes retain all bonus classes and exact tied ranking"
  (parity alias_context [([],p),([q],p),([],T)] [~1,0,1,5,29])
val _ = let
  val _ = M.test_generation_steps := 0
  val _ = M.test_dirty_updates := []
  val actual = M.mepo_rank alias_context ([],mk_conj (p,q)) 2000
  val original = M.mepo_rank_with_fudge M.default_fudge alias_context
    ([],mk_conj (p,q)) 2000
  in expect "unchanged relevance keeps score epochs and all aliases"
    (actual=original andalso length actual=24 andalso
     !M.test_generation_steps=0 andalso
     !M.test_dirty_updates=[(0,false)])
  end
val _ = let
  val _ = M.test_score_misses := 0
  val _ = M.mepo_rank alias_context ([],p) 5
  in expect "request scores compute each exact alias/bonus recipe once"
    (!M.test_score_misses=3) end
val threshold = context [fact "FixtureTheory.threshold"
  (list_mk_conj (p :: List.tabulate (60,fn i =>
    mk_var ("noise" ^ Int.toString i,bool)))) plain]
val _ = let
  val _ = M.test_score_misses := 0
  val ranked = M.mepo_rank threshold ([],p) 1
  in expect "threshold-only retries reuse the unchanged recipe score"
    (ranked=["FixtureTheory.threshold"] andalso !M.test_score_misses=1) end
val chain = List.tabulate (8,fn i => mk_var ("chain" ^ Int.toString i,bool))
val chain_context = context (List.tabulate (7,fn i =>
  fact ("FixtureTheory.step" ^ Int.toString i)
    (mk_conj (List.nth (chain,i),List.nth (chain,i+1))) plain))
val _ = expect "dirty relevance epochs preserve the original iterative kernel"
  (parity chain_context [([],hd chain),([q],hd chain)] [1,3,7,20])
val _ = let
  val generic = ``(MAP : ('a -> 'b) -> 'a list -> 'b list) = MAP``
  val specific = ``(MAP : (num -> num) -> num list -> num list) = MAP``
  val captured = context
    [fact "FixtureTheory.shadow" (mk_conj (generic,specific)) plain,
     fact "FixtureTheory.generic" generic plain,
     fact "FixtureTheory.specific" specific local_]
  val shadows = List.exists (fn f => List.exists
    (fn (_,js) => not (null js)) (#indices f)) (#facts captured)
  in expect "actual typed shadow dependencies retain exact old ranking"
    (shadows andalso parity captured
      [([],generic),([],specific),([],mk_conj (generic,specific))] [1,3,20])
  end
val typed_context = context (Portable.mapi (fn i => fn tm =>
  fact ("FixtureTheory.rich" ^ Int.toString (i mod 31)) tm
    (case i mod 3 of 0 => plain | 1 => local_ | _ => simp)) terms)
val _ = expect "rich typed/shadow profiles match the independent old scorer"
  (parity typed_context
    (map (fn tm => ([],tm)) rich_terms @ [([q],p),([],p)]) [1,5,17,130])
val _ = expect "empty profiles and nonpositive bounds retain old behavior"
  (parity (context []) [([],T),([p],q)] [~1,0,1,10] andalso
   parity alias_context [([],p)] [~1,0])
val _ = let
  val malformed = M.compile "Fixture" (map M.cache_fact aliases)
    (M.empty_frequency_table ())
  in expect "nonfinite intermediate weights retain the old finite-score guard"
    (parity malformed [([],p),([q],p)] [1,3,25]) end
val _ = let
  val generation = ref (0w255 : Word8.word)
  val score_generation = ref (0w255 : Word8.word)
  val dirty = Word8Array.fromList [0w255,0w1,0w2]
  val scores = Word8Array.fromList [0w255,0w1,0w3]
  val stamp = M.advance_generation generation dirty
  val score_stamp = M.advance_generation score_generation scores
  in expect "byte stamp wrap clears both mark arrays before epoch one"
    (stamp=0w1 andalso score_stamp=0w1 andalso !generation=0w1 andalso
     !score_generation=0w1 andalso
     Word8Array.foldl (fn (x,b) => x=0w0 andalso b) true dirty andalso
     Word8Array.foldl (fn (x,b) => x=0w0 andalso b) true scores)
  end
val _ = let
  val generation = ref (0w1 : Word8.word)
  val score_generation = ref (0w1 : Word8.word)
  val dirty = Word8Array.fromList [0w0,0w1]
  val scores = Word8Array.fromList [0w0,0w1]
  fun step 0 verified = verified
    | step n verified =
        let
          val stamp = M.advance_generation generation dirty
          val score_stamp = M.advance_generation score_generation scores
          val verified = verified andalso stamp<>0w0 andalso
            score_stamp=stamp andalso
            (stamp<>0w1 orelse
             (Word8Array.sub (dirty,1)=0w0 andalso
              Word8Array.sub (scores,1)=0w0))
          val _ = if stamp=0w1 then
              (Word8Array.update (dirty,1,stamp);
               Word8Array.update (scores,1,stamp)) else ()
        in step (n-1) verified end
  in expect "more than two byte epoch cycles never revive stale marks"
    (step 600 true)
  end
val _ = let
  val scheduling = ref (0w1 : Word8.word)
  val scoring = ref (0w255 : Word8.word)
  val dirty = Word8Array.fromList [0w0,0w0]
  val scores = Word8Array.fromList [0w255,0w1]
  val active = M.advance_generation scheduling dirty
  val _ = Word8Array.update (dirty,0,active)
  val _ = M.advance_generation scoring scores
  val score_wrap_safe = Word8Array.sub(dirty,0)=active
  val _ = Word8Array.update (scores,0,0w1)
  val _ = scheduling := 0w255
  val _ = M.advance_generation scheduling dirty
  in expect "independent epoch wraps preserve the other owner's live marks"
    (score_wrap_safe andalso Word8Array.sub(scores,0)=0w1 andalso
     Word8Array.foldl (fn (x,b)=>x=0w0 andalso b) true dirty)
  end
val _ = let
  val symbols = List.tabulate (9,fn i =>
    mk_var ("typed_chain" ^ Int.toString i,bool))
  fun list_type 0 = bool
    | list_type n = mk_type ("list",[list_type (n-1)])
  fun typed_constant i = let
    val constant=prim_mk_const {Thy="list",Name="CONS"}
    val variable=hd (type_vars (type_of constant))
    in inst [variable |-> list_type i] constant end
  fun equation i = let val c=typed_constant i in mk_eq(c,c) end
  val links = List.tabulate (8,fn i =>
    fact ("FixtureTheory.typed_step" ^ Int.toString i)
      (list_mk_conj [List.nth(symbols,i),List.nth(symbols,i+1),equation i])
      plain)
  val aliases = List.tabulate (2,fn i =>
    {thmid="DelayedTheory.alias" ^ Int.toString i,theory="Delayed",
     concl=equation 7,stature=plain})
  val captured = context (links @ aliases)
  val goal = ([],hd symbols)
  val _ = M.test_generation_steps := 0
  val _ = M.test_unchanged_scheduled := 0
  val actual = M.mepo_rank captured goal 2000
  val steps = !M.test_generation_steps
  val unchanged_scheduled = !M.test_unchanged_scheduled
  val original = M.mepo_rank_with_fudge M.default_fudge captured goal 2000
  val _ = print ("MePo delayed typed trace: steps=" ^ Int.toString steps ^
    " parity=" ^ Bool.toString(actual=original) ^
    " actual=" ^ Int.toString(length actual) ^ "\n")
  in expect "name growth retains delayed typed relevance beyond hopeless purge"
    (steps>=7 andalso unchanged_scheduled>0 andalso actual=original andalso
     List.all (fn f=>List.exists (equal (#thmid f)) actual) aliases);
    expect "delayed typed aliases retain ties and request-local repeat order"
      (length actual=10 andalso
       M.mepo_rank captured goal 2000=original andalso
       parity captured [goal,([],List.nth(symbols,1)),goal] [8,9,10,20])
  end
val _ = let
  val symbols = List.tabulate (271,fn i =>
    mk_var ("long_chain" ^ Int.toString i,bool))
  val chain_facts = List.tabulate (270,fn i =>
    {thmid="LongTheory.step" ^ Int.toString i,
     theory="Fixture",
     concl=mk_conj (List.nth (symbols,i),List.nth (symbols,i+1)),
     stature=plain})
  (* Shared theory relevance keeps remote links above the hopeless cutoff,
     but below admission until their adjacent chain symbol becomes relevant.
     The delayed fact needs both an old relevant symbol and the final one.
     Losing old statuses at stamp wrap would leave it below the threshold. *)
  val delayed = {thmid="LongTheory.delayed",theory="Fixture",
    concl=list_mk_conj (List.tabulate (100,fn _ => hd symbols) @
      [List.nth (symbols,270)] @ List.tabulate (20,fn i =>
        mk_var ("delayed_noise" ^ Int.toString i,bool))),stature=plain}
  val context = M.make_context
    {current_theory="Fixture",facts=chain_facts @ [delayed]}
  val goal = ([],hd symbols)
  val _ = M.test_generation_steps := 0
  val _ = M.test_dirty_updates := []
  val actual = M.mepo_rank context goal 2000
  val steps = !M.test_generation_steps
  val updates = !M.test_dirty_updates
  val original = M.mepo_rank_with_fudge M.default_fudge context goal 2000
  val _ = print ("MePo byte wrap trace: steps=" ^ Int.toString steps ^
    " parity=" ^ Bool.toString (actual=original) ^
    " actual=" ^ Int.toString (length actual) ^
    " expected=" ^ Int.toString (length chain_facts+1) ^ "\n")
  in expect "real ranking crosses byte wrap with old relevance intact"
    (steps>255 andalso actual=original andalso
     actual=map #thmid chain_facts @ [#thmid delayed]);
    expect "only actual status changes advance real ranking epochs"
      (length (List.filter #2 updates)=steps andalso
       List.all (fn (n,advanced) => (n>0)=advanced) updates)
  end
val _ = print "MePo paired projection and score recipe fixtures complete\n"
end
