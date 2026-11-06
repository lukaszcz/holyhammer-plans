val _ = load "hhLearnDelta";
open HolKernel boolLib testutils
structure D = hhLearnDelta
fun grouped_update owner witness old observation =
  D.prototype_grouped_update owner witness old NONE observation
(* Synthetic non-namespace fixtures only; real observer check is separate. *)
fun fixture_fresh () = true
fun check s b = (tprint s; if b then OK () else die s)
fun verified (D.Verified x) = x | verified _ = raise Fail "verification"
val env = Context.snapshot ()
val c = D.context {environment=env,compatibility="fixed",schema="schema",
                   facts=[("boolTheory.TRUTH",TRUTH)]}
fun observation provenance = verified (D.human c {subject=D.Anonymous,
  theorem=TRUTH,features=["x"],dependencies=SOME ["boolTheory.TRUTH"],
  original_count=1,definition=false,provenance=provenance})
val z = observation "z-lexically-last-but-longer"
val a = observation "a"
val prior = #state (D.add {epoch=0,observation=z} (D.empty c))
val legacy = valOf (OS.Process.getEnv "HH16_PATH") ^ ".legacy"
val path = valOf (OS.Process.getEnv "HH16_PATH") ^ ".grouped"
val bad = path ^ ".bad"
val _ = D.prototype_save legacy prior
val authority = [("authorized-witness","fixed")]
val maker = D.prototype_grouped_empty c (("inactive-witness","fixed")::authority) fixture_fresh
val (maker,maker_outcome) = grouped_update maker "inactive-witness" "fixed" z
val _ = check "first grouped update accepted" (maker_outcome=D.Accepted)
val _ = D.prototype_grouped_save path maker
val own0 = D.prototype_grouped_load authority c fixture_fresh path
val _ = check "untrusted same-descriptor group stays inactive"
  (#observations (D.usage (D.prototype_grouped_projection own0))=0)
val _ = check "unauthorized update is rejected without mutation"
  ((grouped_update own0 "inactive-witness" "fixed" a; false)
   handle D.PrototypeFailure (D.Unauthorized _) =>
     #groups (D.prototype_grouped_summary own0)=1 | _ => false)
val (own1,first_outcome) = grouped_update own0 "authorized-witness" "fixed" z
val (own2,second_outcome) = grouped_update own1 "authorized-witness" "fixed" a
val _ = check "pure add outcomes preserved"
  (first_outcome=D.Accepted andalso second_outcome=D.Duplicate)
val expected = #state (D.add {epoch=0,observation=a} prior)
val _ = check "same-key inactive and authorized groups remain distinct"
  (#groups (D.prototype_grouped_summary own2)=2 andalso
   #observations (D.prototype_grouped_summary own2)=2 andalso
   D.prototype_fixture_entries (D.prototype_grouped_projection own2) =
     D.prototype_fixture_entries expected)
val _ = D.prototype_grouped_save path own2
val bytes = hhPosixFS.read_text path
val loaded = D.prototype_grouped_load authority c fixture_fresh path
val _ = check "representative provenance and counts survive grouped restart"
  (D.prototype_grouped_summary loaded = D.prototype_grouped_summary own2 andalso
   D.prototype_fixture_entries (D.prototype_grouped_projection loaded) =
     D.prototype_fixture_entries expected andalso
   D.premise_counts (D.prototype_grouped_projection loaded) = D.premise_counts expected andalso
   D.document_counts (D.prototype_grouped_projection loaded) = D.document_counts expected)
val all_auth = ("inactive-witness","fixed")::authority
val both = D.prototype_grouped_load all_auth c fixture_fresh path
val _ = check "later authority can activate retained same-key evidence"
  (#observations (D.usage (D.prototype_grouped_projection both))=1 andalso
   #active (D.usage (D.prototype_grouped_projection both))=1)
val (witness_duplicate,witness_dup_outcome) =
  grouped_update both "inactive-witness" "fixed" a
val large_origin_text = CharVector.tabulate (16 * 1024 * 1024,fn _ => #"s")
val large_observation = observation large_origin_text
val (large_owner,large_outcome) =
  grouped_update both "inactive-witness" "fixed" large_observation
val large_path = path ^ ".large-stamp"
val large_size = D.prototype_grouped_save large_path large_owner
val large_loaded = D.prototype_grouped_load all_auth c fixture_fresh large_path
val _ = check "large provenance uses bounded exact ordinal stamp"
  (large_outcome=D.Duplicate andalso large_size < size bytes + size large_origin_text + 1048576
   andalso D.prototype_fixture_entries (D.prototype_grouped_projection large_loaded) =
      D.prototype_fixture_entries (D.prototype_grouped_projection large_owner)
   andalso D.prototype_grouped_summary large_loaded = D.prototype_grouped_summary large_owner)
val _ = OS.FileSys.remove large_path
val witness_path = path ^ ".witness"
val _ = D.prototype_grouped_save witness_path witness_duplicate
val first_only = D.prototype_grouped_load [("inactive-witness","fixed")]
  c fixture_fresh witness_path
val _ = check "duplicate origin is retained under each authorized witness"
  (witness_dup_outcome=D.Duplicate andalso
   #groups (D.prototype_grouped_summary witness_duplicate)=2 andalso
   D.prototype_fixture_entries (D.prototype_grouped_projection first_only) =
     D.prototype_fixture_entries expected)
val _ = OS.FileSys.remove witness_path
fun other_observation provenance = verified (D.human c {subject=D.Anonymous,
  theorem=ASSUME boolSyntax.F,features=["other"],
  dependencies=SOME ["boolTheory.TRUTH"],original_count=1,definition=false,
  provenance=provenance})
val two0 = D.prototype_grouped_empty c all_auth fixture_fresh
val (two1,_) = grouped_update two0 "inactive-witness" "fixed" z
val (two2,_) = grouped_update two1 "inactive-witness" "fixed"
  (other_observation "z-other")
val (two3,_) = grouped_update two2 "authorized-witness" "fixed" a
val (two4,_) = grouped_update two3 "authorized-witness" "fixed"
  (other_observation "a-other")
val two_path = path ^ ".two"
val _ = D.prototype_grouped_save two_path two4
val two_loaded = D.prototype_grouped_load all_auth c fixture_fresh two_path
val two_new = observation "earlier-group-latest"
val two_expected = #state (D.add {epoch=0,observation=two_new}
  (D.prototype_grouped_projection two_loaded))
val (two_updated,two_outcome) =
  grouped_update two_loaded "inactive-witness" "fixed" two_new
val _ = D.prototype_grouped_save two_path two_updated
val two_again = D.prototype_grouped_load all_auth c fixture_fresh two_path
val _ = check "cross-witness update leaves unrelated shared record unchanged"
  (two_outcome=D.Duplicate andalso
   D.prototype_fixture_entries (D.prototype_grouped_projection two_again) =
     D.prototype_fixture_entries two_expected andalso
   D.usage (D.prototype_grouped_projection two_again)=D.usage two_expected)
val _ = OS.FileSys.remove two_path
(* Two independently revocable authority pairs share a witness label and
   rebound to the same current key.  Source singleton snapshots are already
   valid grouped files; the test-only join does not implement migration. *)
fun ctx name = D.context {environment=env,compatibility=name,schema="schema",
  facts=[("boolTheory.TRUTH",TRUTH)]}
fun obs context provenance = verified (D.human context {subject=D.Anonymous,
  theorem=TRUTH,features=["x"],dependencies=SOME ["boolTheory.TRUTH"],
  original_count=1,definition=false,provenance=provenance})
fun add state observation = D.add {epoch=D.epoch state,observation=observation} state
val c_a = ctx "old-A"
val c_b = ctx "old-B"
val proof_a = obs c_a "source-A"
val proof_b = obs c_b "source-B"
val owner_a0 = D.prototype_grouped_empty c_a [("shared","old-A")] fixture_fresh
val (owner_a,_) = grouped_update owner_a0 "shared" "old-A" proof_a
val owner_b0 = D.prototype_grouped_empty c_b [("shared","old-B")] fixture_fresh
val (owner_b,_) = grouped_update owner_b0 "shared" "old-B" proof_b
val path_a = path ^ ".source-a"
val path_b = path ^ ".source-b"
val joined_path = path ^ ".joined"
val _ = D.prototype_grouped_save path_a owner_a
val _ = D.prototype_grouped_save path_b owner_b
val shared_auth = [("shared","old-A"),("shared","old-B"),("shared","fixed")]
val joined = D.prototype_grouped_test_join shared_auth c fixture_fresh path_a path_b
val _ = check "exact group selectors enumerate authority descriptors"
  (D.prototype_grouped_groups joined =
   [(0,"shared","old-A",true),(1,"shared","old-B",true)])
val _ = check "unknown explicit group selector rejects"
  ((D.prototype_grouped_update joined "shared" "fixed" (SOME 99)
      (observation "not-stored"); false)
   handle D.PrototypeFailure (D.Unauthorized "unknown group") => true | _ => false)
val before_joined = D.prototype_fixture_entries (D.prototype_grouped_projection joined)
val _ = check "unspecified same-witness multi-descriptor selection rejects"
  ((D.prototype_grouped_update joined "shared" "fixed" NONE
       (observation "new-A"); false)
   handle D.PrototypeFailure (D.Unauthorized "ambiguous group") =>
     D.prototype_fixture_entries (D.prototype_grouped_projection joined)=before_joined
        | _ => false)
val new_a = observation "new-A"
val (joined_a,out_a) = D.prototype_grouped_update joined "shared" "fixed" (SOME 0) new_a
val new_b = observation "new-B-longer"
val (joined_b,out_b) = D.prototype_grouped_update joined_a "shared" "fixed" (SOME 1) new_b
val _ = D.prototype_grouped_save joined_path joined_b
val joined_again = D.prototype_grouped_load shared_auth c fixture_fresh joined_path
val _ = check "explicit group selectors preserve global representative after restart"
  (out_a=D.Duplicate andalso out_b=D.Duplicate andalso
   D.prototype_fixture_entries (D.prototype_grouped_projection joined_again) =
     D.prototype_fixture_entries (D.prototype_grouped_projection joined_b))
val only_a = D.prototype_grouped_load [("shared","old-A"),("shared","fixed")]
  c fixture_fresh joined_path
val only_b = D.prototype_grouped_load [("shared","old-B"),("shared","fixed")]
  c fixture_fresh joined_path
val expected_a0 = #state (add (D.empty c) (obs c "source-A"))
val expected_a = #state (add expected_a0 new_a)
val expected_b0 = #state (add (D.empty c) (obs c "source-B"))
val expected_b = #state (add expected_b0 new_b)
val _ = check "independently revoked descriptors retain only their own origins"
  (D.prototype_fixture_entries (D.prototype_grouped_projection only_a) =
      D.prototype_fixture_entries expected_a andalso
   D.prototype_fixture_entries (D.prototype_grouped_projection only_b) =
      D.prototype_fixture_entries expected_b)
val _ = app OS.FileSys.remove [path_a,path_b,joined_path]

(* An earlier inactive group has a later applied historic stamp. An Accepted
   update must itself carry ordering so later authorization cannot override it. *)
val order_path = path ^ ".accepted-order"
val order0 = D.prototype_grouped_empty c all_auth fixture_fresh
val (order1,_) = grouped_update order0 "inactive-witness" "fixed" z
val (order2,_) = grouped_update order1 "inactive-witness" "fixed" a
val _ = D.prototype_grouped_save order_path order2
val order3 = D.prototype_grouped_load authority c fixture_fresh order_path
val accepted = observation "newly-accepted"
val (order4,accepted_outcome) = grouped_update order3 "authorized-witness" "fixed" accepted
val _ = D.prototype_grouped_save order_path order4
val order5 = D.prototype_grouped_load all_auth c fixture_fresh order_path
val expected_order0 = #state (add (D.empty c) z)
val expected_order1 = #state (add expected_order0 a)
val expected_order = #state (add expected_order1 accepted)
val _ = check "accepted update remains latest after inactive group activates"
  (accepted_outcome=D.Accepted andalso
   D.prototype_fixture_entries (D.prototype_grouped_projection order5) =
      D.prototype_fixture_entries expected_order)
val _ = OS.FileSys.remove order_path
val cross_first = observation "cross-first-long"
val cross_second = observation "a-cross-second"
val (cross1,cross_out1) = grouped_update
  both "inactive-witness" "fixed" cross_first
val expected_cross1 = #state (D.add {epoch=0,observation=cross_first}
  (D.prototype_grouped_projection both))
val cross_path = path ^ ".cross"
val _ = D.prototype_grouped_save cross_path cross1
val cross1_loaded = D.prototype_grouped_load all_auth c fixture_fresh cross_path
val _ = check "earlier-witness update preserves exact representative on restart"
  (cross_out1=D.Duplicate andalso
   D.prototype_fixture_entries (D.prototype_grouped_projection cross1_loaded) =
     D.prototype_fixture_entries expected_cross1 andalso
   D.usage (D.prototype_grouped_projection cross1_loaded) = D.usage expected_cross1)
val (cross2,cross_out2) = grouped_update
  cross1_loaded "authorized-witness" "fixed" cross_second
val expected_cross2 = #state (D.add {epoch=0,observation=cross_second} expected_cross1)
val _ = D.prototype_grouped_save cross_path cross2
val cross_bytes = hhPosixFS.read_text cross_path
val cross2_loaded = D.prototype_grouped_load all_auth c fixture_fresh cross_path
val _ = check "crossed witnesses preserve latest provenance after restart"
  (cross_out2=D.Duplicate andalso
   D.prototype_fixture_entries (D.prototype_grouped_projection cross2_loaded) =
     D.prototype_fixture_entries expected_cross2 andalso
   D.prototype_grouped_test_update_calls ()=1)
val only_second = D.prototype_grouped_load authority c fixture_fresh cross_path
val expected_second = #state (D.add {epoch=0,observation=cross_second} expected)
val _ = check "revoked witness remains inactive without losing authorized provenance"
  (D.prototype_fixture_entries (D.prototype_grouped_projection only_second) =
     D.prototype_fixture_entries expected_second)
val (same,same_outcome) =
  grouped_update loaded "authorized-witness" "fixed" a
val _ = check "exact duplicate after restart is no-op"
  (same_outcome=D.Duplicate andalso PolyML.pointerEq (same,loaded) andalso
   D.prototype_grouped_summary same = D.prototype_grouped_summary loaded andalso
   D.prototype_grouped_test_update_calls ()=1)
val extension = observation "m-third-origin"
val (extended,extension_outcome) =
  grouped_update loaded "authorized-witness" "fixed" extension
val _ = check "disk provenance extension affects one record"
  (extension_outcome=D.Duplicate andalso
   D.prototype_grouped_test_update_calls ()=1 andalso
   #observations (D.prototype_grouped_summary extended)=2 andalso
   #groups (D.prototype_grouped_summary extended)=2)
val _ = D.prototype_grouped_save path extended
val extension_bytes = hhPosixFS.read_text path
val extension_again = D.prototype_grouped_load authority c fixture_fresh path
val expected_extension = #state (D.add {epoch=0,observation=extension} expected)
val _ = check "disk extension survives restart exactly"
  (D.prototype_fixture_entries (D.prototype_grouped_projection extension_again) =
     D.prototype_fixture_entries expected_extension andalso
   D.prototype_grouped_summary extension_again = D.prototype_grouped_summary extended)
val foreign_context = D.context {environment=env,compatibility="foreign",
  schema="schema",facts=[("boolTheory.TRUTH",TRUTH)]}
val foreign_authority = [("authorized-witness","fixed"),
                         ("authorized-witness","foreign")]
val rebound_owner = D.prototype_grouped_load foreign_authority foreign_context fixture_fresh path
val rebound_observation = verified (D.human foreign_context {subject=D.Anonymous,
  theorem=TRUTH,features=["x"],dependencies=SOME ["boolTheory.TRUTH"],
  original_count=1,definition=false,provenance="foreign-new"})
val rebound_expected = #state (D.add {epoch=0,observation=rebound_observation}
  (D.prototype_grouped_projection rebound_owner))
val (rebound_updated,rebound_outcome) = grouped_update rebound_owner
  "authorized-witness" "foreign" rebound_observation
val rebound_path = path ^ ".rebound"
val _ = D.prototype_grouped_save rebound_path rebound_updated
val rebound_reload = D.prototype_grouped_load foreign_authority foreign_context fixture_fresh rebound_path
val _ = check "changed descriptor extension rebinds and restarts exactly"
  (rebound_outcome=D.Duplicate andalso
   D.prototype_fixture_entries (D.prototype_grouped_projection rebound_reload) =
     D.prototype_fixture_entries rebound_expected andalso
   D.usage (D.prototype_grouped_projection rebound_reload) = D.usage rebound_expected)
val _ = OS.FileSys.remove rebound_path
val interrupted =
  ((Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
      (fn _ => D.prototype_grouped_test_interrupt extension_again
         "authorized-witness" "fixed" (observation "interrupt-origin")); false)
   handle Interrupt => true)
val _ = check "interrupted update preserves owner and restores test hook"
  (interrupted andalso D.prototype_grouped_test_probe_clean () andalso
   D.prototype_grouped_summary extension_again = D.prototype_grouped_summary extended)
val unrelated = verified (D.human c {subject=D.Anonymous,
  theorem=ASSUME boolSyntax.F,features=["other"],
  dependencies=SOME ["boolTheory.TRUTH"],original_count=1,
  definition=false,provenance="independent"})
val (own3,new_outcome) =
  grouped_update extension_again "authorized-witness" "fixed" unrelated
val _ = check "new key updates existing projection without replay"
  (new_outcome=D.Accepted andalso D.prototype_grouped_test_update_calls ()=2
   andalso #observations (D.usage (D.prototype_grouped_projection own3))=2
   andalso #groups (D.prototype_grouped_summary own3)=3)
fun write_bad contents = let val f=TextIO.openOut bad
  in TextIO.output(f,contents); TextIO.closeOut f end
val _ = write_bad (D.prototype_grouped_test_bad_stamp cross_bytes)
val _ = check "CRC-valid out-of-range stamp origin is rejected"
  ((D.prototype_grouped_load all_auth c fixture_fresh bad; false)
   handle D.PrototypeFailure (D.Malformed _) => true | _ => false)
val _ = OS.FileSys.remove cross_path
val _ = write_bad (D.prototype_grouped_test_bad_extension extension_bytes)
val _ = check "CRC-valid foreign extension representative rejected"
  ((D.prototype_grouped_load authority c fixture_fresh bad; false)
   handle D.PrototypeFailure (D.Malformed _) => true | _ => false)
val _ = write_bad (D.prototype_grouped_test_bad_order bytes)
val _ = check "CRC-valid group disorder rejected"
  ((D.prototype_grouped_load authority c fixture_fresh bad; false)
   handle D.PrototypeFailure (D.Malformed _) => true | _ => false)
val _ = write_bad (D.prototype_grouped_test_bad_representative bytes)
val _ = check "CRC-valid foreign representative rejected"
  ((D.prototype_grouped_load authority c fixture_fresh bad; false)
   handle D.PrototypeFailure (D.Malformed _) => true | _ => false)
val _ = check "ungrouped legacy is unsupported"
  ((D.prototype_grouped_load authority c fixture_fresh legacy; false)
   handle D.PrototypeFailure (D.Unsupported _) => true | _ => false)
fun max_observation_p i provenance = verified (D.human c {subject=D.Anonymous,
  theorem=ASSUME (Term.mk_var ("bound" ^ Int.toString i,Type.bool)),
  features=[],dependencies=SOME [],original_count=0,definition=false,
  provenance=provenance})
fun max_observation i = max_observation_p i "max"
val max_auth = [("max-witness","fixed")]
fun max_add (i,owner) =
  #1 (grouped_update owner "max-witness" "fixed"
        (max_observation i))
val max_owner = foldl max_add (D.prototype_grouped_empty c max_auth fixture_fresh)
  (List.tabulate (8192,fn i => i))
val max_path = path ^ ".max"
val _ = D.prototype_grouped_save max_path max_owner
val max_inactive = D.prototype_grouped_load [("other-witness","fixed")]
  c fixture_fresh max_path
val max_inactive_before = D.prototype_grouped_summary max_inactive
val _ = check "combined active and inactive observation quota is transactional"
  ((grouped_update max_inactive "other-witness" "fixed" (max_observation 0); false)
   handle D.PrototypeFailure (D.Resource "combined group quota") =>
     D.prototype_grouped_summary max_inactive=max_inactive_before | _ => false)
fun repeat_max 0 owner = owner
  | repeat_max n owner = let
      val loaded = D.prototype_grouped_load max_auth c fixture_fresh max_path
      val before = D.prototype_grouped_summary loaded
      val (again,result) = grouped_update loaded "max-witness" "fixed"
        (max_observation 0)
      val _ = if result=D.Duplicate andalso PolyML.pointerEq (loaded,again) andalso
        D.prototype_grouped_summary again = before andalso
        D.prototype_grouped_test_update_calls ()=1 then ()
        else raise Fail "max duplicate changed grouped owner"
      val _ = D.prototype_grouped_save max_path again
    in repeat_max (n-1) again end
val max_after = repeat_max 3 max_owner
val _ = check "8192 bound survives repeated save/load exact duplicates"
  (#observations (D.prototype_grouped_summary max_after)=8192 andalso
   #groups (D.prototype_grouped_summary max_after)=1)
val max_z = max_observation_p 0 "z-unequal-length-origin"
val max_a = max_observation_p 0 "a"
val (max_ext1,max_out1) = grouped_update
  max_after "max-witness" "fixed" max_z
val _ = check "max-bound new provenance keeps observation count"
  (max_out1=D.Duplicate andalso
   #observations (D.prototype_grouped_summary max_ext1)=8192 andalso
   D.prototype_grouped_test_update_calls ()=1)
val (max_ext2,max_out2) = grouped_update
  max_ext1 "max-witness" "fixed" max_a
val expected_max1 = #state (D.add {epoch=0,observation=max_z}
  (D.prototype_grouped_projection max_after))
val expected_max2 = #state (D.add {epoch=0,observation=max_a} expected_max1)
val _ = D.prototype_grouped_save max_path max_ext2
val max_again = D.prototype_grouped_load max_auth c fixture_fresh max_path
val _ = check "max-bound extension exact provenance and quotas survive restart"
  (max_out2=D.Duplicate andalso
   D.prototype_fixture_entries (D.prototype_grouped_projection max_again) =
      D.prototype_fixture_entries expected_max2 andalso
   D.usage (D.prototype_grouped_projection max_again) = D.usage expected_max2 andalso
   #payload_bytes (D.prototype_grouped_summary max_again) =
      #payload_bytes (D.prototype_grouped_summary max_ext2))
val _ = OS.FileSys.remove max_path
val reset = D.prototype_grouped_reset own3
val _ = check "reset drops all grouped evidence"
  (#groups (D.prototype_grouped_summary reset)=0 andalso
   #observations (D.usage (D.prototype_grouped_projection reset))=0)
val target_before = hhPosixFS.read_text path
val fresh_owner = D.prototype_grouped_load authority c fixture_fresh path
val _ = check "actual exclusive-create collision retries without touching candidate"
  (D.prototype_grouped_test_exclusive_collision path fresh_owner andalso
   hhPosixFS.read_text path=target_before)
val _ = check "interrupted collision fixture cleans its owned files"
  (Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
     (fn _ => D.prototype_grouped_test_collision_interrupt path fresh_owner) andalso
   hhPosixFS.read_text path=target_before)
val _ = check "exclusive create failure leaves target and no owned temp"
  (D.prototype_grouped_test_owned_fault path fresh_owner "create" andalso
   hhPosixFS.read_text path=target_before)
val _ = check "internal write failure cleans owned temp"
  (D.prototype_grouped_test_owned_fault path fresh_owner "write" andalso
   hhPosixFS.read_text path=target_before)
val long_origin = CharVector.tabulate (100000,fn _ => #"p")
val (partial_owner,_) = grouped_update fresh_owner
  "authorized-witness" "fixed" (observation long_origin)
val _ = check "partial write failure cleans owned temp and preserves target"
  (D.prototype_grouped_test_owned_fault path partial_owner "partial" andalso
   hhPosixFS.read_text path=target_before)
val _ = check "internal cleanup failure is explicitly reported"
  (D.prototype_grouped_test_owned_fault path fresh_owner "cleanup" andalso
   hhPosixFS.read_text path=target_before)
val _ = check "interrupt plus cleanup failure has distinct outcome"
  (Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
     (fn _ => D.prototype_grouped_test_owned_fault path fresh_owner "interrupt-cleanup")
   andalso hhPosixFS.read_text path=target_before)
val _ = check "post-write cleanup failure is reported and target stays unchanged"
  (D.prototype_grouped_test_cleanup_failure path fresh_owner andalso
   hhPosixFS.read_text path=target_before)
val interrupted_handoff =
  Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
    (fn _ => D.prototype_grouped_test_handoff_interrupt path fresh_owner)
val _ = check "interrupt at helper handoff cleans owned temp and preserves target"
  (interrupted_handoff andalso hhPosixFS.read_text path=target_before)
val interrupted_save =
  Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
    (fn _ => D.prototype_grouped_test_save_fault path fresh_owner true)
val _ = check "interrupt after temporary write cleans temp and preserves target"
  (interrupted_save andalso hhPosixFS.read_text path=target_before)
val _ = check "stale after temporary write cleans temp and preserves target"
  (D.prototype_grouped_test_save_fault path fresh_owner false andalso
   hhPosixFS.read_text path=target_before)
val _ = check "mutation and restore during load invalidates candidate"
  ((D.prototype_grouped_test_mutation_load authority c fixture_fresh path; false)
   handle D.PrototypeFailure (D.Unauthorized _) =>
     D.prototype_grouped_test_load_probe_clean () | _ => false)
val saved_context = Context.snapshot ()
val _ = Context.update (fn c => c)
val _ = Context.restore saved_context
val _ = check "restored snapshot does not recertify stale owner"
  ((D.prototype_grouped_projection loaded; false)
   handle D.PrototypeFailure (D.Unauthorized _) => true | _ => false)
val _ = check "stale owner rejects even an exact duplicate"
  ((grouped_update loaded "authorized-witness" "fixed" a; false)
   handle D.PrototypeFailure (D.Unauthorized _) => true | _ => false)
val _ = check "restored Context cannot revive owner through reset"
  ((D.prototype_grouped_reset loaded; false)
   handle D.PrototypeFailure (D.Unauthorized _) => true | _ => false)
val _ = check "stale owner rejects save before file publication"
  ((D.prototype_grouped_save bad loaded; false)
   handle D.PrototypeFailure (D.Unauthorized _) => true | _ => false)
val _ = app OS.FileSys.remove [legacy,path,bad]
