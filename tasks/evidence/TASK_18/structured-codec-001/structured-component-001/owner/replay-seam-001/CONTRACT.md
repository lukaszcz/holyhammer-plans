# Checked owner replay extraction contract

Input is the independently approved frozen compiler/V1 checkpoint (195 PASS).
Extract only the section from val restore_fuel through in loaded end. Keep
all V1 row parsing, grant_incidence, trailing, used_strings and used_descriptors
checks at their existing caller point BEFORE the new function call.

Private Codec types/function to supply:

    type checked_row = observation list *
      (observation list * (int * string) list * (int * string) list) option
    datatype checked_table = CheckedTable of
      {rows:checked_row list,
       descriptors:(string * string * string option) vector,
       source_id_count:int,rebound_id_count:int,
       rebound_intern:(string,int) Redblackmap.dict}
    fun restore_checked current ctx (CheckedTable data) : loaded = ...

The projected metadata domains differ: effective counts use SOURCE IDs,
bounded by source_id_count; ALL premises admission membership uses CANONICAL
IDs bounded by rebound_id_count. rebound_intern maps exact canonical text to
those IDs and is already lexicographically ordered. Source aliases may share
one canonical ID. Do not infer either dimension from the other.

Replace the old V1 replay section only with restore_checked (fn () => ()) ctx
(CheckedTable {rows=rows,descriptors=descriptors,
 source_id_count=Vector.length strings,rebound_id_count= !rebound_next,
 rebound_intern= !rebound_intern}). The V1 callback is a literal true no-op.
Within replay, substitute these dimensions/map for the corresponding old
Vector.length strings / !rebound_next / !rebound_intern occurrences only.
V2 later supplies the same fully validated checked table and a real current
fence callback. Invoke current at entry and before return/publication; these
are no-ops in V1 and must not add any V1 debit, validation or changed error.

Keep inert and active folds separate, original fresh inert descriptor policy,
Thread_Attributes/Exn hook restoration, every explicit restore charge, shared
add admission/quota/duplicate/provenance behavior, count/DF/membership staging,
freeze order and source_keys/witness construction exactly. No format field or
certificate implementation belongs in this backend fragment. Codec.loaded
stays unchanged; parent owns owner-version metadata outside it.

Own standalone replay.sml, V1-adapter.patch and necessary driver anchor patch,
plus inverse/body proof and source receipts. Never edit parent live D/driver.
You may build an isolated source overlay from this checkpoint in a NEW own
origin/develop worktree to prepare ordinary195 compile/regression evidence,
but no native until root coordination/grant. Reconstruct the original body
by undoing the three dimension/map substitutions and removing the two no-op
current calls, and prove byte exact. Existing fixture labels/scenarios stay.
