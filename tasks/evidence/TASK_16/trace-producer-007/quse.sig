signature QUse =
sig

val trace_heap_begin : string -> unit
val trace_heap_finish : unit -> unit
val trace_enable : string -> unit
val trace_event : string -> string -> (unit -> 'a) -> 'a
val trace_window : string -> (unit -> 'a) -> 'a
val trace_pause : unit -> bool
val trace_resume : bool -> unit
val trace_stop : unit -> int
val trace_report : unit -> unit

(* Experimental observer hooks; NONE/no-op preserves existing behavior. *)
val observedNamespace : PolyML.NameSpace.nameSpace option ref
val observedBoundary : (string -> unit) ref
val observedRead : (char -> unit) ref
val observedViolation : (unit -> unit) ref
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
