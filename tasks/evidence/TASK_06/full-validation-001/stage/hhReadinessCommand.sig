signature hhReadinessCommand =
sig
  (* Versioned line protocol for tools/hammer-readiness. Environment paths
     are absolute and inputs are sealed by the parent batch driver. *)
  val main : string list -> unit
end
