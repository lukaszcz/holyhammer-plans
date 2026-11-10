signature hhReadinessMetrics =
sig
  datatype phase = Extraction | Conversion | Sparse | MePo | IO
                 | Selector | Ranking
  type timing =
    {phase : phase, calls : int, failures : int,
     inclusive : Time.time, exclusive : Time.time}
  datatype validity = Valid | Invalid of phase list
  type report =
    {timings : timing list, counters : (string * IntInf.int) list,
     validity : validity}
  exception Cancelled
  val is_cancelled : exn -> bool
  val phase_name : phase -> string
  (* Measurements belong to the calling thread. Child workers do not inherit
     a scope. The benchmark uses automatic=false and synchronous publication.
     Nested spans report both inclusive and exclusive time, including spans
     ending by exception. Uninstrumented work remains in the boundary total.
     The clock seam makes boundary tests independent of machine speed. *)
  val capture :
    {clock : unit -> Time.time, cancelled : unit -> bool} ->
    (unit -> 'a) -> 'a Exn.result * report
  val measure : phase -> (unit -> 'a) -> 'a
  (* Observe an initial diagnostic failure, or an ending diagnostic selected
     after successful work, inside the protected measurement scope and before
     resource retirement. Never observe secondary diagnostics after failed
     work. Observer errors cannot replace the selected error; no active scope
     simply executes the work. measure is the no-op-observer wrapper. *)
  val measure_observing : (exn -> unit) -> phase -> (unit -> 'a) -> 'a
  (* Invalid phases have missing measurements, not successful zero work.
     Invalid [] denotes a scope/attribute restoration failure. *)
  val valid_report : report -> bool
  val measurements_valid : unit -> bool
  (* Acquisition/registration is protected and measured; the complete body
     owns its resource before interruption resumes. The supplied close is
     attempted at most once, including when explicitly requested by body.
     A failed body remains primary over disposal/restoration failures. *)
  val with_resource : phase ->
    {acquire : unit -> 'a, release : 'a -> unit} ->
    ('a * (unit -> unit) -> 'b) -> 'b
  (* Same selected-diagnostic contract as measure_observing. Registration
     precedes the acquisition measurement's ending diagnostic. with_resource
     is the no-op-observer wrapper for this single resource implementation. *)
  val with_resource_observing : (exn -> unit) -> phase ->
    {acquire : unit -> 'a, release : 'a -> unit} ->
    ('a * (unit -> unit) -> 'b) -> 'b
  (* The owner may acquire at a later point in its body, before any failable
     validation/handoff. It owns at most one resource through the full body. *)
  val with_owner : ('a -> unit) ->
    (((unit -> 'a) -> 'a) * (unit -> unit) -> 'b) -> 'b
  (* Independently record a typed retirement receipt or failure. The actual
     operation exception remains first over any diagnostic recording fault. *)
  val retire :
    {operation : unit -> 'a, record : 'a Exn.result -> unit} -> 'a
  val count : string -> IntInf.int -> unit
  (* Read-only calling-thread scope test; workers do not inherit scopes. *)
  val has_scope : unit -> bool
  val checkpoint : unit -> unit
  val current_counter : string -> IntInf.int
  val counter : report -> string -> IntInf.int
end
