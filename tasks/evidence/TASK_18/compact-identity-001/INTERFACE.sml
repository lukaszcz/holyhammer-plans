(* Internal D-to-NBData surface; existing public string APIs stay unchanged. *)
type identity
type projection_view
val projection_view : context -> state -> projection_view option
val view_current : projection_view -> unit
val view_sizes : projection_view ->
  {documents:int,observations:int,premises:int}
val with_view_workspace : projection_view -> int -> (unit -> 'a) -> 'a option
val identity_compare : identity * identity -> order
val identity_size : identity -> int
val identity_text : identity -> string
val identity_literal : identity -> string option
val view_documents : projection_view ->
  {identity:identity,features:int list} list
val view_observations : projection_view ->
  {document:identity,premises:identity list,effective:identity list,
   active:bool} list
val view_counts : projection_view -> (identity *
  {total:int,frequencies:((int*int)->unit)->unit}) list
val view_binding : projection_view -> identity ->
  {name:string,theorem:Thm.thm,pure:bool} option
val view_saved_document : projection_view -> identity ->
  {subject:identity,raw_features:string list} option
(* D proves exact identity/fact and current c/schema saved-document metadata.
   NBData alone maps winner names/theorem pointers to its library IDs and
   compares exact raw feature strings. Hashes never authorize equality.
   View construction requires exact context scope; view_current is explicitly
   consumed at attachment receipt boundaries. Other view/key operations are
   immutable and pure after publication. Unsupported/stale initial scope may
   return NONE before effects, preserving the ordinary pure string path. *)
