signature TheoryReader =
sig

  exception TheoryReader of string
  type raw_theory = RawTheory_dtype.raw_theory
  type sharing_tables = RawTheory_dtype.sharing_tables
  type 'a raw_exports = 'a RawTheory_dtype.raw_exports
  type 'a raw_core = {tables : sharing_tables, exports : 'a raw_exports}
  val load_thydata : {thyname:string,path:string,hash:string} ->
                     (Thm.thm * DB_dtype.thminfo) Symtab.table
  (* Experimental trusted-heap bootstrap only; not a production API. *)
  type bootstrap_receipt
  val bootstrap_names : unit -> string list
  val bootstrap_seal : string list -> bootstrap_receipt option
  val bootstrap_digest : bootstrap_receipt -> string
  val bootstrap_fresh : bootstrap_receipt -> bool
  val bootstrap_current : bootstrap_receipt -> bool
  (* Instrumented fixture counters; elapsed microseconds, not production API. *)
  val witness_stats : unit -> {files:int, bytes:IntInf.int, read_us:IntInf.int,
    hash_us:IntInf.int, decode_us:IntInf.int, seal_us:IntInf.int,
    seal_hash_us:IntInf.int, current_calls:int, current_us:IntInf.int}
  val core_decode : string raw_core HOLsexp.decoder

  val load_raw_thydata : {path:string} -> raw_theory

  (* Hook for alternative theorem sources (e.g., proof trace replay).
     When set to something other than the default, load_thydata dispatches
     to this function instead of loading theorems from .dat files. *)
  val load_thydata_fn :
      ({thyname:string,path:string,hash:string} ->
       (Thm.thm * DB_dtype.thminfo) Symtab.table) ref

end

(* [load_thydata thyname fname] loads the filename and makes the appropriate
   changes to the theory hierarchy in response to the data stored there.  In
   other words, this is done mostly for the side-effects. The map returned
   allows <nm>Theory.sml files to then bind SML identifiers corresponding to
   theorem names to theorem values.
*)
