(* Fixture-only numeric spelling/remap oracle; syntax parsing, not trust. *)
structure SerializerNumericFixture = struct
structure V = Codec.V2Syntax
fun table values =
  {length=Vector.length values,sub=fn i => Vector.sub(values,i)}
fun empty () = {length=0,sub=fn _ => raise Fail "empty fixture table"}
fun run () = codec_guard 1000000 (fn () => let
  val low=case Int.minInt of NONE => [] | SOME n => [n]
  val high=case Int.maxInt of NONE => [] | SOME n => [n]
  val features=Vector.fromList (low @
    [~1000,~999,~100,~99,~10,~9,~1,0,1,9,10,99,100,999,1000] @ high)
  val bytes=Vector.foldl (fn (n,total) =>
    total+4+size(Int.toString n)) 127 features
  val closed=ref 0
  val encoding=Codec.V2Encoding
    {atoms=table (Vector.fromList
       [{text="c",original=2},{text="s",original=0},{text="x",original=1}]),
     descriptors=table (Vector.fromList
       [{compatibility=2,schema=0,witness=NONE}]),
     types=table (Vector.fromList [V.Var 1]),
     terms=table (Vector.fromList [V.Free(1,0)]),
     goals=table (Vector.fromList
       [{hypotheses=Vector.fromList [],conclusion=0}]),
     bindings=empty (),
     documents=table (Vector.fromList [{descriptor=0,subject=V.Anonymous 0,
       raw=Vector.fromList [],features=features}]),
     rows=empty (),atom_id=fn old => case old of 0 => 1 | 1 => 2 | 2 => 0
       | _ => raise Fail "fixture atom ID",
     bytes=bytes,meter=V.new_meter (),close=fn () => closed := !closed+1}
  val wire=Codec.serialize_v2 encoding
  val arena=V.parse (V.new_meter ()) {owner=wire,start=0,len=size wire}
  (* Header/tables before the first numeric feature payload in this fixture:
     12+19 atoms+16 descriptors+12 types+16 terms+12 goals+4 bindings+
     24 document/count fields. Compare the actual bytes to the Basis oracle. *)
  val position=ref (12+19+16+12+16+12+4+24)
  val word=Codec.row_word wire (size wire-8) position
  fun exact (number,ok) = let
    val count=word ()
    val expected=Int.toString number
    val same=count=size expected andalso
      String.substring(wire,!position,count)=expected
    val _ = position := !position+count
  in ok andalso same end
  val exact_fields=Vector.foldl exact true features andalso
    !position=size wire-12
  val {features=parsed,...}=Vector.sub(#documents arena,0)
  val descriptor=Vector.sub(#descriptors arena,0)
  val remapped=(case (Vector.sub(#types arena,0),
                     Vector.sub(#terms arena,0)) of
      (V.Var 2,V.Free(2,0)) => true | _ => false)
in !closed=1 andalso size wire=bytes andalso exact_fields andalso
  V.vector_list parsed=V.vector_list features andalso
  #compatibility descriptor=0 andalso #schema descriptor=1 andalso remapped
end) ()
end
fun test_serialize_v2_numbers () = SerializerNumericFixture.run ()
