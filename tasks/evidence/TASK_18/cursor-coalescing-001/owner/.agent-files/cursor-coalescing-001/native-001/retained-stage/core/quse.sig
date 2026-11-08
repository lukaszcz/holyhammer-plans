signature QUse =
sig

(* Optional trusted observer. An outer REPL command owns nested uses; a
   standalone use owns one transaction covering its whole file. In all
   file transactions, Poly/ML AsyncOnce protects cleanup: after a caught
   async interrupt, another may wait for a synchronous interrupt point or
   until normal attributes are restored. Compiler bodies use restored
   attributes; each transaction restores its caller's attributes on return
   or exception. NONE installs no observer adapters. *)
type observer =
  {namespace : PolyML.NameSpace.nameSpace, command_open : unit -> bool,
   begin_command : unit -> unit, end_command : exn option -> unit,
   boundary : string -> unit, read_chunk : string -> unit,
   violation : unit -> unit}
val observer : observer option ref
(* Direct assignments remain eager unless they restore the exact installed
   immutable bundle authorized below. No callback alias implies purity.
   DeferPureQueries requires read_chunk to do only private source bookkeeping
   and lookup/all callbacks to perform only namespace queries, with no user
   callbacks, source inspection, namespace mutation or observer replacement.
   Queries may then precede notification; mutations and evaluation may not.
   The installer creates a new bundle for DeferPureQueries. Authorization
   belongs to that installed record, obtainable through !observer, not to
   the supplied record. Only command_open is wrapped; it delegates once.
   The owner is weakly held through a private ref retained by that wrapper.
   Explicit Eager/clear or an observed different/NONE observer invalidates
   authorization. A raw clear-and-restore of the same installed bundle
   between observations is not detected. Use the installer to clear at once. *)
datatype notification_policy = Eager | DeferPureQueries
val install_observer :
  {hooks: observer option, policy: notification_policy} -> unit
(* Eager observed input is delivered before every namespace callback.
   Both policies deliver before namespace mutation, declaration execution,
   boundary and completion, in nonempty chunks of at most4096 characters.
   Chunk partitions are not source boundaries. *)
(* Lightweight process-local accounting, independent of any learner.  Reset
   is one-shot and fails inside a command or after a previous reset. *)
type passive_state =
  {initialized : bool, commands : IntInf.int, writes : IntInf.int,
   command_writes : IntInf.int option}
val resetPassive : unit -> bool
val passiveState : unit -> passive_state
val beginPassive : unit -> unit
(* A REPL command is always a distinct top-level command, even if a previous
   unobserved command was interrupted before its accounting was released. *)
val beginRepl : unit -> unit
val endPassive : unit -> unit
val passiveNamespace : PolyML.NameSpace.nameSpace -> PolyML.NameSpace.nameSpace

val use : string -> unit
val useScript : string -> unit
val prim_use : {quietOpen : bool} -> string -> unit

(* True if any HOLSource parse error has been reported since this
   structure was loaded.  Consulted by the `bin/hol run` driver to
   translate silent parse errors into a non-zero process exit. *)
val hadError : unit -> bool

(* When true, `use` / `useScript` exit the process with failure as
   soon as a top-level dec finishes compiling under a parse error
   that has set the `hadError` flag.  The non-interactive `bin/hol`
   drivers (`run`, `buildheap`) flip this on; the interactive ones
   (`repl`, `lsp`) leave it off so a single parse failure doesn't
   abort the whole session. *)
val failOnError : bool ref

end
