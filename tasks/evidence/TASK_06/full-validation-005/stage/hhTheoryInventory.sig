signature hhTheoryInventory =
sig
  datatype loadability = Certified | Unverified | Rejected of string

  type parent = {name : string, hash : string}
  type entry =
    {name : string, source : string option, object_stem : string,
     data : string, hash : string, parents : parent list,
     parent_closure : parent list, loadability : loadability}
  type exclusion = {name : string, reason : string}
  type coverage =
    {srcfiles : string list, dat_theories : string list,
     certified : string list, excluded : exclusion list, partial : bool}
  type manifest = {entries : entry list, coverage : coverage}

  (* Discovery is deliberately raw.  In particular, its file counts do not
     imply that any theory has decoded or loaded successfully. *)
  val theories_from_srcfile_lines : string list -> string list
  val dat_paths_under : string -> string list
  val raw_coverage : {root : string} -> coverage

  (* [resolutions] maps an ambiguous theory name to its selected .dat path.
     Aliases of the same physical file coalesce automatically. *)
  val build_manifest :
    {root : string, resolutions : (string * string) list,
     exclusions : exclusion list} -> manifest
  val certify_manifest :
    {hol : string, manifest : manifest, names : string list} -> manifest
  (* Revalidates selected files, rejects incompatible preloaded theories,
     and loads the selected closure using its generated compiled output. *)
  val load_selected : manifest -> string -> unit
  val entry_named : manifest -> string -> entry
  val certified_names : manifest -> string list
  val encode_manifest : manifest -> string
  val decode_manifest : string -> manifest
  val write_manifest : string -> manifest -> unit
  val read_manifest : string -> manifest

  datatype runtime_revision =
      Sealed of {hash : string, parents : string list}
    | Open of {parents : string list}
  type runtime_entry = {name : string, revision : runtime_revision}
  type runtime_inventory = {entries : runtime_entry list, order : string list}
  val capture_runtime_with_checkpoint :
    (unit -> unit) -> Context.t -> string list -> runtime_inventory
  val capture_runtime : Context.t -> string list -> runtime_inventory
end
