(* Private fixture: exercise the real checked parser and raw-reference view. *)
structure RawRefsFixture = struct
structure V = Codec.V2Syntax
fun parse wire = V.parse (V.new_meter ())
  {owner=wire,start=0,len=size wire}
fun first ({documents,...}:V.arena) = Vector.sub(documents,0)
fun owned ({descriptor,subject,raw,features}:V.document) : V.document =
  {descriptor=descriptor,subject=subject,features=features,
   raw=V.OwnedRefs(Vector.fromList(V.refs_list (V.new_meter ()) raw))}
fun arena_docs
    ({atoms,descriptors,types,terms,goals,bindings,rows,...}:V.arena)
    documents : V.arena =
  {atoms=atoms,descriptors=descriptors,types=types,terms=terms,goals=goals,
   bindings=bindings,documents=documents,rows=rows}
fun table vector =
  {length=Vector.length vector,sub=fn i => Vector.sub(vector,i)}
fun serialize bytes
    ({atoms,descriptors,types,terms,goals,bindings,documents,rows}:V.arena) =
  Codec.serialize_v2 (Codec.V2Encoding
    {atoms=table(Vector.mapi (fn (i,text) => {text=text,original=i}) atoms),
     descriptors=table descriptors,types=table types,terms=table terms,
     goals=table goals,bindings=table bindings,documents=table documents,
     rows=table rows,atom_id=fn i => i,bytes=bytes,meter=V.new_meter (),
     close=fn () => ()})
fun equivalence wire = codec_guard 10000000 (fn () => let
  val owner="prefix" ^ wire ^ "suffix"
  val arena=V.parse (V.new_meter ())
    {owner=owner,start=6,len=size wire}
  val document=first arena
  val copied=owned document
  val raw= #raw document and copy= #raw copied
  val meter=V.new_meter ()
  val lists=V.refs_list meter raw=V.refs_list meter copy
  val sums=V.refs_foldl meter (op +) 0 raw=V.refs_foldl meter (op +) 0 copy
  val keys=V.arena_keys meter (fn i => Vector.sub(#descriptors arena,i))
  val (hash,equal)= #documents keys
  val exact=hash document=hash copied andalso equal(document,copied) andalso
    equal(copied,document)
  val copied_arena=arena_docs arena (Vector.fromList [copied])
  val materialized=V.materializer (V.new_meter ()) arena
  val copied_materialized=V.materializer (V.new_meter ()) copied_arena
  val canonical= #document materialized 0= #document copied_materialized 0
    andalso #document_size materialized 0=
      #document_size copied_materialized 0
  val preserved=(case raw of V.WireRefs {owner=original,...} =>
    PolyML.pointerEq(owner,original) | _ => false)
in lists andalso sums andalso exact andalso canonical andalso preserved
  andalso serialize (size wire) arena=wire
  andalso serialize (size wire) copied_arena=wire
end) ()
fun bounds wire = codec_guard 10000000 (fn () => let
  val document=first(parse wire)
  val raw= #raw document and copy= #raw(owned document)
  val count=V.refs_length raw
  val meter=V.new_meter ()
  fun rejected view i =
    ((V.refs_sub meter view i; false) handle Subscript => true)
  val valid=count>0 andalso V.refs_sub meter raw 0=V.refs_sub meter copy 0
    andalso V.refs_sub meter raw (count-1)=V.refs_sub meter copy (count-1)
in valid andalso rejected raw ~1 andalso rejected raw count andalso
  rejected copy ~1 andalso rejected copy count andalso
  V.refs_length raw=V.refs_length copy
end) ()
fun failure wire = (parse wire; "accepted")
  handle Fail reason => reason
    | CodecFailure (Resource reason) => "resource:" ^ reason
    | Interrupt => raise Interrupt
fun prevalidation wire = codec_guard 10000000 (fn () => let
  val arena=parse wire
  val {raw,...}=first arena
  val (start,count)=case raw of V.WireRefs {start,count,...} => (start,count)
    | _ => raise Fail "expected wire references"
  val _ = if count>=2 then () else raise Fail "expected two raw references"
  val first=V.refs_sub (V.new_meter ()) raw 0
  fun replace text position value = String.substring(text,0,position) ^
    value ^ String.extract(text,position+size value,NONE)
  fun seal text = let val prefix=String.substring(text,0,size text-8)
    in prefix ^ Codec.checksum prefix end
  fun change position value = seal(replace wire position value)
  val duplicate=change (start+4) (Codec.word first)
  val out_of_range=change start (Codec.word(Vector.length(#atoms arena)))
  val truncated=change (start-4) (Codec.word((size wire-8-start) div 4+1))
  val numeric_start=start+4*count+8
  val bad_numeric=change numeric_start "x"
  val both_order_and_numeric=seal(replace duplicate numeric_start "x")
  val both_ref_and_numeric=seal(replace out_of_range numeric_start "x")
in failure duplicate="v2 features" andalso
  failure out_of_range="v2 reference" andalso
  failure truncated="resource:v2 count" andalso
  failure bad_numeric="integer" andalso
  failure both_order_and_numeric="integer" andalso
  failure both_ref_and_numeric="v2 reference"
end) ()
end
fun test_raw_refs_equivalence wire = RawRefsFixture.equivalence wire
fun test_raw_refs_bounds wire = RawRefsFixture.bounds wire
fun test_raw_refs_prevalidation wire = RawRefsFixture.prevalidation wire
