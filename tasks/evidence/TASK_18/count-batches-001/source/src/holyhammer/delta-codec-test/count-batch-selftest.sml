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
val cb_ctx=v2c_context "count-batch-current"
val cb_fs=List.tabulate(48,fn i=>"count-batch-"^Int.toString i)
val cb_first=v2c_obs cb_ctx D.Anonymous v2c_truth cb_fs ["a"] "first"
val cb_origin=v2c_obs cb_ctx D.Anonymous v2c_truth cb_fs ["a"] "origin"
val cb_more=v2c_obs cb_ctx D.Anonymous v2c_truth cb_fs ["a","b"] "more"
val cb_alias=v2c_obs cb_ctx D.Anonymous v2c_truth cb_fs ["alias","b"] "alias"
val cb_empty=v2c_obs cb_ctx D.Anonymous v2c_truth [] ["a"] "empty"
val cb_state=foldl(fn(o1,s)=>v2c_add o1 s)(D.empty cb_ctx)
  [cb_first,cb_origin,cb_more,cb_alias,cb_empty]
val cb_pure=v2c_obs cb_ctx D.Anonymous v2c_truth [] [] "pure"
val cb_wire=PublicD.encode_snapshot v2c_first cb_state
fun cb_load ()= #1(D.test_checked_identity_mode true NONE (fn()=>
  PublicD.decode_snapshot {context=cb_ctx,authority=v2c_second}cb_wire))
val _=check "count batches: signed k-way merge, borrowed lists and repeat"
  (D.test_count_batches_merge cb_first)
val _=check "count batches: exact fee/denial, empty/no-DF and close/refund"
  (D.test_count_batches_admission cb_ctx cb_pure)
val _=check "count batches: allocation IRQ and queued cleanup retry"
  (D.test_count_batches_faults cb_first)
val(cb_new,cb_trace,cb_admitted,cb_clean)=
  D.test_count_batches_mode true ~1 cb_load
val(cb_old,cb_old_trace,_,cb_old_clean)=
  D.test_count_batches_mode false ~1 cb_load
val cb_new=Exn.release cb_new
val cb_old=Exn.release cb_old
val cb_new_state=PublicD.snapshot_projection cb_new
val cb_old_state=PublicD.snapshot_projection cb_old
val(cb_generic,cb_generic_trace,cb_generic_admit,cb_generic_clean)=
  D.test_count_batches_mode true ~1
    (fn()=> #1(D.test_active_mode false cb_load))
val cb_generic=Exn.release cb_generic
fun cb_rank state=let
  val model=hhNB.attach_count_rows v2c_baseline
    {documents=D.document_entries state,
     observations=D.observation_entries state,counts=D.count_rows state}
in hhNB.rank model {pool=["a","alias","b"],
  goal_features=[(hash_string "count-batch-1",1.0)],n=3}end
val _=check "count batches: old public state/origins/empty/DF/generic/NB"
  (cb_uniform_parity false andalso cb_uniform_parity true andalso
   cb_admitted>0 andalso cb_clean andalso cb_old_clean andalso
   cb_generic_admit=0 andalso cb_generic_clean andalso
   cb_trace=cb_old_trace andalso cb_trace=cb_generic_trace andalso
   v2c_same_state cb_new_state cb_state andalso
   v2c_same_state cb_new_state cb_old_state andalso
   v2c_same_state cb_new_state(PublicD.snapshot_projection cb_generic) andalso
   D.encode_retained cb_new=D.encode_retained cb_old andalso
   cb_rank cb_new_state=cb_rank cb_old_state)
val cb_work=foldl op+ 0 cb_trace
fun cb_attempt enabled stop budget=let
  val _=D.test_set_restore_limit budget
  val answer=D.test_count_batches_mode enabled stop cb_load
  val _=D.test_set_restore_limit 1000000000
in answer end
fun cb_cut stop budget accepted = let
  val(left,trace,_,clean)=cb_attempt true stop budget
  val(right,old_trace,_,old_clean)=cb_attempt false stop budget
  val parity=case(left,right)of
      (Exn.Res a,Exn.Res b)=>accepted andalso
        v2c_same_state(PublicD.snapshot_projection a)
          (PublicD.snapshot_projection b)
    | (Exn.Exn Interrupt,Exn.Exn Interrupt)=>not accepted
    | (Exn.Exn(D.CodecFailure(D.Resource "restore work")),
       Exn.Exn(D.CodecFailure(D.Resource "restore work")))=>not accepted
    | _=>false
  val tag=" stop="^Int.toString stop^" budget="^Int.toString budget^"\n"
  val _=if parity then () else print("count batches: result mismatch"^tag)
  val _=if trace=old_trace then ()
    else print("count batches: debit trace mismatch"^tag)
  val _=if clean andalso old_clean then ()
    else print("count batches: cleanup mismatch"^tag)
in parity andalso trace=old_trace andalso clean andalso old_clean end
val _=check "count batches: exact work boundary and every debit IRQ/retry"
  (cb_work>0 andalso cb_cut ~1 cb_work true andalso
   cb_cut ~1 (cb_work-1) false andalso
   List.all(fn i=>cb_cut i 1000000000 false)
     (List.tabulate(length cb_trace,fn i=>i+1)) andalso
   cb_cut ~1 1000000000 true)
