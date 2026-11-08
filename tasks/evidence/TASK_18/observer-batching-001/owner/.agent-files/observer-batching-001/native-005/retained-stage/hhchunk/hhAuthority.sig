(* Trusted, caller-serialized replay only: every relevant command must pass
   through run, and no raw compiler, loader, namespace or hook bypass is
   permitted. The bootstrap must be created by a trusted heap builder. *)
signature hhAuthority =
sig
  type recorder
  type witness
  val observe : TheoryReader.bootstrap_receipt -> unit
  val run : string -> unit
  (* Queue one trusted callback during an observed command. It runs after
     successful command commit and is discarded on failure. The callback
     constructs and captures its context at the boundary, not before it;
     callers serialize it and prohibit HOL/namespace mutation during it. *)
  val after_command : (unit -> unit) -> bool
  (* Lifecycle control runs only after a mutation-free observed command;
     its source is excluded from portable replay lineage. *)
  val after_control : (unit -> unit) -> bool
  (* Process-local only. NONE means observation is unavailable or dirty.
     Changes on every observed namespace write; never serialize this value. *)
  val namespace_generation : unit -> IntInf.int option
  (* A fence captured inside a command is usable only after that command
     commits and while observed namespace writes remain unchanged. The
     caller separately checks the exact Context and its mutation fence. *)
  type namespace_fence
  val capture_namespace_fence : unit -> namespace_fence option
  val namespace_fence_current : namespace_fence -> bool
  (* Pending continuity only: never authorizes persistence capture. *)
  val namespace_fence_extendable : namespace_fence -> bool
  val start : TheoryReader.bootstrap_receipt -> recorder option
  (* Low-level trusted seam. The caller must derive both fields from the
     exact live delta context, never from a saved record or a stale capture.
     Supported lifecycle code uses hhLearnDelta.capture_authority, which
     checks the context fence before and after this call. This function does
     not authenticate arbitrary caller-supplied strings. *)
  val capture : recorder ->
    {compatibility : string, schema : string} -> witness option
  val descriptor : witness -> string option
  val certify : witness ->
    {compatibility : string, schema : string, witness : string} -> bool
end
