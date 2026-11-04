(* Capture the loader state at entry, before explicit qualification bootstrap. *)
fun quote s = "\"" ^ String.translate (fn c => case c of
    #"\"" => "\\\"" | #"\\" => "\\\\" | #"\n" => "\\n"
  | #"\r" => "\\r" | #"\t" => "\\t"
  | _ => if Char.ord c < 32 then raise Fail "control character" else str c) s ^ "\""
fun array xs = "[" ^ String.concatWith "," (map quote xs) ^ "]"
val _ = print ("HHLOADER {\"event\":\"initial-loader-state\",\"loaded\":" ^
  array (Meta.loaded ()) ^ ",\"load_paths\":" ^ array (!Meta.loadPath) ^ "}\n")
