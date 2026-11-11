signature TheorySHA256 =
sig
  (* Lowercase hexadecimal SHA-256 of the exact bytes; NONE above 16 MiB. *)
  val digest : string -> string option
end
