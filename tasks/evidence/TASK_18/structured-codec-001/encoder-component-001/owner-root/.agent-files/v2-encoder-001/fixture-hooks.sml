(* Fixture-only exports: insert inside hhLearnDelta after structure Codec.
   Keep these out of the production signature. No HOL parsing or validation is
   bypassed by the encoder; this hook only inspects its symbolic output. *)
fun test_v2_encoder witness (state as State {observations,...}) = let
  val wire = Codec.encode_v2 witness state
  val meter = Codec.V2Syntax.new_meter ()
  val arena as {atoms,descriptors,types,terms,goals,bindings,documents,rows} =
    Codec.V2Syntax.parse meter {owner=wire,start=0,len=size wire}
  val _ = Codec.V2Syntax.check_layout meter arena
  val materialized = Codec.V2Syntax.materializer meter arena
  fun atom i = Vector.sub(atoms,i)
  fun list values = Vector.foldr op:: [] values
  val entries = Vector.fromList (map #2 (dlist observations))
  fun exact i = let
    val {document=d,premises,origins,representative,bytes,incidences} =
      Vector.sub(rows,i)
    val {descriptor,subject,features,...} = Vector.sub(documents,d)
    val {compatibility,schema,...} = Vector.sub(descriptors,descriptor)
    val e = Vector.sub(entries,i)
    val Observation {document=source,premises=ps,provenance,
                     bytes=bs,incidences=ns,...} = #observation e
    val subject = case subject of Codec.V2Syntax.Anonymous _ => NONE
      | Codec.V2Syntax.Saved b => SOME (#binding materialized b)
  in #document materialized d= #key source andalso
    atom compatibility= #compatibility source andalso
    atom schema= #schema source andalso subject= #subject_fact source andalso
    list features= #features source andalso
    map (#binding materialized) (list premises)=ps andalso
    map atom (list origins)=map #1 (dlist (#provenance e)) andalso
    atom representative=provenance andalso
    bytes+size (frame provenance)=bs andalso incidences=ns
  end
  fun every i = i=Vector.length rows orelse (exact i andalso every (i+1))
  fun descriptor {compatibility,schema,witness} =
    (atom compatibility,atom schema,Option.map atom witness)
  fun term_form (Codec.V2Syntax.Free _) = 0
    | term_form (Codec.V2Syntax.Bound _) = 1
    | term_form (Codec.V2Syntax.Const _) = 2
    | term_form (Codec.V2Syntax.Apply _) = 3
    | term_form (Codec.V2Syntax.Abs _) = 4
  val raw_features = Vector.foldl
    (fn ({raw,...}:Codec.V2Syntax.document,n) => n+Vector.length raw)
    0 documents
  val numeric_features = Vector.foldl
    (fn ({features,...}:Codec.V2Syntax.document,n) => n+Vector.length features)
    0 documents
in {wire=wire,exact=Vector.length entries=Vector.length rows andalso every 0,
    atoms=Vector.length atoms,types=Vector.length types,
    terms=Vector.length terms,goals=Vector.length goals,
    bindings=Vector.length bindings,documents=Vector.length documents,
    rows=Vector.length rows,descriptors=map descriptor (list descriptors),
    term_forms=unique Int.compare (map term_form (list terms)),
    raw_features=raw_features,numeric_features=numeric_features} end

(* Fixture signature addition:
val test_v2_encoder :
  ({compatibility:string,schema:string} -> string option) -> state ->
  {wire:string,exact:bool,atoms:int,types:int,terms:int,goals:int,
   bindings:int,documents:int,rows:int,
   descriptors:(string * string * string option) list,term_forms:int list,
   raw_features:int,numeric_features:int}
*)
