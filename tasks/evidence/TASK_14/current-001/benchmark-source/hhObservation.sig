(* Foreground verified observation producers. No files, queues or scheduling. *)
signature hhObservation =
sig
  (* Derive complete dependencies/count/definition status from the kernel and
     captured HOL database. No caller-supplied completeness flag or features.
     Exceptions become explicit invalid evidence; Interrupt is propagated. *)
  val human : hhLearnDelta.context -> Thm.thm -> hhLearnDelta.verified
  (* Reuse only sequentially inside one immutable captured context. Memoizes
     dependency resolution, not proof observations or learned counts. *)
  val human_acquirer : hhLearnDelta.context ->
    hhLearnDelta.subject -> Thm.thm -> hhLearnDelta.verified
  val checked : hhLearnDelta.context -> hhReconstruct.checked_result ->
    hhLearnDelta.verified
end
