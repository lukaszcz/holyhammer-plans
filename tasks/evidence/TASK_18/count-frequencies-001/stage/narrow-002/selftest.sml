structure selftest = struct
open HolKernel boolLib aiLib testutils
structure PublicD=hhLearnDelta
structure D=hhLearnDelta
val _=new_theory "task17_codec_fixture"
fun check label value=(tprint label;if value then OK() else die label)
val v2c_truth = DB.fetch "bool" "TRUTH"
val v2c_add_thm = DB.fetch "arithmetic" "ADD_CLAUSES"
val v2c_mult_thm = DB.fetch "arithmetic" "MULT_CLAUSES"
val v2c_schema = "v2-compat-schema"
val v2c_facts = [("a",v2c_add_thm),("alias",v2c_add_thm),
  ("b",v2c_mult_thm),("pure",v2c_truth)]
fun v2c_context label = D.context {environment=Context.snapshot (),
  compatibility=label,schema=v2c_schema,facts=v2c_facts}
val v2c_source = v2c_context "v2-compat-source"
val v2c_other = v2c_context "v2-compat-other"
val v2c_target = v2c_context "v2-compat-target"
val v2c_schema_source = D.context {environment=Context.snapshot (),
  compatibility="v2-compat-source",schema="v2-compat-other-schema",
  facts=v2c_facts}
fun v2c_obs ctx subject theorem features dependencies provenance =
  case D.human ctx {subject=subject,theorem=theorem,features=features,
    dependencies=SOME dependencies,original_count=length dependencies,
    definition=false,provenance=provenance} of D.Verified value => value
  | _ => raise Fail "v2 compatibility observation"
fun v2c_add observation state = #state
  (D.add {epoch=D.epoch state,observation=observation} state)
val v2c_first = SOME (hhAuthority.fixture "first")
val v2c_second = SOME (hhAuthority.fixture "second")
fun v2c_same_state left right = D.usage left=D.usage right andalso
  D.premise_counts left=D.premise_counts right andalso
  D.document_counts left=D.document_counts right andalso
  D.document_entries left=D.document_entries right andalso
  D.observation_entries left=D.observation_entries right andalso
  D.inactive_reasons left=D.inactive_reasons right
val v2c_ax = valOf (D.fact_identity v2c_target "a")
val v2c_bx = valOf (D.fact_identity v2c_target "b")
val v2c_aliasx = valOf (D.fact_identity v2c_target "alias")
val v2c_purex = valOf (D.fact_identity v2c_target "pure")
val v2c_baseline = hhNB.compile
  {documents=[{identity="v2-base-a",features=[]},
              {identity="v2-base-b",features=[]},
              {identity="v2-base-pure",features=[]}],
   candidates=[{name="a",identity=v2c_ax,document="v2-base-a",pure=false},
               {name="b",identity=v2c_bx,document="v2-base-b",pure=false},
               {name="alias",identity=v2c_aliasx,document="v2-base-a",
                pure=false},
               {name="pure",identity=v2c_purex,document="v2-base-pure",
                pure=true}],
   observations=[]}
val _=check "count rows: structural freeze guard and exact values"
  (D.test_count_frequency_shapes())
val _=check "count rows: sparse updates, zero tombstones and negatives"
  (D.test_count_frequency_updates())
val _=check "count rows: ordered reentrant folds retry after interruption"
  (D.test_count_frequency_folds())
val _=check "count rows: every update debit IRQ preserves old snapshots"
  (D.test_count_frequency_interrupts())
val _=check "count rows: exact update work boundary matches ordinary trees"
  (D.test_count_frequency_quota())
val cf_ctx=v2c_context "v2-compat-target"
val cf_features=List.tabulate(80,fn i=>"count-frequency-"^Int.toString i)
val cf_first=v2c_obs cf_ctx D.Anonymous v2c_truth cf_features ["a"] "first"
val cf_second=v2c_obs cf_ctx D.Anonymous v2c_truth
  ("count-frequency-new"::tl cf_features) ["a"] "second"
val cf_tree=v2c_add cf_first (D.empty cf_ctx)
val cf_wire=PublicD.encode_snapshot v2c_first cf_tree
val cf_flat=PublicD.snapshot_projection(PublicD.decode_snapshot
  {context=cf_ctx,authority=v2c_second}cf_wire)
val cf_tree_next=v2c_add cf_second cf_tree
val cf_flat_next=v2c_add cf_second cf_flat
val cf_foreign=v2c_context "count-frequency-foreign"
val cf_tree_inactive= #state(D.recontext cf_foreign cf_tree_next)
val cf_flat_inactive= #state(D.recontext cf_foreign cf_flat_next)
val cf_tree_again= #state(D.recontext cf_ctx cf_tree_inactive)
val cf_flat_again= #state(D.recontext cf_ctx cf_flat_inactive)
val cf_round=PublicD.snapshot_projection(PublicD.decode_snapshot
  {context=cf_ctx,authority=v2c_second}
  (PublicD.encode_snapshot v2c_first cf_flat_next))
fun cf_rank state=let
  val model=hhNB.attach_count_rows v2c_baseline
    {documents=D.document_entries state,
     observations=D.observation_entries state,counts=D.count_rows state}
in hhNB.rank model {pool=["a","b"],
  goal_features=[(hash_string "count-frequency-1",1.0)],n=2}end
val _=check "count rows: public update, recontext, snapshot and NB parity"
  (D.test_count_frequency_state_shapes cf_tree=(1,0) andalso
   D.test_count_frequency_state_shapes cf_flat=(0,1) andalso
   D.test_count_frequency_state_shapes cf_flat_next=(0,1) andalso
   v2c_same_state cf_flat cf_tree andalso
   v2c_same_state cf_flat_next cf_tree_next andalso
   v2c_same_state cf_flat (D.snapshot_projection
     (PublicD.decode_snapshot {context=cf_ctx,authority=v2c_second}cf_wire))
   andalso v2c_same_state cf_flat_inactive cf_tree_inactive andalso
   #active(D.usage cf_flat_inactive)=0 andalso
   v2c_same_state cf_flat_again cf_tree_again andalso
   v2c_same_state cf_round cf_tree_next andalso
   v2c_same_state (v2c_add cf_second cf_flat_next) cf_tree_next andalso
   cf_rank cf_flat_next=cf_rank cf_tree_next)

end
