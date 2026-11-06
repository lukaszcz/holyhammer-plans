val _ = load "PublicConsumer";
val _ = load "ExpectedImports";
val _ = load "PublicMain";
open HolKernel boolLib testutils
structure D = hhLearnDelta
fun check name ok = (tprint name; if ok then OK () else die name)
fun frame s = Int.toString (size s) ^ ":" ^ s
fun write path text = let val f=TextIO.openOut path
  in TextIO.output(f,text); TextIO.closeOut f end
val boot = case TheoryReader.bootstrap_seal ExpectedImports.names of
    SOME b => b | NONE => raise Fail "bootstrap seal unavailable"
val root = AllBindingAuthority.establish boot
val _ = GlobalObserver.start boot
val _ = GlobalObserver.run "new_theory \"AllBindingFixture\";"
val (_,rows) = mlThmData.create_thmdata ()
fun fetch name = #2 (valOf (mlThmData.thm_of_name name))
val facts = map (fn (name,_) => (name,fetch name)) rows
val ctx = D.context {environment=Context.snapshot (),compatibility="test-source",
  schema="mlFeature.sfea_of_goal/true",facts=facts}
val goal = dest_thm boolTheory.TRUTH
val obs = case D.human ctx {subject=D.Anonymous,theorem=boolTheory.TRUTH,
  features=["small"],dependencies=SOME ["boolTheory.TRUTH"],original_count=1,
  definition=false,provenance="small public fixture"} of
    D.Verified x => x | _ => raise Fail "small observation"
val empty = D.empty ctx
val state = #state (D.add {epoch=D.epoch empty,observation=obs} empty)
val _ = check "small source state is active" (#active (D.usage state)=1)
val snapshot="/tmp/public-consumer-small.snapshot"
val receipt="/tmp/public-consumer-small.receipt"
val oracle="/tmp/public-consumer-small.oracle"
val bad_oracle="/tmp/public-consumer-small-bad.oracle"
val _ = AllBindingAuthority.save root ctx state snapshot receipt
fun oracle_text digest = String.concat (map frame
  ["current-max-source-oracle-v2",TheoryReader.bootstrap_digest boot,
   "7c9a1facc33a145b5c072bb0f1089be994bf166039ea54dbacc292295b30da6b",
   "bool/TRUTH","bool","TRUTH",GlobalObserver.theorem_identity boolTheory.TRUTH,
   digest,MaxOracle.count_digest state])
val _ = write oracle (oracle_text (MaxOracle.entry_digest state))
val _ = write bad_oracle (oracle_text "wrong")
fun run path = PublicConsumer.test_small {boot=boot,root=root,snapshot=snapshot,
  receipt=receipt,oracle=path,goal=goal}
val rejected = ((PublicConsumer.test_small {boot=boot,root=root,
  snapshot=snapshot,receipt=receipt ^ ".missing",oracle=oracle,goal=goal}; false)
  handle Interrupt => raise Interrupt | _ => true)
val _ = check "bad receipt rejects before public publication" rejected
val _ = check "failed public initialization keeps learning empty"
  (#observations (D.usage (holyHammer.hh_learning_state ()))=0)
val _ = run oracle
val published = holyHammer.hh_learning_state ()
val _ = check "public owner contains restored observation"
  (#observations (D.usage published)=1 andalso #active (D.usage published)=1)
val initial = holyHammer.select_mash goal [("mash",128)]
val names = case holyHammer.selection_rankings initial of
    [("mash",128,names)] => names | _ => raise Fail "small ranking shape"
val _ = holyHammer.selection_check initial
val _ = holyHammer.selection_resolve initial names
val wrong_rank = ((PublicConsumer.first {goal=goal,goal_id="bool/TRUTH",
  expected_names=["not-a-real-binding"]}; false) handle Fail "ranking differs" => true)
val _ = check "wrong expected ranking is rejected" wrong_rank
val _ = PublicConsumer.first {goal=goal,goal_id="bool/TRUTH",expected_names=names}
val _ = write oracle (oracle_text "wrong")
val rejected_oracle = ((PublicConsumer.verify_after (); false)
  handle Fail _ => true | AllBindingAuthority.Unavailable _ => true)
val _ = check "post-result mismatched oracle invalidates verification" rejected_oracle
val _ = write oracle (oracle_text (MaxOracle.entry_digest state))
val _ = PublicConsumer.verify_after ()
val _ = check "post-result oracle verifies source and public owner" true
val _ = PublicConsumer.test_small {boot=boot,root=root,snapshot=snapshot,
  receipt=receipt,oracle=oracle,goal=([],boolSyntax.F)}
val bad_goal = ((PublicConsumer.verify_after (); false)
  handle Fail _ => true | AllBindingAuthority.Unavailable _ => true)
val _ = check "post-result altered goal invalidates verification" bad_goal
val _ = check "public ranking check and resolution completed" true

val _ = PublicMain.emit_resources ()
