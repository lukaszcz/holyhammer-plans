structure selftest = struct
open HolKernel boolLib aiLib testutils
structure PublicD = hhLearnDelta
(* Legacy wire/error oracles retain their explicit V1 writer. New default
   workflow checks call PublicD directly, without this fixture override. *)
structure D = struct
  open PublicD
  val encode_snapshot = PublicD.test_encode_snapshot_v1
end
val _ = new_theory "task17_codec_fixture"
fun check label value = (tprint label; if value then OK () else die label)
val _=ignore arithmeticTheory.ADD_CLAUSES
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
fun v2c_fold ctx observations = foldl
  (fn (observation,state) => v2c_add observation state)
  (D.empty ctx) observations
val v2c_first = SOME (hhAuthority.fixture "first")
val v2c_second = SOME (hhAuthority.fixture "second")
val v2c_deny = SOME (hhAuthority.fixture "deny")
fun v2c_same_state left right = D.usage left=D.usage right andalso
  D.premise_counts left=D.premise_counts right andalso
  D.document_counts left=D.document_counts right andalso
  D.document_entries left=D.document_entries right andalso
  D.observation_entries left=D.observation_entries right andalso
  D.inactive_reasons left=D.inactive_reasons right
fun v2c_same_stored left right =
  v2c_same_state (D.snapshot_projection left) (D.snapshot_projection right)
  andalso D.snapshot_retained_usage left=D.snapshot_retained_usage right
  andalso D.snapshot_inactive_count left=D.snapshot_inactive_count right
  andalso D.test_v2_retained_rows left=D.test_v2_retained_rows right
  andalso D.test_v2_projection_rows left=D.test_v2_projection_rows right
  andalso D.test_v2_stamps left=D.test_v2_stamps right
type cmf_case =
  {wire:string,source:D.context,target:D.context,
   expected:(string * string) list}

fun cmf_decode (data:cmf_case) authority () =
  PublicD.decode_snapshot {context= #target data,authority=authority}
    (#wire data)

fun cmf_same_bytes left right =
  v2c_same_stored left right andalso
  PublicD.encode_retained left=PublicD.encode_retained right

fun ci_load enabled room (data:cmf_case) authority =
  D.test_checked_identity_mode enabled room (fn()=>
    #1(D.test_active_mode true (cmf_decode data authority)))
fun ci_uniform mixed : cmf_case = let
  fun context ()=v2c_context "uniform-compact"
  val source=context()
  fun obs fs ps origin=v2c_obs source D.Anonymous v2c_truth fs ps origin
  val same=obs ["x","y"] ["a"] "first"
  val observations=[same,obs ["x","y"] ["a","alias"] "second",
    obs ["x","y"] ["a"] "duplicate",
    obs ["pure"] ["pure"] "pure"] @
    (if mixed then [obs ["z"] ["a"] "different",
      obs [] ["a"] "empty"] else [])
  val state=v2c_fold source observations
  val wire=PublicD.encode_snapshot v2c_first state
  val expected=map(fn(name,_)=>
    (name,valOf(D.fact_identity source name))) v2c_facts
in {source=source,target=context(),wire=wire,expected=expected} end
fun ci_uniform_pair mixed = let
  val data=ci_uniform mixed
  fun load compact authority ()=ci_load compact NONE data authority
  val ((actual,_),stats)=D.test_uniform_mode true (load true v2c_second)
  val ((expected,_),old)=D.test_uniform_mode false (load true v2c_second)
  val ((generic,_),fallback)=D.test_uniform_mode true (load false v2c_second)
  val ((inactive,_),excluded)=D.test_uniform_mode true (load true NONE)
  fun update stored = let
    val state=D.snapshot_projection stored
    val observation=v2c_obs (#target data) D.Anonymous v2c_truth
      ["after-return"] ["a","alias"] "after-return"
  in D.add {epoch=D.epoch state,observation=observation} state end
  val next=update actual
  val previous=update expected
  val repeated=v2c_obs (#target data) D.Anonymous v2c_truth
    ["x","y"] ["a"] "first"
  val duplicate=D.add {epoch=D.epoch(#state next),observation=repeated}
    (#state next)
in #created stats>0 andalso
  (if mixed then #promoted stats>0 else #promoted stats=0) andalso
  #created old=0 andalso #created fallback=0 andalso #created excluded=0
  andalso #active(D.usage(D.snapshot_projection inactive))=0
  andalso cmf_same_bytes actual expected andalso cmf_same_bytes actual generic
  andalso v2c_same_state (#state next) (#state previous) andalso
  (case #outcome duplicate of D.Duplicate=>
    v2c_same_state (#state duplicate) (#state next) | _=>false)
end
(* The legacy Uniform helper intentionally selects that implementation;
   explicitly select Batch inside it for the identical checked inputs. *)
fun cb_uniform_parity mixed = let
  val data=ci_uniform mixed
  fun load ()= #1(ci_load true NONE data v2c_second)
  val(expected,oldstats)=D.test_uniform_mode true load
  val((answer,_,admitted,clean),stats)=D.test_uniform_mode true
    (fn()=>D.test_count_batches_mode true ~1 load)
  val actual=Exn.release answer
  fun update stored=let
    val state=D.snapshot_projection stored
    val observation=v2c_obs (#target data) D.Anonymous v2c_truth
      ["after-return"] ["a","alias"] "after-return"
  in D.add {epoch=D.epoch state,observation=observation}state end
  val next=update actual val prior=update expected
  val repeated=v2c_obs (#target data) D.Anonymous v2c_truth
    ["x","y"] ["a"] "first"
  val duplicate=D.add {epoch=D.epoch(#state next),observation=repeated}
    (#state next)
  val same=cmf_same_bytes actual expected
  val updates=v2c_same_state (#state next)(#state prior)
  val duplicates=case #outcome duplicate of D.Duplicate=>
      v2c_same_state (#state duplicate)(#state next) | _=>false
  val oldroute= #created oldstats>0 andalso
    (if mixed then #promoted oldstats>0 else #promoted oldstats=0)
  val newroute=admitted>0 andalso #created stats=0 andalso #promoted stats=0
  val _=print("BATCH_UNIFORM mixed="^Bool.toString mixed^
    " admitted="^Int.toString admitted^" created="^
    Int.toString(#created stats)^" promoted="^Int.toString(#promoted stats)^
    " old_created="^Int.toString(#created oldstats)^" old_promoted="^
    Int.toString(#promoted oldstats)^" state="^Bool.toString same^
    " updates="^Bool.toString updates^" duplicate="^Bool.toString duplicates^
    " clean="^Bool.toString clean^"\n")
in oldroute andalso newroute andalso clean andalso same andalso
  updates andalso duplicates end
val _=check "uniform counts: original compact publication and later updates"
  (ci_uniform_pair false andalso ci_uniform_pair true)
val _=check "count batches: identical Uniform cases retain all semantics"
  (cb_uniform_parity false andalso cb_uniform_parity true)
end
