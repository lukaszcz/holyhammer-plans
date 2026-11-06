open HolKernel boolLib testutils
structure D = hhLearnDelta
fun check s b = (tprint s; if b then OK () else die s)
fun verified (D.Verified x) = x | verified _ = raise Fail "verification"
val env = Context.snapshot ()
fun ctx name = D.context {environment=env, compatibility=name,
  schema="fixed-schema", facts=[("boolTheory.TRUTH", TRUTH)]}
val c = ctx "fixed-authority"
val foreign = ctx "different-authority"
fun obs context p = verified (D.human context {subject=D.Anonymous,
  theorem=TRUTH, features=["one","two"],
  dependencies=SOME ["boolTheory.TRUTH"], original_count=1,
  definition=false, provenance=p})
val a = obs c "z-last-short" and b = obs c "a-first-with-a-much-longer-origin"
fun add s x = D.add {epoch=D.epoch s,observation=x} s
val s0 = D.empty c
val s1 = #state (add s0 a)
val s2 = #state (add s1 b)
val _ = check "distinct provenance added to one proof"
  (#observations (D.usage s2)=1 andalso
   #payload_bytes (D.usage s2) > #payload_bytes (D.usage s1))
val path = valOf (OS.Process.getEnv "HH16_PATH")
val _ = D.prototype_save path s2
val bytes = hhPosixFS.read_text path
val bad = path ^ ".bad"
fun write_bad contents = let val out = TextIO.openOut bad
  in TextIO.output (out,contents); TextIO.closeOut out end
val _ = write_bad (String.substring (bytes,0,size bytes - 1) ^
  (if String.sub (bytes,size bytes - 1) = #"0" then "1" else "0"))
val _ = check "corrupt CRC has typed malformed error"
  ((D.prototype_load_groups NONE c bad; false)
   handle D.PrototypeFailure (D.Malformed _) => true | _ => false)
val _ = write_bad (D.prototype_test_bad_descriptor bytes)
val _ = check "unsupported descriptor has typed version error"
  ((D.prototype_load_groups NONE c bad; false)
   handle D.PrototypeFailure (D.Unsupported _) => true | _ => false)
val _ = write_bad (D.prototype_test_bad_string_order bytes)
val _ = check "noncanonical string table is rejected"
  ((D.prototype_load_groups NONE c bad; false)
   handle D.PrototypeFailure (D.Malformed _) => true | _ => false)
val _ = write_bad (D.prototype_test_bad_constant "Q" bytes)
val _ = check "active missing constant is typed malformed"
  ((D.prototype_load_groups (SOME "fixed-authority") foreign bad; false)
   handle D.PrototypeFailure (D.Malformed why) =>
     String.isPrefix "constant: " why | _ => false)
val _ = write_bad (D.prototype_test_bad_constant "!" bytes)
val _ = check "active invalid constant instance is typed malformed"
  ((D.prototype_load_groups (SOME "fixed-authority") foreign bad; false)
   handle D.PrototypeFailure (D.Malformed why) =>
     String.isPrefix "constant: " why | _ => false)
val _ = OS.FileSys.remove bad
val _ = check "restore-work exhaustion is typed and transactional"
  ((D.prototype_test_restore_limit "fixed-authority" c path; false)
   handle D.PrototypeFailure (D.Resource _) => true | _ => false)
val _ = check "restore-work hook resets after failure"
  (let val s = D.prototype_load_rebind "fixed-authority" c path
   in D.usage s = D.usage s2 end)
val interrupted =
  ((Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
      (fn _ => D.prototype_test_interrupt "fixed-authority" c path); false)
   handle Interrupt => true)
val _ = check "real interrupt propagates during restore fold" interrupted
val _ = check "restore and byte-budget hooks are clean after interrupt"
  (D.prototype_test_hooks_clean ())
val _ = check "load succeeds after interrupted restore"
  (D.usage (D.prototype_load_rebind "fixed-authority" c path) = D.usage s2)
val no_authority = D.prototype_load_groups NONE c path
val _ = check "coincident same-context descriptor has no authority"
  (D.prototype_inactive_count no_authority=1 andalso
   #observations (D.usage (D.prototype_projection no_authority))=0 andalso
   #payload_bytes (D.prototype_retained_usage no_authority)=
     #payload_bytes (D.usage s2))
val inert_file = path ^ ".inert"
val _ = D.prototype_resave inert_file no_authority
val restored = D.prototype_load_rebind "fixed-authority" c inert_file
val _ = check "explicit authority restores inert evidence and accounting"
  (D.usage restored = D.usage s2 andalso
   D.premise_counts restored = D.premise_counts s2 andalso
   D.document_counts restored = D.document_counts s2)
val _ = OS.FileSys.remove inert_file
val moved = D.prototype_load_rebind "fixed-authority" foreign path
val _ = check "authorized exact rebind activates compatible evidence"
  (#active (D.usage moved)=1 andalso #observations (D.usage moved)=1)
val missing = D.context {environment=env, compatibility="missing-authority",
  schema="fixed-schema", facts=[]}
val no_binding = D.prototype_load_groups (SOME "fixed-authority") missing path
val _ = check "missing rebind target remains inert"
  (D.prototype_inactive_count no_binding=1 andalso
   #observations (D.prototype_retained_usage no_binding)=1)
val not_moved = D.prototype_load_groups (SOME "wrong-authority") foreign path
val _ = check "unmatched authority leaves evidence inert"
  (D.prototype_inactive_count not_moved=1 andalso
   #observations (D.usage (D.prototype_projection not_moved))=0)
val tr = add restored b
val _ = check "second provenance remains deduplicated after reload"
  (#outcome tr = D.Duplicate andalso D.usage (#state tr) = D.usage restored)
val foreign_obs = obs foreign "foreign-origin"
val foreign_add = add s2 foreign_obs
val _ = check "foreign observation stored inactive"
  (case #outcome foreign_add of D.Incompatible _ => true | _ => false)
val mixed = #state foreign_add
val mixed_path = path ^ ".mixed"
val _ = D.prototype_save mixed_path mixed
val groups = D.prototype_load_groups (SOME "fixed-authority") foreign mixed_path
val _ = check "mixed groups isolate authorized and inert evidence"
  (D.prototype_inactive_count groups=1 andalso
   #observations (D.usage (D.prototype_projection groups))=1 andalso
   #observations (D.prototype_retained_usage groups)=2 andalso
   #payload_bytes (D.prototype_retained_usage groups)=
     #payload_bytes (D.usage mixed))
val mixed_copy = mixed_path ^ ".copy"
val _ = D.prototype_resave mixed_copy groups
val flipped = D.prototype_load_groups (SOME "different-authority") foreign
  mixed_copy
val _ = check "mixed retained snapshot rebinds only newly authorized group"
  (D.prototype_inactive_count flipped=1 andalso
   #observations (D.usage (D.prototype_projection flipped))=1 andalso
   #observations (D.prototype_retained_usage flipped)=2 andalso
   #payload_bytes (D.prototype_retained_usage flipped)=
     #payload_bytes (D.usage mixed))
val dup_foreign = add (D.prototype_projection flipped) foreign_obs
val _ = check "mixed resave retains foreign provenance"
  (#outcome dup_foreign = D.Duplicate andalso
   D.usage (#state dup_foreign) = D.usage (D.prototype_projection flipped))
val _ = OS.FileSys.remove mixed_path
val _ = OS.FileSys.remove mixed_copy
val large = obs c (CharVector.tabulate
  (#payload_bytes D.limits - 4096, fn _ => #"q"))
val filled = add restored large
val _ = check "large provenance fits under quota" (#outcome filled = D.Duplicate)
val full = #state filled
val near_path = path ^ ".near"
val _ = check "fixture reaches near semantic byte limit"
  (#payload_bytes (D.usage full) > #payload_bytes D.limits - 8192 andalso
   #payload_bytes (D.usage full) <= #payload_bytes D.limits)
val _ = D.prototype_save near_path full
val near_restored = D.prototype_load_rebind "fixed-authority" c near_path
val _ = check "near-limit snapshot round trip preserves exact accounting"
  (D.usage near_restored = D.usage full andalso
   D.observation_entries near_restored = D.observation_entries full andalso
   #outcome (add near_restored large) = D.Duplicate)
val _ = OS.FileSys.remove near_path
fun shared n = verified (D.human c {subject=D.Anonymous, theorem=TRUTH,
  features=["shared-" ^ Int.toString n],
  dependencies=SOME ["boolTheory.TRUTH"], original_count=1,
  definition=false, provenance="shared-proof"})
val shared_state = foldl (fn (n,state) =>
  let val transition = add state (shared n)
  in case #outcome transition of D.Accepted => #state transition
     | _ => raise Fail "shared fixture admission" end)
  (D.empty c) (List.tabulate (1024,fn n => n))
val shared_path = path ^ ".shared"
val _ = D.prototype_save shared_path shared_state
val shared_again = D.prototype_load_rebind "fixed-authority" c shared_path
val _ = check "repeated saved premise restores all distinct documents"
  (#observations (D.usage shared_again)=1024 andalso
   D.usage shared_again = D.usage shared_state andalso
   D.observation_entries shared_again = D.observation_entries shared_state andalso
   D.document_counts shared_again = D.document_counts shared_state)
val _ = OS.FileSys.remove shared_path
val rejected = add full (obs c (CharVector.tabulate (8192, fn _ => #"r")))
val _ = check "provenance over limit leaves restored state intact"
  ((case #outcome rejected of D.Rejected (D.Limit _) => true | _ => false)
   andalso D.usage (#state rejected) = D.usage full)
val _ = check "oversized descriptor has typed resource error"
  ((D.prototype_check_control
      (CharVector.tabulate (16777217,fn _ => #"x"),"fixture"); false)
   handle D.PrototypeFailure (D.Resource _) => true | _ => false)
val _ = check "proposed binder collision avoids capture"
  ((D.prototype_check_binder_collision (); true) handle _ => false)
fun frame s = Int.toString (size s) ^ ":" ^ s
fun seq tag fields = frame tag ^ String.concat (map frame fields)
val boolty = seq "t" ["min","bool"]
val truth = seq "C" ["bool","T","0"]
fun goal nodes hyps result = seq "goal-dag"
  [seq "nodes" nodes, seq "hyp" hyps, result]
val valid = goal [boolty,truth] [] "1"
val _ = check "inactive neutral canonical goal accepted"
  ((D.prototype_check_inactive_goal valid; true) handle _ => false)
val unreachable = goal [boolty,truth,seq "v" ["'a"]] [] "1"
val _ = check "inactive unreachable recipe rejected"
  ((D.prototype_check_inactive_goal unreachable; false)
   handle D.PrototypeFailure (D.Malformed _) => true | _ => false)
val (cache_answers,cache_stats) = D.prototype_test_goal_cache 8 1000000
  [("fixture",false),("other",false),("fixture",true),("fixture",false)]
  [valid,valid,valid,valid]
val _ = check "goal cache separates descriptors and active authority"
  (cache_answers=[true,true,true,true] andalso cache_stats=(1,3,0))
val (bad_answers,bad_stats) = D.prototype_test_goal_cache 8 1000000
  [("fixture",false),("fixture",false)] [unreachable,unreachable]
val _ = check "invalid goal is never cached on first use"
  (bad_answers=[false,false] andalso bad_stats=(0,2,0))
val (full_answers,full_stats) = D.prototype_test_goal_cache 0 0
  [("fixture",false),("fixture",false)] [valid,valid]
val _ = check "saturated goal cache falls back to validation"
  (full_answers=[true,true] andalso full_stats=(0,2,2))
val (bytes_answers,bytes_stats) = D.prototype_test_goal_cache 8 1
  [("fixture",false),("fixture",false)] [valid,valid]
val _ = check "goal cache byte bound falls back to validation"
  (bytes_answers=[true,true] andalso bytes_stats=(0,2,2))
val _ = check "numeric collision index rejects a distinct original key"
  (D.prototype_test_collision ())
val (_,fresh_stats) = D.prototype_test_goal_cache 8 1000000
  [("fixture",false)] [valid]
val _ = check "goal cache is fresh for each context"
  (fresh_stats=(0,1,0))
val _ = check "comparison scan policy accepts exact prior allowance"
  ((D.prototype_test_scan_policy 10 2147483647; true) handle _ => false)
val _ = check "comparison scan policy rejects one unit over"
  ((D.prototype_test_scan_policy 10 2147483648; false)
   handle D.PrototypeFailure (D.Resource "comparison scan") => true | _ => false)
val _ = check "comparison scan policy scales with wire beyond floor"
  (D.prototype_test_scan_limit 40000000 = IntInf.fromInt 2240000000)
val _ = check "comparison scan policy handles zero and negative"
  ((D.prototype_test_scan_policy 0 0; true) handle _ => false)
val _ = check "zero wire length retains the prior scan allowance"
  (D.prototype_test_scan_limit 0 = IntInf.fromInt 2147483647)
val _ = check "comparison scan policy rejects negative wire size"
  ((D.prototype_test_scan_policy ~1 0; false)
   handle D.PrototypeFailure (D.Resource "scan input size") => true | _ => false)
val _ = check "comparison scan maximum uses checked wide arithmetic"
  (D.prototype_test_scan_limit 285212672 =
    IntInf.fromInt 56 * IntInf.fromInt 285212672)
val _ = check "comparison scan policy rejects negative charge"
  ((D.prototype_test_scan_policy 10 ~1; false)
   handle D.PrototypeFailure (D.Resource "comparison scan") => true | _ => false)
val _ = check "comparison scan policy rejects above-wire input"
  ((D.prototype_test_scan_policy 285212673 0; false)
   handle D.PrototypeFailure (D.Resource "scan input size") => true | _ => false)
val _ = check "comparison scan policy handles maximum wire with wide arithmetic"
  ((D.prototype_test_scan_policy 285212672 0; true) handle _ => false)
val _ = check "zero-byte work policy permits zero charges"
  ((D.prototype_test_work_policy 0 0 0; true) handle _ => false)
val _ = check "zero-byte work policy rejects nonzero charges"
  ((D.prototype_test_work_policy 0 1 0; false)
   handle D.PrototypeFailure (D.Resource "index work") => true | _ => false)
val _ = check "zero-byte work policy rejects nonzero expansion"
  ((D.prototype_test_work_policy 0 0 1; false)
   handle D.PrototypeFailure (D.Resource "expansion work") => true | _ => false)
val _ = check "work policy rejects negative input size"
  ((D.prototype_test_work_policy ~1 0 0; false)
   handle D.PrototypeFailure (D.Resource "work input size") => true | _ => false)
val _ = check "work policy rejects negative index charge"
  ((D.prototype_test_work_policy 10 ~1 0; false)
   handle D.PrototypeFailure (D.Resource "index work") => true | _ => false)
val _ = check "work policy rejects negative expansion charge"
  ((D.prototype_test_work_policy 10 0 ~1; false)
   handle D.PrototypeFailure (D.Resource "expansion work") => true | _ => false)
val _ = check "reference policy accepts exactly the wire-word limit"
  (D.prototype_test_reference_policy 10 2=2)
val _ = check "reference policy rejects one over the wire-word limit"
  ((D.prototype_test_reference_policy 10 3; false)
   handle D.PrototypeFailure (D.Resource "reference work") => true | _ => false)
val _ = check "reference policy handles zero and negative dimensions"
  (D.prototype_test_reference_policy 0 0=0 andalso
   ((D.prototype_test_reference_policy 0 1; false)
    handle D.PrototypeFailure (D.Resource "reference work") => true | _ => false)
   andalso ((D.prototype_test_reference_policy ~1 0; false)
    handle D.PrototypeFailure (D.Resource "work input size") => true | _ => false)
   andalso ((D.prototype_test_reference_policy 10 ~1; false)
    handle D.PrototypeFailure (D.Resource "reference work") => true | _ => false))
val _ = check "scaled index and expansion policy accepts exact limits"
  ((D.prototype_test_work_policy 10 80 40; true) handle _ => false)
val _ = check "scaled index policy rejects one unit above limit"
  ((D.prototype_test_work_policy 10 81 0; false)
   handle D.PrototypeFailure (D.Resource "index work") => true | _ => false)
val _ = check "scaled expansion policy rejects one unit above limit"
  ((D.prototype_test_work_policy 10 0 41; false)
   handle D.PrototypeFailure (D.Resource "expansion work") => true | _ => false)
val _ = check "wide work policy handles maximum wire dimensions"
  ((D.prototype_test_work_policy 285212672 0 0; true) handle _ => false)
val _ = check "work policy rejects input above wire cap"
  ((D.prototype_test_work_policy 285212673 0 0; false)
   handle D.PrototypeFailure (D.Resource "work input size") => true | _ => false)
val numeric_keys = List.tabulate (20,fn n => [7,8,9,n])
val (numeric_ids,(_,_,numeric_promotions)) =
  D.prototype_test_numeric_keys true 30 1000 (numeric_keys @ [[7,8,9,0],[7,8,9,19]])
val _ = check "forced numeric collisions preserve IDs through promotion"
  (numeric_ids = List.tabulate (20,fn n => (n,true)) @ [(0,false),(19,false)]
   andalso numeric_promotions=1)
val _ = check "numeric-key entry saturation fails closed"
  ((D.prototype_test_numeric_keys true 1 100 [[1],[2]]; false)
   handle D.PrototypeFailure (D.Resource "goal keys") => true | _ => false)
val _ = check "numeric-key element saturation fails closed"
  ((D.prototype_test_numeric_keys true 10 1 [[1],[2]]; false)
   handle D.PrototypeFailure (D.Resource "goal keys") => true | _ => false)
val prefix_numbers = List.tabulate (1024,fn _ => 7)
val (numeric_prefix,_) = D.prototype_test_numeric_keys true 10 5000
  [prefix_numbers @ [1],prefix_numbers @ [2],prefix_numbers @ [1]]
val numeric_work = D.prototype_test_numeric_work true
  [prefix_numbers @ [1],prefix_numbers @ [2]]
val _ = check "numeric hash and exact collision work are charged"
  (numeric_work > 2 * 1025)
val _ = print ("NUMERIC_WORK units=" ^ Int.toString numeric_work ^ "\n")
val _ = check "forced numeric collisions preserve long-prefix keys"
  (numeric_prefix=[(0,true),(1,true),(0,false)])
val _ = check "interrupted numeric promotion preserves prior keys"
  (D.prototype_test_numeric_promotion_interrupt () andalso D.prototype_test_hooks_clean ())
val _ = check "interrupted numeric hash publishes no key"
  (D.prototype_test_numeric_key_interrupt () andalso D.prototype_test_hooks_clean ())
val collision_atoms = List.tabulate (20,fn n => "collision-" ^ Int.toString n)
val collision_input = collision_atoms @ [List.nth (collision_atoms,0),
  List.nth (collision_atoms,19),"",String.implode [Char.chr 0,Char.chr 255]]
val (collision_ids,(_,_,promotions)) =
  D.prototype_test_atom_index true 100 10000 collision_input
val _ = check "forced collision promotion preserves distinct exact IDs"
  (collision_ids = List.tabulate (20,fn n => n) @ [0,19,20,21] andalso
   promotions=1)
val (normal_ids,_) = D.prototype_test_atom_index false 100 10000 collision_input
val _ = check "normal atom hashes preserve exact arbitrary byte identities"
  (normal_ids = collision_ids)
val _ = check "atom count bound fails closed"
  ((D.prototype_test_atom_index true 1 100 ["a","b"]; false)
   handle D.PrototypeFailure (D.Resource "goal atoms") => true | _ => false)
val _ = check "atom byte bound fails closed"
  ((D.prototype_test_atom_index true 100 1 ["a","b"]; false)
   handle D.PrototypeFailure (D.Resource "goal atoms") => true | _ => false)
val _ = check "interrupted atom hash does not publish an ID"
  (D.prototype_test_atom_interrupt () andalso D.prototype_test_hooks_clean ())
val _ = check "interrupted collision promotion preserves prior exact IDs"
  (D.prototype_test_atom_promotion_interrupt () andalso D.prototype_test_hooks_clean ())
val atom_prefix = CharVector.tabulate (65536,fn _ => #"p")
val atom_a = atom_prefix ^ "A" and atom_b = atom_prefix ^ "B"
val (prefix_ids,_) = D.prototype_test_atom_index true 100 300000
  [atom_a,atom_b,atom_a]
val _ = check "forced hash collisions preserve long-prefix atom identities"
  (prefix_ids=[0,1,0])
val _ = check "atom hashing charges every scanned byte"
  (D.prototype_test_atom_hash_bytes atom_a = size atom_a)
val identity_goal = goal [boolty,seq "B" ["0","0"],
  seq "L" ["0","1"],truth,seq "A" ["2","3"]] [] "4"
val (identity_answers,_) = D.prototype_test_goal_cache 8 1000000
  [("fixture",true)] [identity_goal]
val canonical_units = D.prototype_test_canonical_scan ()
val _ = check "native canonical equality charges actual scan work"
  (canonical_units > 0)
val _ = print ("CANONICAL_SCAN bytes=" ^ IntInf.toString canonical_units ^ "\n")
val _ = check "active abstraction goal validates"
  (identity_answers=[true])
val _ = check "structural and legacy validators agree on abstraction"
  (D.prototype_test_goal_equivalence true identity_goal)
val _ = check "interrupted goal validation does not publish cache entry"
  (D.prototype_test_goal_interrupt valid andalso D.prototype_test_hooks_clean ())
val _ = check "alpha-renamed bound variables keep exact canonical identity"
  (D.prototype_test_alpha_goals ())
fun repeated_apps n = let
  val base = [boolty,seq "t" ["min","fun","0","0"],
              seq "C" ["bool","~","1"],truth]
  fun extend 0 nodes last = goal nodes [] (Int.toString last)
    | extend k nodes last = let val next = length nodes in
        extend (k-1) (nodes @ [seq "A" ["2",Int.toString last]]) next end
in extend n base 3 end
val _ = check "structural and legacy validators agree on repeated-node corpus"
  (List.all (fn n => let val w = repeated_apps n
       val (accepted,_) = D.prototype_test_goal_cache 1 1000000
         [("fixture",true)] [w]
     in accepted=[true] andalso D.prototype_test_goal_equivalence true w andalso
        D.prototype_test_goal_equivalence false w end)
    (List.tabulate (24,fn n => n+1)))
val duplicate_recipe = goal [boolty,boolty,truth] [] "2"
val noncanonical_frame = goal ["01:t3:min4:bool",truth] [] "1"
val shared_term = goal [boolty,truth,seq "t" ["min","fun","0","0"],
  seq "C" ["bool","~","2"],seq "A" ["3","1"],
  seq "A" ["3","4"]] [] "5"
val _ = check "numeric recipes match legacy validation on shared nodes"
  (List.all (fn w => D.prototype_test_goal_equivalence true w)
    [valid,shared_term,duplicate_recipe,noncanonical_frame])
val _ = check "numeric recipes match legacy validation on inactive inputs"
  (List.all (fn w => D.prototype_test_goal_equivalence false w)
    [valid,shared_term,duplicate_recipe,noncanonical_frame,unreachable])
val _ = check "numeric recipe dedup rejects duplicate framed node"
  ((D.prototype_check_inactive_goal duplicate_recipe; false)
   handle D.PrototypeFailure (D.Malformed _) => true | _ => false)
val _ = check "numeric recipes reject noncanonical frame"
  ((D.prototype_check_inactive_goal noncanonical_frame; false)
   handle D.PrototypeFailure (D.Malformed _) => true | _ => false)
val out_of_order = goal [boolty,seq "F" ["z","0"],
  seq "F" ["a","0"],truth] ["1","2"] "3"
val _ = check "inactive hypothesis disorder rejected"
  ((D.prototype_check_inactive_goal out_of_order; false)
   handle D.PrototypeFailure (D.Malformed _) => true | _ => false)
val _ = check "recognized framed provenance accepted"
  ((D.prototype_check_origin (seq "human" ["origin"]); true)
   handle _ => false)
val _ = check "malformed provenance has typed error"
  ((D.prototype_check_origin (seq "human" ["x","y"]); false)
   handle D.PrototypeFailure (D.Malformed _) => true | _ => false)
val _ = check "canonical signed integer accepted"
  (D.prototype_check_integer "~7" = ~7)
val _ = check "noncanonical signed integer has typed error"
  ((D.prototype_check_integer "07"; false)
   handle D.PrototypeFailure (D.Malformed _) => true | _ => false)
val _ = check "metered comparison budget rejects exhausted work"
  ((D.prototype_test_compare_limit (); false)
   handle D.PrototypeFailure (D.Resource _) => true | _ => false)
val _ = check "comparison hooks are clean after budget failure"
  (D.prototype_test_hooks_clean ())

(* One real kernel theorem has a large free-variable statement. Its saved
   identity is interned once but referenced by many small documents. The
   dependency metadata here is trusted synthetic stress input. *)
val huge_name = "x" ^ CharVector.tabulate (1048576,fn _ => #"q")
val huge_thm = ASSUME (Term.mk_var (huge_name,Type.bool))
val large_ctx = D.context {environment=env,compatibility="large-shared",
  schema="fixed-schema",facts=[("fixture.shared",huge_thm)]}
fun large_doc n = verified (D.human large_ctx {subject=D.Anonymous,
  theorem=TRUTH,features=["large-" ^ Int.toString n],
  dependencies=SOME ["fixture.shared"],original_count=1,
  definition=false,provenance="synthetic-stress"})
val large_state = foldl (fn (n,state) =>
  let val tr = add state (large_doc n)
  in case #outcome tr of D.Accepted => #state tr
     | _ => raise Fail "large shared admission" end)
  (D.empty large_ctx) (List.tabulate (1024,fn n => n))
val large_path = path ^ ".large-shared"
val large_bytes = D.prototype_save large_path large_state
val _ = check "large shared identity fits semantic and wire limits"
  (#observations (D.usage large_state)=1024 andalso
   #payload_bytes (D.usage large_state) < 8388608 andalso large_bytes < 8388608)
val _ = check "save reports serialization phase on expansion failure"
  ((D.prototype_test_save_limit large_path large_state; false)
   handle D.PrototypeFailure (D.Resource "encode serialize: expanded bytes") => true
        | _ => false)
val _ = check "save hook clean after bounded intern failure"
  (D.prototype_test_hooks_clean ())
val large_again = D.prototype_load_rebind "large-shared" large_ctx large_path
val (shared_hits,_,_) = D.prototype_test_goal_stats ()
val _ = check "distinct feature documents reuse exact validated goals"
  (shared_hits > 0)
val _ = check "large shared identity restores all distinct documents"
  (D.usage large_again = D.usage large_state andalso
   D.observation_entries large_again = D.observation_entries large_state andalso
   D.document_counts large_again = D.document_counts large_state)
val _ = OS.FileSys.remove large_path

(* Two names with a long common prefix force distinct long-string comparisons;
   repeated calls must use the bounded pair cache or remain byte-metered. *)
val common = CharVector.tabulate (262144,fn _ => #"n")
val first_name = common ^ "A" and second_name = common ^ "B"
val common_ctx = D.context {environment=env,compatibility="common-prefix",
  schema="fixed-schema",facts=[(first_name,TRUTH),(second_name,TRUTH)]}
fun common_doc n = verified (D.human common_ctx {subject=D.Anonymous,
  theorem=TRUTH,features=["common-" ^ Int.toString n],
  dependencies=SOME [if n mod 2 = 0 then first_name else second_name],
  original_count=1,definition=false,provenance="synthetic-stress"})
val common_state = foldl (fn (n,state) =>
  let val tr = add state (common_doc n)
  in case #outcome tr of D.Accepted => #state tr
     | _ => raise Fail "common prefix admission" end)
  (D.empty common_ctx) (List.tabulate (1024,fn n => n))
val common_path = path ^ ".common-prefix"
val _ = D.prototype_save common_path common_state
val common_again = D.prototype_load_rebind "common-prefix" common_ctx common_path
val (cache_hits,_) = D.prototype_test_compare_stats ()
val _ = check "long common-prefix identities restore with metered cache hits"
  (cache_hits > 0 andalso D.usage common_again = D.usage common_state andalso
   D.observation_entries common_again = D.observation_entries common_state andalso
   D.document_counts common_again = D.document_counts common_state)
val _ = OS.FileSys.remove common_path

(* Distinct, long common-prefix type names must reach the actual equality
   comparison in application validation and consume the byte budget. *)
val type_prefix = CharVector.tabulate (262144,fn _ => #"t")
val (early_order,early_bytes) = D.prototype_test_scanned_compare
  ("a" ^ type_prefix,"b" ^ type_prefix)
val _ = check "early long-string mismatch charges exactly one scanned byte"
  (early_order=LESS andalso early_bytes=1)
val _ = print ("EARLY_MISMATCH bytes=" ^ Int.toString early_bytes ^ "\n")
val type_a = "'" ^ type_prefix ^ "A"
val type_b = "'" ^ type_prefix ^ "B"
val ty_var_goal = goal [seq "v" [type_a],boolty,
  seq "t" ["min","fun","0","1"],seq "F" ["f","2"],
  seq "v" [type_b],seq "F" ["x","4"],seq "A" ["3","5"]] [] "6"
val bad_type_var = ((D.prototype_check_inactive_goal ty_var_goal; false)
  handle D.PrototypeFailure (D.Malformed _) => true | _ => false)
val (var_comparisons,var_bytes) = D.prototype_test_type_name_stats ()
val var_hits = D.prototype_test_type_name_cache_hits ()
val _ = check "distinct long type-variable names are metered"
  (bad_type_var andalso var_comparisons > 0 andalso
   (var_bytes >= size type_a orelse var_hits > 0))
val _ = print ("TYPE_VAR comparisons=" ^ Int.toString var_comparisons ^
  " bytes=" ^ Int.toString var_bytes ^ " cache_hits=" ^
  Int.toString var_hits ^ "\n")
val thy_a = type_prefix ^ "A" and thy_b = type_prefix ^ "B"
val ty_name_goal = goal [seq "t" [thy_a,"op"],boolty,
  seq "t" ["min","fun","0","1"],seq "F" ["f","2"],
  seq "t" [thy_b,"op"],seq "F" ["x","4"],seq "A" ["3","5"]] [] "6"
val bad_type_name = ((D.prototype_check_inactive_goal ty_name_goal; false)
  handle D.PrototypeFailure (D.Malformed _) => true | _ => false)
val (named_comparisons,named_bytes) = D.prototype_test_type_name_stats ()
val named_hits = D.prototype_test_type_name_cache_hits ()
val _ = check "distinct long qualified type names are metered"
  (bad_type_name andalso named_comparisons > 0 andalso
   (named_bytes >= size thy_a orelse named_hits > 0))
val _ = print ("TYPE_QUALIFIED comparisons=" ^ Int.toString named_comparisons ^
  " bytes=" ^ Int.toString named_bytes ^ " cache_hits=" ^
  Int.toString named_hits ^ "\n")

(* An envelope one byte over the actual 272 MiB wire cap must fail in its
   own phase before concatenating the output. *)
val near_envelope = CharVector.tabulate (285212672-7,fn _ => #"e")
val _ = check "over-limit envelope reports its encoding phase"
  ((D.prototype_test_envelope near_envelope; false)
   handle D.PrototypeFailure (D.Resource "encode envelope: wire") => true
        | _ => false)
val _ = check "envelope failure leaves hooks clean"
  (D.prototype_test_hooks_clean ())

val _ = OS.FileSys.remove path
